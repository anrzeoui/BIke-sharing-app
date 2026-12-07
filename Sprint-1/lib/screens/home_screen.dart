import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../domain/validators.dart';
import '../models/bike.dart';
import '../models/station.dart';
import '../models/user_profile.dart';
import '../services/app_services.dart';
import '../ui.dart';
import 'admin_screen.dart';
import 'common.dart';
import 'profile_screen.dart';
import 'ride_screens.dart';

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
  LatLng? _position;
  bool _locating = false;
  Future<bool>? _isAdmin;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isAdmin ??= AppScope.of(context).auth.isAdmin();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final p = await Geolocator.getCurrentPosition();
      if (mounted) setState(() => _position = LatLng(p.latitude, p.longitude));
    } catch (e) {
      if (mounted) showMessage(context, 'Байршил авах боломжгүй: $e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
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
    final uid = services.auth.currentUid!;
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
        stream: services.fleet.watchStations(),
        errorPrefix: 'Зогсоол уншихад алдаа гарлаа',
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
              Positioned.fill(child: _map(stations)),
              Positioned(
                top: top,
                left: 16,
                child: StreamBuilder<UserProfile?>(
                  stream: services.profiles.watchProfile(uid),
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
                    label: const Text('SCAN QR CODE'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _map(List<Station> stations) => FlutterMap(
        key: ValueKey(_position?.toString() ?? 'default'),
        options: MapOptions(
          initialCenter: _position ??
              (stations.isNotEmpty
                  ? LatLng(stations.first.latitude, stations.first.longitude)
                  : _ulaanbaatar),
          initialZoom: 13,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.bike_sharing_flutter',
          ),
          MarkerLayer(
            markers: [
              for (final s in stations)
                Marker(
                  point: LatLng(s.latitude, s.longitude),
                  width: 48,
                  height: 48,
                  child: GestureDetector(
                    onTap: () => _open(StationScreen(station: s)),
                    child: Icon(
                      Icons.location_on,
                      color: s.availableCount > 0 ? Colors.red : Colors.grey,
                      size: 46,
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
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Ойролцоох зогсоолууд')),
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

class StationScreen extends StatelessWidget {
  const StationScreen({super.key, required this.station});

  final Station station;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(station.name)),
        body: StreamView<List<Bike>>(
          stream: AppScope.of(context).fleet.watchBikesAt(station.id),
          errorPrefix: 'Дугуй уншихад алдаа гарлаа',
          builder: (context, bikes) {
            final free =
                bikes.where((b) => b.status == BikeStatus.available).toList();
            if (free.isEmpty) {
              return const Center(child: Text('Сул дугуй алга.'));
            }
            return ListView(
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

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _busy = false;

  Future<void> _scanned(String code) async {
    if (_busy) return;
    final bikeId = parseBikeQr(code);
    if (bikeId == null) {
      showMessage(context, 'QR кодын формат буруу байна.');
      return;
    }
    setState(() => _busy = true);
    final ok = await runGuarded(
      context,
      () => AppScope.of(context).rentals.start(bikeId),
    );
    if (!mounted) return;
    if (ok) {
      await Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute(builder: (_) => const ActiveRideScreen()),
      );
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Дугуйн QR уншуулах')),
        body: Stack(
          children: [
            MobileScanner(
              onDetect: (capture) {
                final value = capture.barcodes.firstOrNull?.rawValue;
                if (value != null) _scanned(value);
              },
            ),
            if (_busy) const Center(child: CircularProgressIndicator()),
          ],
        ),
      );
}
