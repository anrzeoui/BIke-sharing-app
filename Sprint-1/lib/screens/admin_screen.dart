import '../domain/validators.dart';
import '../models/bike.dart';
import '../models/station.dart';
import '../services/app_services.dart';
import '../ui.dart';
import 'common.dart';

/// Sprint 3: operator tools. The backend enforces the `admin` claim; the UI
/// only hides the entry point for other users.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Оператор'),
            bottom: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.pedal_bike), text: 'Дугуй'),
                Tab(icon: Icon(Icons.place), text: 'Зогсоол'),
              ],
            ),
          ),
          body: const TabBarView(children: [_BikesTab(), _StationsTab()]),
        ),
      );
}

Color _statusColor(BikeStatus s) => switch (s) {
      BikeStatus.available => brandGreen,
      BikeStatus.inUse => Colors.blue,
      BikeStatus.maintenance => Colors.orange,
    };

class _BikesTab extends StatefulWidget {
  const _BikesTab();

  @override
  State<_BikesTab> createState() => _BikesTabState();
}

class _BikesTabState extends State<_BikesTab> {
  Stream<List<Bike>>? _bikes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bikes ??= AppScope.of(context).fleet.watchAllBikes();
  }

  Future<void> _addBike(BuildContext context) async {
    final fleet = AppScope.of(context).fleet;
    var stations = const <Station>[];
    final loaded = await runGuarded(context, () async {
      stations = await fleet.stationsWithFreeDock();
    });
    if (!loaded || !context.mounted) return;
    if (stations.isEmpty) {
      showMessage(context, 'Сул зогсоол алга.');
      return;
    }
    final result = await showDialog<({String bikeId, String stationId})>(
      context: context,
      builder: (_) => AddBikeDialog(stations: stations),
    );
    if (result == null || !context.mounted) return;
    await runGuarded(
      context,
      () => fleet.addBike(result.bikeId, result.stationId),
      success: 'Дугуй ${result.bikeId} нэмэгдлээ.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final fleet = AppScope.of(context).fleet;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('admin.addBike'),
        onPressed: () => _addBike(context),
        icon: const Icon(Icons.add),
        label: const Text('Дугуй'),
      ),
      body: StreamView<List<Bike>>(
        stream: _bikes!,
        onRetry: () => setState(() => _bikes = fleet.watchAllBikes()),
        builder: (context, bikes) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            for (final b in bikes)
              ListTile(
                key: Key('admin.bike.${b.id}'),
                leading: Icon(Icons.pedal_bike, color: _statusColor(b.status)),
                title: Text(b.id),
                subtitle: Text(
                  '${b.status.label} · ${b.stationId ?? 'замд яваа'}',
                ),
                trailing: b.status == BikeStatus.inUse
                    ? null
                    : PopupMenuButton<BikeStatus>(
                        key: Key('admin.bike.${b.id}.menu'),
                        tooltip: 'Төлөв солих',
                        onSelected: (s) => runGuarded(
                          context,
                          () => fleet.setBikeStatus(b.id, s),
                          success: '${b.id}: ${s.label}',
                        ),
                        itemBuilder: (_) => [
                          for (final s in const [
                            BikeStatus.available,
                            BikeStatus.maintenance,
                          ])
                            if (s != b.status)
                              PopupMenuItem(value: s, child: Text(s.label)),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StationsTab extends StatefulWidget {
  const _StationsTab();

  @override
  State<_StationsTab> createState() => _StationsTabState();
}

class _StationsTabState extends State<_StationsTab> {
  Stream<List<Station>>? _stations;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stations ??= AppScope.of(context).fleet.watchStations(
          includeDisabled: true,
        );
  }

  Future<void> _edit(BuildContext context, Station? station) async {
    final fleet = AppScope.of(context).fleet;
    final draft = await showDialog<StationDraft>(
      context: context,
      builder: (_) => StationDialog(station: station),
    );
    if (draft == null || !context.mounted) return;
    await runGuarded(
      context,
      () => fleet.saveStation(
        id: draft.id,
        name: draft.name,
        latitude: draft.latitude,
        longitude: draft.longitude,
        capacity: draft.capacity,
        enabled: draft.enabled,
      ),
      success: 'Зогсоол хадгалагдлаа.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final fleet = AppScope.of(context).fleet;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('admin.addStation'),
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Зогсоол'),
      ),
      body: StreamView<List<Station>>(
        stream: _stations!,
        onRetry: () => setState(
          () => _stations = fleet.watchStations(includeDisabled: true),
        ),
        builder: (context, stations) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            for (final s in stations)
              ListTile(
                leading: Icon(
                  Icons.place,
                  color: s.enabled ? brandGreen : Colors.grey,
                ),
                title: Text(s.name),
                subtitle: Text(
                  '${s.availableCount}/${s.capacity} дугуй'
                  '${s.enabled ? '' : ' · идэвхгүй'}',
                ),
                trailing: const Icon(Icons.edit),
                onTap: () => _edit(context, s),
              ),
          ],
        ),
      ),
    );
  }
}

class AddBikeDialog extends StatefulWidget {
  const AddBikeDialog({super.key, required this.stations});

  final List<Station> stations;

  @override
  State<AddBikeDialog> createState() => _AddBikeDialogState();
}

class _AddBikeDialogState extends State<AddBikeDialog> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  late String? _stationId = widget.stations.firstOrNull?.id;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Шинэ дугуй'),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('bike.id'),
                controller: _id,
                decoration: const InputDecoration(labelText: 'Дугуйн код'),
                validator: validateDocId,
              ),
              DropdownButtonFormField<String>(
                initialValue: _stationId,
                decoration: const InputDecoration(labelText: 'Зогсоол'),
                items: [
                  for (final s in widget.stations)
                    DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => setState(() => _stationId = v),
                validator: (v) => v == null ? 'Зогсоол сонгоно уу' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Болих'),
          ),
          FilledButton(
            key: const Key('bike.save'),
            onPressed: () {
              if (_form.currentState!.validate()) {
                Navigator.pop(context, (
                  bikeId: _id.text.trim(),
                  stationId: _stationId!,
                ));
              }
            },
            child: const Text('Нэмэх'),
          ),
        ],
      );
}

/// Validated form values for `saveStation`.
class StationDraft {
  const StationDraft({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.capacity,
    required this.enabled,
  });

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final int capacity;
  final bool enabled;
}

class StationDialog extends StatefulWidget {
  const StationDialog({super.key, this.station});

  /// `null` to create a new station.
  final Station? station;

  @override
  State<StationDialog> createState() => _StationDialogState();
}

class _StationDialogState extends State<StationDialog> {
  final _form = GlobalKey<FormState>();
  late final Station? _s = widget.station;
  late final _id = TextEditingController(text: _s?.id ?? '');
  late final _name = TextEditingController(text: _s?.name ?? '');
  late final _lat = TextEditingController(text: _s?.latitude.toString() ?? '');
  late final _lng = TextEditingController(text: _s?.longitude.toString() ?? '');
  late final _cap = TextEditingController(text: '${_s?.capacity ?? 10}');
  late bool _enabled = _s?.enabled ?? true;

  @override
  void dispose() {
    for (final c in [_id, _name, _lat, _lng, _cap]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validateCapacity(String? v) {
    final error = validateCapacity(v);
    if (error != null) return error;
    final docked = _s?.availableCount ?? 0;
    if (int.parse(v!.trim()) < docked) {
      return 'Одоо $docked дугуй байрлаж байна';
    }
    return null;
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      StationDraft(
        id: _id.text.trim(),
        name: _name.text.trim(),
        latitude: double.parse(_lat.text.trim()),
        longitude: double.parse(_lng.text.trim()),
        capacity: int.parse(_cap.text.trim()),
        enabled: _enabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const coordinates = TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    );
    return AlertDialog(
      title: Text(_s == null ? 'Шинэ зогсоол' : _s.name),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('station.id'),
                controller: _id,
                enabled: _s == null,
                decoration: const InputDecoration(labelText: 'Код'),
                validator: validateDocId,
              ),
              TextFormField(
                key: const Key('station.name'),
                controller: _name,
                decoration: const InputDecoration(labelText: 'Нэр'),
                validator: validateFullName,
              ),
              TextFormField(
                key: const Key('station.lat'),
                controller: _lat,
                keyboardType: coordinates,
                decoration: const InputDecoration(labelText: 'Өргөрөг'),
                validator: validateLatitude,
              ),
              TextFormField(
                key: const Key('station.lng'),
                controller: _lng,
                keyboardType: coordinates,
                decoration: const InputDecoration(labelText: 'Уртраг'),
                validator: validateLongitude,
              ),
              TextFormField(
                key: const Key('station.capacity'),
                controller: _cap,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Багтаамж'),
                validator: _validateCapacity,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Идэвхтэй'),
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Болих'),
        ),
        FilledButton(
          key: const Key('station.save'),
          onPressed: _save,
          child: const Text('Хадгалах'),
        ),
      ],
    );
  }
}
