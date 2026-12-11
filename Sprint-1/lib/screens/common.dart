import 'dart:async';

import '../data/repositories.dart';
import '../services/error_reporter.dart';
import '../ui.dart';

const brandGreen = Color(0xff237b0a);
const brandTeal = Color(0xff087c68);

void showMessage(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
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
  } catch (e, s) {
    ErrorReporter.report(e, s, reason: 'Unhandled action error');
    if (context.mounted) {
      showMessage(context, 'Алдаа гарлаа. Дахин оролдоно уу.');
    }
  }
  return false;
}

/// Yes/no dialog; resolves to true only when the user confirms.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Болих'),
        ),
        FilledButton(
          key: const Key('confirm.ok'),
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialog).colorScheme.error,
                )
              : null,
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// A StreamBuilder that shows a spinner while loading and the error inline.
///
/// Pass a stream that is created once (in `initState` or a `late final`
/// field), not in `build`, or every rebuild re-subscribes to Firestore.
class StreamView<T> extends StatelessWidget {
  const StreamView({
    super.key,
    required this.stream,
    required this.builder,
    this.errorPrefix = 'Өгөгдөл уншихад алдаа гарлаа',
    this.onRetry,
  });

  final Stream<T> stream;
  final Widget Function(BuildContext context, T data) builder;
  final String errorPrefix;

  /// Shows a retry button under the error; should recreate the stream.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            final detail =
                error is AppException ? error.message : 'Дахин оролдоно уу.';
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48),
                    const SizedBox(height: 12),
                    Text('$errorPrefix. $detail', textAlign: TextAlign.center),
                    if (onRetry != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('stream.retry'),
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Дахин ачаалах'),
                      ),
                    ],
                  ],
                ),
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
