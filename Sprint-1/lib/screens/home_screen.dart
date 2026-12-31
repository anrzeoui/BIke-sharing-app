import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../config.dart';
import '../models/bike.dart';
import '../models/station.dart';
import '../models/user_profile.dart';
import '../services/app_services.dart';
import '../services/error_reporter.dart';
import '../ui.dart';
import 'admin_screen.dart';
import 'common.dart';
import 'profile_screen.dart';
import 'ride_screens.dart';
import 'scan_screen.dart';

const _ulaanbaatar = LatLng(47.9184, 106.9177);

double distanceMeters(LatLng? from, Station to) => from == null
    ? double.infinity
    : Geolocator.distanceBetween(
        from.latitude,
        from.longitude,
        to.latitude,
        to.longitude,
      );

/// Sprint 1–2: map of stations, user location and the scan button.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _map = MapController();
  bool _mapReady = false;
  LatLng? _position;
  bool _locating = false;
  Future<bool>? _isAdmin;
  Stream<List<Station>>? _stations;
  Stream<UserProfile?>? _profile;

  @override
  void initState() {
    super.initState();
    unawaited(_locate(userAsked: false));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    _isAdmin ??= services.auth.isAdmin();
    _stations ??= services.fleet.watchStations();
    _profile ??= services.profiles.watchProfile(services.auth.currentUid!);
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _reloadStations() => setState(
        () => _stations = AppScope.of(context).fleet.watchStations(),
      );

  /// Centres the map on the user. On start-up problems stay quiet; when the
  /// user taps the button they get a message and, if useful, a shortcut to
  /// the system settings.
  Future<void> _locate({bool userAsked = true}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (userAsked) {
          _tell(
            'Байршил (GPS) унтарсан байна.',
            'Асаах',
            Geolocator.openLocationSettings,
          );
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        if (userAsked) {
          _tell(
            'Байршлын зөвшөөрөл хаалттай байна.',
            'Тохиргоо',
            Geolocator.openAppSettings,
          );
        }
        return;
      }
      if (permission == LocationPermission.denied) return;
      Position? p;
      try {
        p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            timeLimit: Duration(seconds: 15),
          ),
        );
      } on TimeoutException {
        // Weak GPS signal (indoors): fall back to the last known fix.
        p = await Geolocator.getLastKnownPosition();
      }
      if (p == null) {
        if (userAsked) _tell('Байршил тодорхойлогдсонгүй.', null, null);
        return;
      }
      final here = LatLng(p.latitude, p.longitude);
      if (!mounted) return;
      setState(() => _position = here);
      if (_mapReady) _map.move(here, 15);
    } catch (e, s) {
      if (userAsked) _tell('Байршил авах боломжгүй байна.', null, null);
      ErrorReporter.report(e, s, reason: 'Location failed');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _tell(String message, String? action, Future<bool> Function()? open) {
    if (!mounted) return;
    showMessage(
      context,
      message,
      action: action == null || open == null
          ? null
          : SnackBarAction(label: action, onPressed: () => unawaited(open())),
    );
  }

  void _open(Widget page) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page));

  Widget _roundButton(IconData icon, VoidCallback onPressed, String tooltip) =>
      CircleAvatar(
        radius: 27,
        backgroundColor: brandGreen,
        child: IconButton(
          tooltip: tooltip,
          icon: Icon(icon, color: Colors.white),
          onPressed: onPressed,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              const ListTile(title: Text('Дугуй түрээс')),
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('Профайл'),
                onTap: () => _open(const ProfileScreen()),
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Аяллын түүх'),
                onTap: () => _open(const HistoryScreen()),
              ),
              FutureBuilder<bool>(
                future: _isAdmin,
                builder: (context, admin) => admin.data == true
                    ? ListTile(
                        leading: const Icon(Icons.admin_panel_settings),
                        title: const Text('Оператор / Админ'),
                        onTap: () => _open(const AdminScreen()),
                      )
                    : const SizedBox.shrink(),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Гарах'),
                onTap: services.auth.signOut,
              ),
            ],
          ),
        ),
      ),
      body: StreamView<List<Station>>(
        stream: _stations!,
        errorPrefix: 'Зогсоол уншихад алдаа гарлаа',
        onRetry: _reloadStations,
        builder: (context, all) {
          final stations = [...all]..sort(
              (a, b) => distanceMeters(
                _position,
                a,
              ).compareTo(distanceMeters(_position, b)),
            );
          final top = MediaQuery.paddingOf(context).top + 16;
          return Stack(
            children: [
              Positioned.fill(child: _mapView(stations, services.config)),
              Positioned(
                top: top,
                left: 16,
                child: StreamBuilder<UserProfile?>(
                  stream: _profile,
                  builder: (context, p) => _ProfileBadge(profile: p.data),
                ),
              ),
              Positioned(
                top: top,
                right: 16,
                child: Builder(
                  builder: (context) => _roundButton(
                    Icons.menu,
                    () => Scaffold.of(context).openDrawer(),
                    'Цэс',
                  ),
                ),
              ),
              Positioned(
                right: 16,
                top: MediaQuery.sizeOf(context).height * .42,
                child: Column(
                  children: [
                    _roundButton(
                      Icons.directions_bike,
                      () => _showStationList(stations),
                      'Ойролцоох зогсоол',
                    ),
                    const SizedBox(height: 12),
                    _roundButton(Icons.my_location, _locate, 'Миний байршил'),
                  ],
                ),
              ),
              if (_locating)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(),
                ),
              const Positioned(
                left: 12,
                right: 12,
                bottom: 104,
                child: ActiveRentalBanner(),
              ),
              Positioned(
                bottom: 28,
                left: 0,
                right: 0,
                child: Center(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: brandGreen,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                    ),
                    onPressed: () => _open(const ScanScreen()),
                    icon: const Icon(Icons.qr_code_scanner, size: 30),
                    label: const Text('QR УНШУУЛАХ'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _mapView(List<Station> stations, AppConfig config) => FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: _position ??
              (stations.isNotEmpty
                  ? LatLng(stations.first.latitude, stations.first.longitude)
                  : _ulaanbaatar),
          initialZoom: 13,
          minZoom: 4,
          maxZoom: 18,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
          onMapReady: () {
            _mapReady = true;
            final here = _position;
            if (here != null) _map.move(here, 15);
          },
        ),
        children: [
          TileLayer(
            urlTemplate: config.mapTileUrl,
            userAgentPackageName: AppConfig.packageName,
          ),
          MarkerLayer(
            markers: [
              for (final s in stations)
                Marker(
                  point: LatLng(s.latitude, s.longitude),
                  width: 48,
                  height: 48,
                  child: Semantics(
                    button: true,
                    label: '${s.name}, сул дугуй ${s.availableCount}',
                    child: GestureDetector(
                      onTap: () => _open(StationScreen(station: s)),
                      child: _StationPin(count: s.availableCount),
                    ),
                  ),
                ),
              if (_position != null)
                Marker(
                  point: _position!,
                  width: 24,
                  height: 24,
                  child: const Icon(Icons.circle, color: Colors.blue, size: 20),
                ),
            ],
          ),
          const RichAttributionWidget(
            attributions: [TextSourceAttribution('OpenStreetMap contributors')],
          ),
        ],
      );

  void _showStationList(List<Station> stations) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Ойролцоох зогсоолууд')),
              if (stations.isEmpty)
                const ListTile(title: Text('Идэвхтэй зогсоол алга.')),
              for (final s in stations)
                ListTile(
                  leading: const Icon(Icons.pedal_bike),
                  title: Text(s.name),
                  subtitle: Text('Сул дугуй: ${s.availableCount}'),
                  trailing: Text(
                    _position == null
                        ? ''
                        : '${(distanceMeters(_position, s) / 1000).toStringAsFixed(1)} км',
                  ),
                  onTap: () {
                    Navigator.pop(sheet);
                    _open(StationScreen(station: s));
                  },
                ),
            ],
          ),
        ),
      );
}

/// Map pin with a badge showing the number of free bikes; grey when empty.
class _StationPin extends StatelessWidget {
  const _StationPin({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            Icons.location_on,
            color: count > 0 ? Colors.red : Colors.grey,
            size: 46,
          ),
          Positioned(
            top: -4,
            right: -6,
            child: Container(
              constraints: const BoxConstraints(minWidth: 22),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: count > 0 ? brandGreen : Colors.grey.shade700,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      );
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({required this.profile});

  final UserProfile? profile;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: brandGreen,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white,
              child: Text(
                profile?.initials ?? '?',
                style: const TextStyle(color: Colors.black),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (profile?.fullName.isNotEmpty ?? false)
                      ? profile!.fullName
                      : 'Хэрэглэгч',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'ДУГУЙ ТҮРЭЭС',
                  style: TextStyle(color: Colors.white, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      );
}

class StationScreen extends StatefulWidget {
  const StationScreen({super.key, required this.station});

  final Station station;

  @override
  State<StationScreen> createState() => _StationScreenState();
}

class _StationScreenState extends State<StationScreen> {
  Stream<List<Bike>>? _bikes;

  Station get station => widget.station;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bikes ??= AppScope.of(context).fleet.watchBikesAt(station.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(station.name)),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(builder: (_) => const ScanScreen()),
          ),
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Түрээслэх'),
        ),
        body: StreamView<List<Bike>>(
          stream: _bikes!,
          errorPrefix: 'Дугуй уншихад алдаа гарлаа',
          onRetry: () => setState(
            () => _bikes = AppScope.of(context).fleet.watchBikesAt(station.id),
          ),
          builder: (context, bikes) {
            final free =
                bikes.where((b) => b.status == BikeStatus.available).toList();
            if (free.isEmpty) {
              return const Center(child: Text('Сул дугуй алга.'));
            }
            return ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                ListTile(
                  title:
                      Text('Сул дугуй: ${free.length} / ${station.capacity}'),
                ),
                for (final b in free)
                  ListTile(
                    leading: const Icon(Icons.pedal_bike),
                    title: Text('Дугуй ${b.id}'),
                    subtitle: const Text('Сул · QR кодоор түрээслэнэ'),
                  ),
              ],
            );
          },
        ),
      );
}
