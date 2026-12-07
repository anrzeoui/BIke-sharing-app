import 'dart:async';

import '../data/repositories.dart';
import '../ui.dart';

const brandGreen = Color(0xff237b0a);
const brandTeal = Color(0xff087c68);

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs [action] and reports a failure in a SnackBar. Returns true on success.
Future<bool> runGuarded(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) showMessage(context, success);
    return true;
  } on AppException catch (e) {
    if (context.mounted) showMessage(context, e.message);
  } catch (e) {
    if (context.mounted) showMessage(context, 'Алдаа гарлаа: $e');
  }
  return false;
}

/// A StreamBuilder that shows a spinner while loading and the error inline.
class StreamView<T> extends StatelessWidget {
  const StreamView({
    super.key,
    required this.stream,
    required this.builder,
    this.errorPrefix = 'Өгөгдөл уншихад алдаа гарлаа',
  });

  final Stream<T> stream;
  final Widget Function(BuildContext context, T data) builder;
  final String errorPrefix;

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('$errorPrefix: ${snapshot.error}'),
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return builder(context, data);
        },
      );
}

/// Rebuilds every [interval]; used for ride timers.
class Ticker extends StatefulWidget {
  const Ticker({
    super.key,
    required this.builder,
    this.interval = const Duration(seconds: 1),
  });

  final WidgetBuilder builder;
  final Duration interval;

  @override
  State<Ticker> createState() => _TickerState();
}

class _TickerState extends State<Ticker> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

String formatDateTime(DateTime? value) {
  if (value == null) return '—';
  final l = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}.${two(l.month)}.${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}
