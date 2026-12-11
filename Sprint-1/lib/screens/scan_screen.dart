import 'dart:async';

import 'package:mobile_scanner/mobile_scanner.dart';

import '../domain/pricing.dart';
import '../domain/validators.dart';
import '../services/app_services.dart';
import '../ui.dart';
import 'common.dart';
import 'ride_screens.dart';

/// Scan a bike's QR code (or type the code printed under it) to rent it.
///
/// Edge cases handled here: unreadable or foreign QR codes, the same code
/// detected many times a second, a denied camera, a dark street (torch) and a
/// damaged sticker (manual entry).
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.scanner});

  /// Replaces the camera view; widget tests pass a placeholder.
  final Widget? scanner;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  MobileScannerController? _controller;

  /// True from a valid detection until the rental starts or is abandoned;
  /// detections are ignored meanwhile.
  bool _busy = false;

  /// True while the server is starting the rental (shows a spinner).
  bool _starting = false;
  String? _lastCode;
  DateTime _lastCodeAt = DateTime.fromMillisecondsSinceEpoch(0);

  static const _repeatPause = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    if (widget.scanner == null) {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
      );
      WidgetsBinding.instance.addObserver(this);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(controller.start());
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(controller.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  void _detected(BarcodeCapture capture) {
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || _busy) return;
    // The camera reports the same code many times a second; act once.
    final now = DateTime.now();
    if (code == _lastCode && now.difference(_lastCodeAt) < _repeatPause) {
      return;
    }
    _lastCode = code;
    _lastCodeAt = now;
    final bikeId = parseBikeQr(code);
    if (bikeId == null) {
      showMessage(context, 'Энэ QR код манай дугуйных биш байна.');
      return;
    }
    unawaited(_rent(bikeId));
  }

  Future<void> _enterCode() async {
    if (_busy) return;
    setState(() => _busy = true);
    final bikeId = await showDialog<String>(
      context: context,
      builder: (_) => const _BikeCodeDialog(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (bikeId != null) await _rent(bikeId);
  }

  Future<void> _rent(String bikeId) async {
    setState(() => _busy = true);
    final services = AppScope.of(context);
    const tariff = PricingPolicy.standard;
    final ok = await confirm(
      context,
      title: 'Дугуй $bikeId',
      message: 'Түрээс эхлүүлэх үү?\n'
          'Тариф: ${formatCents(tariff.ratePerMinuteCents)} / мин, '
          'доод тал нь ${formatCents(tariff.minimumCents)}.',
      confirmLabel: 'Түрээслэх',
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      return;
    }
    setState(() => _starting = true);
    final started = await runGuarded(
      context,
      () => services.rentals.start(bikeId),
    );
    if (!mounted) return;
    setState(() => _starting = false);
    if (started) {
      await Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute(builder: (_) => const ActiveRideScreen()),
      );
    } else {
      setState(() => _busy = false);
    }
  }

  Widget _cameraError(BuildContext context, MobileScannerException error) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            denied
                ? 'Камер ашиглах зөвшөөрөл өгөөгүй байна. Утасны тохиргооноос '
                    'зөвшөөрөх эсвэл дугуйн кодыг гараар оруулна уу.'
                : 'Камер нээгдсэнгүй. Дугуйн кодыг гараар оруулна уу.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Дугуйн QR уншуулах'),
        actions: [
          if (controller != null)
            IconButton(
              tooltip: 'Гэрэл',
              icon: const Icon(Icons.flashlight_on_outlined),
              onPressed: () => unawaited(controller.toggleTorch()),
            ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          widget.scanner ??
              MobileScanner(
                controller: controller,
                onDetect: _detected,
                errorBuilder: (context, error, _) =>
                    _cameraError(context, error),
              ),
          const IgnorePointer(child: _ScanFrame()),
          if (_starting) const Center(child: CircularProgressIndicator()),
          Positioned(
            left: 24,
            right: 24,
            bottom: 32,
            child: SafeArea(
              child: FilledButton.tonalIcon(
                key: const Key('scan.manual'),
                onPressed: _busy ? null : _enterCode,
                icon: const Icon(Icons.keyboard),
                label: const Text('Кодоор оруулах'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 240,
          height: 240,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      );
}

/// Returns the bike id typed by the user (with or without the `bike:` prefix).
class _BikeCodeDialog extends StatefulWidget {
  const _BikeCodeDialog();

  @override
  State<_BikeCodeDialog> createState() => _BikeCodeDialogState();
}

class _BikeCodeDialogState extends State<_BikeCodeDialog> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String _bikeId() {
    final text = _code.text.trim();
    return parseBikeQr(text) ?? text;
  }

  void _submit() {
    if (_form.currentState!.validate()) Navigator.pop(context, _bikeId());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Дугуйн код'),
        content: Form(
          key: _form,
          child: TextFormField(
            key: const Key('scan.code'),
            controller: _code,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              hintText: 'Жишээ нь BK001',
              helperText: 'QR кодын доор бичсэн код',
            ),
            validator: (_) => validateDocId(_bikeId()),
            onFieldSubmitted: (_) => _submit(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Болих'),
          ),
          FilledButton(
            key: const Key('scan.submit'),
            onPressed: _submit,
            child: const Text('Үргэлжлүүлэх'),
          ),
        ],
      );
}
