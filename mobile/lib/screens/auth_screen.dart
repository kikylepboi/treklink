import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/api_client.dart';
import '../theme.dart';

/// KF01 — masuk dan daftar dengan pemilihan peran.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController(text: 'alex');
  final _email = TextEditingController();
  final _password = TextEditingController(text: 'treklink123');

  bool _isLogin = true;
  bool _busy = false;
  bool _obscure = true;
  String _role = 'pengguna';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });

    final auth = context.read<AuthService>();
    try {
      if (_isLogin) {
        await auth.login(_username.text, _password.text);
      } else {
        await auth.register(
          name: _name.text,
          username: _username.text,
          email: _email.text,
          password: _password.text,
          role: _role,
        );
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Terjadi kesalahan tak terduga. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(24, 64, 24, 56),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Palette.route, Palette.routeDark],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, height: 1),
                      children: [
                        TextSpan(text: 'Trek', style: TextStyle(color: Colors.white)),
                        TextSpan(text: 'Link', style: TextStyle(color: Color(0xFF5BE3EC))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('LARI · JALAN · GYM · SATU TEMPAT',
                      style: labelStyle.copyWith(color: Colors.white70)),
                ],
              ),
            ),

            Transform.translate(
              offset: const Offset(0, -24),
              child: Container(
                decoration: const BoxDecoration(
                  color: Palette.paper,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Masuk')),
                          ButtonSegment(value: false, label: Text('Daftar')),
                        ],
                        selected: {_isLogin},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) =>
                            setState(() { _isLogin = s.first; _error = null; }),
                      ),
                      const SizedBox(height: 20),

                      if (!_isLogin) ...[
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(labelText: 'Nama lengkap'),
                          validator: (v) =>
                              (v ?? '').trim().length < 2 ? 'Isi nama kamu.' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: (v) => (v ?? '').contains('@')
                              ? null
                              : 'Format email belum benar.',
                        ),
                        const SizedBox(height: 12),
                        Text('PERAN', style: labelStyle),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final r in ['pengguna', 'pelatih', 'admin'])
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(r[0].toUpperCase() + r.substring(1)),
                                    selected: _role == r,
                                    onSelected: (_) => setState(() => _role = r),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],

                      TextFormField(
                        controller: _username,
                        decoration: const InputDecoration(labelText: 'Username'),
                        autofillHints: const [AutofillHints.username],
                        validator: (v) => (v ?? '').trim().length < 3
                            ? 'Username minimal 3 karakter.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'Kata sandi',
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) => (v ?? '').length < 8
                            ? 'Kata sandi minimal 8 karakter.'
                            : null,
                        onFieldSubmitted: (_) => _submit(),
                      ),

                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Palette.warn.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Palette.warn.withValues(alpha: 0.3)),
                          ),
                          child: Text(_error!,
                              style: const TextStyle(color: Palette.warn, height: 1.4)),
                        ),
                      ],

                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 20, height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.4, color: Colors.white))
                            : Text(_isLogin ? 'Masuk' : 'Buat akun'),
                      ),

                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: Palette.route.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: Palette.route.withValues(alpha: 0.25),
                              style: BorderStyle.solid),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('AKUN DEMO', style: labelStyle),
                            SizedBox(height: 6),
                            Text('alex · pengguna     coach · pelatih     admin · admin',
                                style: TextStyle(fontSize: 12.5, height: 1.5)),
                            Text('Kata sandi semuanya: treklink123',
                                style: TextStyle(fontSize: 12.5, color: Palette.ink2)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      const Text(
                        'Kata sandi disimpan sebagai hash Argon2id di server, '
                        'bukan dienkripsi AES. AES bersifat dua arah sehingga '
                        'tidak layak untuk kredensial.',
                        style: TextStyle(fontSize: 11.5, color: Palette.muted, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
