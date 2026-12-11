import '../domain/pricing.dart';
import '../models/rental.dart';
import '../models/station.dart';
import '../services/app_services.dart';
import '../services/rental_service.dart';
import '../ui.dart';
import 'common.dart';

/// `$0.50 / мин, доод тал нь $0.50` for the tariff the backend charges.
String tariffLabel([PricingPolicy policy = PricingPolicy.standard]) =>
    '${formatCents(policy.ratePerMinuteCents)} / мин, '
    'доод тал нь ${formatCents(policy.minimumCents)}';

/// Station id -> name, for showing where a ride started and ended.
Stream<Map<String, String>> _stationNames(AppServices s) => s.fleet
    .watchStations(includeDisabled: true)
    .map((list) => {for (final st in list) st.id: st.name});

/// Sprint 2: full-screen view of the ride in progress with a live timer.
class ActiveRideScreen extends StatefulWidget {
  const ActiveRideScreen({super.key});

  @override
  State<ActiveRideScreen> createState() => _ActiveRideScreenState();
}

class _ActiveRideScreenState extends State<ActiveRideScreen> {
  bool _busy = false;
  Stream<List<Rental>>? _rentals;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    _rentals ??= services.rentalRepository.watchRentals(
      services.auth.currentUid!,
    );
  }

  Future<void> _finish() async {
    final services = AppScope.of(context);
    List<Station> stations = const [];
    final loaded = await runGuarded(context, () async {
      stations = await services.fleet.stationsWithFreeDock();
    });
    if (!loaded || !mounted) return;
    if (stations.isEmpty) {
      showMessage(context, 'Сул зогсоол олдсонгүй.');
      return;
    }
    final stationId = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Буцаах зогсоол'),
        children: [
          for (final st in stations)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, st.id),
              child: Text(
                '${st.name}  (${st.capacity - st.availableCount} сул байр)',
              ),
            ),
        ],
      ),
    );
    if (stationId == null || !mounted) return;
    setState(() => _busy = true);
    String? rentalId;
    final ok = await runGuarded(context, () async {
      rentalId = (await services.rentals.finish(stationId)).rentalId;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && rentalId != null) {
      await Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute(builder: (_) => ReceiptScreen(rentalId: rentalId!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Идэвхтэй аялал')),
      body: StreamView<List<Rental>>(
        stream: _rentals!,
        builder: (context, rentals) {
          final ride = RentalService.active(rentals);
          if (ride == null) {
            return const Center(child: Text('Идэвхтэй аялал алга.'));
          }
          return Ticker(
            builder: (context) {
              final now = services.clock();
              final elapsed = ride.elapsed(now);
              final h = elapsed.inHours;
              final m = elapsed.inMinutes.remainder(60);
              final s = elapsed.inSeconds.remainder(60);
              String two(int n) => n.toString().padLeft(2, '0');
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Icon(Icons.directions_bike,
                      size: 64, color: brandGreen),
                  const SizedBox(height: 16),
                  Text(
                    '${two(h)}:${two(m)}:${two(s)}',
                    key: const Key('ride.timer'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Тооцоолсон төлбөр: ${formatCents(ride.costCents(now))}',
                    key: const Key('ride.cost'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 24),
                  ListTile(
                    leading: const Icon(Icons.pedal_bike),
                    title: const Text('Дугуй'),
                    trailing: Text(ride.bikeId),
                  ),
                  ListTile(
                    leading: const Icon(Icons.schedule),
                    title: const Text('Эхэлсэн'),
                    trailing: Text(formatDateTime(ride.startedAt)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.payments_outlined),
                    title: const Text('Тариф'),
                    trailing: Text(tariffLabel()),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    key: const Key('ride.finish'),
                    onPressed: _busy ? null : _finish,
                    icon: const Icon(Icons.flag),
                    label: const Text('Аяллыг дуусгах'),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Sprint 2: receipt shown after a ride, also opened from the history.
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({super.key, required this.rentalId});

  final String rentalId;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  bool _paying = false;
  Stream<Map<String, String>>? _names;
  Stream<List<Rental>>? _rentals;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    _names ??= _stationNames(services);
    _rentals ??= services.rentalRepository.watchRentals(
      services.auth.currentUid!,
    );
  }

  Future<void> _pay() async {
    setState(() => _paying = true);
    await runGuarded(
      context,
      () => AppScope.of(context).rentals.pay(widget.rentalId),
      success: 'Төлбөр баталгаажихыг хүлээнэ үү.',
    );
    if (mounted) setState(() => _paying = false);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Аяллын баримт')),
      body: StreamView<Map<String, String>>(
        stream: _names!,
        builder: (context, names) => StreamView<List<Rental>>(
          stream: _rentals!,
          builder: (context, rentals) {
            final r = rentals.where((x) => x.id == widget.rentalId).firstOrNull;
            if (r == null) {
              return const Center(child: Text('Баримт олдсонгүй.'));
            }
            final now = services.clock();
            String station(String? id) => id == null ? '—' : names[id] ?? id;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          formatCents(r.costCents(now)),
                          key: const Key('receipt.amount'),
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        const SizedBox(height: 8),
                        Chip(label: Text(r.status.label)),
                      ],
                    ),
                  ),
                ),
                _row('Баримтын №', r.id),
                _row('Дугуй', r.bikeId),
                _row('Эхэлсэн зогсоол', station(r.startStationId)),
                _row('Буцаасан зогсоол', station(r.endStationId)),
                _row('Эхэлсэн', formatDateTime(r.startedAt)),
                _row('Дууссан', formatDateTime(r.endedAt)),
                _row(
                  'Хугацаа',
                  r.minutes != null
                      ? '${r.minutes} мин'
                      : formatDuration(r.elapsed(now)),
                ),
                const SizedBox(height: 16),
                if (r.isUnpaid)
                  FilledButton.icon(
                    key: const Key('receipt.pay'),
                    onPressed: _paying ? null : _pay,
                    icon: const Icon(Icons.credit_card),
                    label: const Text('Төлөх'),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _row(String label, String value) => ListTile(
        dense: true,
        title: Text(label),
        trailing:
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      );
}

/// Sprint 3: trip history with totals.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Stream<List<Rental>>? _rentals;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    _rentals ??= services.rentalRepository.watchRentals(
      services.auth.currentUid!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Аяллын түүх')),
      body: StreamView<List<Rental>>(
        stream: _rentals!,
        builder: (context, rentals) {
          final list = RentalService.history(rentals);
          final summary = RentalService.summarize(rentals);
          if (list.isEmpty) {
            return const Center(child: Text('Одоогоор аялал хийгээгүй байна.'));
          }
          return ListView(
            children: [
              SummaryCard(summary: summary),
              for (final r in list)
                ListTile(
                  key: Key('history.${r.id}'),
                  leading: Icon(
                    r.isActive ? Icons.directions_bike : Icons.receipt_long,
                    color: r.isUnpaid ? Colors.orange : brandGreen,
                  ),
                  title: Text('${formatDateTime(r.startedAt)} · ${r.bikeId}'),
                  subtitle: Text(r.status.label),
                  trailing: Text(
                    r.isActive
                        ? '…'
                        : formatCents(r.costCents(services.clock())),
                  ),
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => r.isActive
                          ? const ActiveRideScreen()
                          : ReceiptScreen(rentalId: r.id),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.summary});

  final RideSummary summary;

  @override
  Widget build(BuildContext context) {
    Widget stat(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(value, style: Theme.of(context).textTheme.titleLarge),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        );
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            stat('${summary.rides}', 'аялал'),
            stat('${summary.minutes}', 'минут'),
            stat(formatCents(summary.paidCents), 'төлсөн'),
            stat(formatCents(summary.unpaidCents), 'төлөөгүй'),
          ],
        ),
      ),
    );
  }
}

/// Floating card on the map: the ride in progress or a pending payment.
class ActiveRentalBanner extends StatefulWidget {
  const ActiveRentalBanner({super.key});

  @override
  State<ActiveRentalBanner> createState() => _ActiveRentalBannerState();
}

class _ActiveRentalBannerState extends State<ActiveRentalBanner> {
  Stream<List<Rental>>? _rentals;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    final uid = services.auth.currentUid;
    if (uid != null) {
      _rentals ??= services.rentalRepository.watchRentals(uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final rentals = _rentals;
    if (rentals == null) return const SizedBox.shrink();
    return StreamBuilder<List<Rental>>(
      stream: rentals,
      builder: (context, snapshot) {
        final rentals = snapshot.data ?? const [];
        final active = RentalService.active(rentals);
        final unpaid = RentalService.unpaid(rentals);
        if (active != null) {
          return Card(
            child: Ticker(
              interval: const Duration(seconds: 15),
              builder: (context) {
                final now = services.clock();
                return ListTile(
                  leading: const Icon(Icons.directions_bike),
                  title: Text('Идэвхтэй аялал · ${active.bikeId}'),
                  subtitle: Text(
                    '${formatDuration(active.elapsed(now))} · '
                    '${formatCents(active.costCents(now))}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(builder: (_) => const ActiveRideScreen()),
                  ),
                );
              },
            ),
          );
        }
        if (unpaid != null) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long, color: Colors.orange),
              title: const Text('Төлбөр хүлээгдэж байна'),
              subtitle: Text(formatCents(unpaid.amountCents ?? 0)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => ReceiptScreen(rentalId: unpaid.id),
                ),
              ),
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}
