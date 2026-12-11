import '../domain/validators.dart';
import '../services/app_services.dart';
import '../ui.dart';
import 'common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final auth = AppScope.of(context).auth;
    setState(() => _busy = true);
    await runGuarded(
      context,
      () => _register
          ? auth.register(
              fullName: _name.text,
              email: _email.text,
              password: _password.text,
            )
          : auth.signIn(email: _email.text, password: _password.text),
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _resetPassword() async {
    final error = validateEmail(_email.text);
    if (error != null) {
      showMessage(context, 'Нууц үг сэргээхийн тулд имэйлээ зөв оруулна уу.');
      return;
    }
    await runGuarded(
      context,
      () => AppScope.of(context).auth.sendPasswordReset(_email.text),
      success: 'Нууц үг сэргээх холбоос имэйлээр илгээгдлээ.',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_register ? 'Бүртгүүлэх' : 'Нэвтрэх')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Icon(Icons.pedal_bike, size: 72, color: brandTeal),
                    const SizedBox(height: 16),
                    if (_register)
                      TextFormField(
                        key: const Key('auth.name'),
                        controller: _name,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        decoration: const InputDecoration(labelText: 'Нэр'),
                        validator: validateFullName,
                      ),
                    TextFormField(
                      key: const Key('auth.email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Имэйл'),
                      validator: validateEmail,
                    ),
                    TextFormField(
                      key: const Key('auth.password'),
                      controller: _password,
                      obscureText: !_showPassword,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: [
                        _register
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      decoration: InputDecoration(
                        labelText: 'Нууц үг',
                        suffixIcon: IconButton(
                          tooltip: _showPassword ? 'Нуух' : 'Харуулах',
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                        helperText: _register
                            ? '8+ тэмдэгт, том ба жижиг үсэг, тоо'
                            : null,
                      ),
                      validator: _register
                          ? validateNewPassword
                          : validateExistingPassword,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('auth.submit'),
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_register ? 'Бүртгүүлэх' : 'Нэвтрэх'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _register = !_register),
                      child: Text(
                        _register ? 'Нэвтрэх хэсэг рүү' : 'Шинэ бүртгэл үүсгэх',
                      ),
                    ),
                    if (!_register)
                      TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        child: const Text('Нууц үгээ мартсан'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
