import '../domain/validators.dart';
import '../models/rental.dart';
import '../models/user_profile.dart';
import '../services/app_services.dart';
import '../services/rental_service.dart';
import '../ui.dart';
import 'admin_screen.dart';
import 'common.dart';
import 'ride_screens.dart';

/// Sprint 3: profile, payment summary and links to history/admin.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Stream<UserProfile?>? _profile;
  Stream<List<Rental>>? _rentals;
  Future<bool>? _isAdmin;
  bool _deleting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    final uid = services.auth.currentUid!;
    _profile ??= services.profiles.watchProfile(uid);
    _rentals ??= services.rentalRepository.watchRentals(uid);
    _isAdmin ??= services.auth.isAdmin();
  }

  Future<void> _signOut() async {
    final auth = AppScope.of(context).auth;
    final ok = await confirm(
      context,
      title: 'Гарах',
      message: 'Бүртгэлээсээ гарах уу?',
      confirmLabel: 'Гарах',
    );
    if (!ok || !mounted) return;
    Navigator.popUntil(context, (r) => r.isFirst);
    await auth.signOut();
  }

  Future<void> _deleteAccount() async {
    final auth = AppScope.of(context).auth;
    final ok = await confirm(
      context,
      title: 'Бүртгэл устгах',
      message: 'Таны профайл болон нэвтрэх эрх бүр мөсөн устна. Аяллын '
          'төлбөрийн баримт нягтлан бодох бүртгэлд хадгалагдана. '
          'Үргэлжлүүлэх үү?',
      confirmLabel: 'Устгах',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    final deleted = await runGuarded(
      context,
      auth.deleteAccount,
      success: 'Бүртгэл устгагдлаа.',
    );
    if (mounted && !deleted) setState(() => _deleting = false);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Профайл')),
      body: StreamView<UserProfile?>(
        stream: _profile!,
        builder: (context, profile) {
          if (profile == null) {
            return const Center(child: Text('Профайл үүсээгүй байна.'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: brandGreen,
                  child: Text(
                    profile.initials,
                    style: const TextStyle(color: Colors.white, fontSize: 24),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                profile.fullName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(profile.email, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              StreamBuilder<List<Rental>>(
                stream: _rentals,
                builder: (context, s) => SummaryCard(
                  summary: s.hasData
                      ? RentalService.summarize(s.data!)
                      : RideSummary.empty,
                ),
              ),
              ProfileForm(profile: profile),
              const Divider(height: 32),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Аяллын түүх'),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryScreen()),
                ),
              ),
              FutureBuilder<bool>(
                future: _isAdmin,
                builder: (context, admin) => admin.data == true
                    ? ListTile(
                        key: const Key('profile.admin'),
                        leading: const Icon(Icons.admin_panel_settings),
                        title: const Text('Оператор / Админ'),
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const AdminScreen()),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              ListTile(
                leading: const Icon(Icons.lock_reset),
                title: const Text('Нууц үг солих холбоос авах'),
                onTap: () => runGuarded(
                  context,
                  () => services.auth.sendPasswordReset(profile.email),
                  success: 'Имэйлээ шалгана уу.',
                ),
              ),
              ListTile(
                key: const Key('profile.signOut'),
                leading: const Icon(Icons.logout),
                title: const Text('Гарах'),
                onTap: _signOut,
              ),
              const Divider(height: 32),
              ListTile(
                key: const Key('profile.delete'),
                enabled: !_deleting,
                leading: Icon(
                  Icons.delete_forever,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'Бүртгэл устгах',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                trailing: _deleting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: _deleteAccount,
              ),
            ],
          );
        },
      ),
    );
  }
}

class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.fullName);
  late final _phone = TextEditingController(text: widget.profile.phone);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await runGuarded(
      context,
      () => AppScope.of(context).profiles.updateProfile(
            widget.profile.uid,
            fullName: _name.text,
            phone: _phone.text,
          ),
      success: 'Хадгаллаа.',
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              key: const Key('profile.name'),
              controller: _name,
              decoration: const InputDecoration(labelText: 'Нэр'),
              validator: validateFullName,
            ),
            TextFormField(
              key: const Key('profile.phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Утас (заавал биш)'),
              validator: validatePhone,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                key: const Key('profile.save'),
                onPressed: _busy ? null : _save,
                child: const Text('Хадгалах'),
              ),
            ),
          ],
        ),
      );
}
