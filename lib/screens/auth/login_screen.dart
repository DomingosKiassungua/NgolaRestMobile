import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _formKey      = GlobalKey<FormState>();
  bool _loading       = false;
  bool _verPin        = false;
  String _pinBuffer   = '';
  String? _erro;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 60),
            // ── Logo ──────────────────────────────────────────
            const Icon(Icons.restaurant, size: 64, color: Colors.white),
            const SizedBox(height: 12),
            Text('Ngolarest',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Sistema de Restauração',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70)),
            const SizedBox(height: 40),

            // ── Card de login ─────────────────────────────────
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.all(28),
                child: _verPin ? _buildPinPad() : _buildFormEmail(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Formulário email + password ───────────────────────────────
  Widget _buildFormEmail() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Entrar', style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 24),

          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (v) => (v == null || v.isEmpty) ? 'Campo obrigatório' : null,
          ),
          const SizedBox(height: 16),

          TextFormField(
            controller: _passwordCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (v) => (v == null || v.isEmpty) ? 'Campo obrigatório' : null,
            onFieldSubmitted: (_) => _loginEmail(),
          ),
          const SizedBox(height: 8),

          if (_erro != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppTheme.danger.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.danger.withOpacity(0.3)),
              ),
              child: Row(children: [
                const Icon(Icons.error_outline, color: AppTheme.danger, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(_erro!,
                    style: const TextStyle(color: AppTheme.danger, fontSize: 13))),
              ]),
            ),

          const SizedBox(height: 8),
          FilledButton(
            onPressed: _loading ? null : _loginEmail,
            child: _loading
                ? const SizedBox(height: 20, width: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Entrar'),
          ),

          const Spacer(),
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() { _verPin = true; _erro = null; }),
              icon: const Icon(Icons.pin_outlined),
              label: const Text('Login rápido por PIN'),
            ),
          ),
        ],
      ),
    );
  }

  // ── PIN Pad ───────────────────────────────────────────────────
  Widget _buildPinPad() {
    return Column(
      children: [
        Text('PIN de acesso rápido',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text('Introduz o teu PIN de 4 a 8 dígitos',
            style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 28),

        // Indicadores de dígitos
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(6, (i) => AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 6),
            width: 16, height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < _pinBuffer.length ? AppTheme.primary : Colors.grey.shade300,
            ),
          )),
        ),

        if (_erro != null) ...[
          const SizedBox(height: 12),
          Text(_erro!, style: const TextStyle(color: AppTheme.danger, fontSize: 13)),
        ],

        const SizedBox(height: 24),

        // Teclado numérico
        Expanded(
          child: GridView.count(
            crossAxisCount: 3,
            childAspectRatio: 1.6,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              ...['1','2','3','4','5','6','7','8','9'].map(_buildTecla),
              _buildTeclaIcon(Icons.backspace_outlined, _apagarPin),
              _buildTecla('0'),
              FilledButton(
                onPressed: _loading ? null : _loginPin,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  minimumSize: const Size(0, 0),
                ),
                child: _loading
                    ? const SizedBox(height: 18, width: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.check),
              ),
            ],
          ),
        ),

        TextButton.icon(
          onPressed: () => setState(() { _verPin = false; _pinBuffer = ''; _erro = null; }),
          icon: const Icon(Icons.email_outlined),
          label: const Text('Login com email'),
        ),
      ],
    );
  }

  Widget _buildTecla(String digit) => OutlinedButton(
    onPressed: () => _adicionarDigito(digit),
    style: OutlinedButton.styleFrom(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      minimumSize: const Size(0, 0),
    ),
    child: Text(digit, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
  );

  Widget _buildTeclaIcon(IconData icon, VoidCallback fn) => OutlinedButton(
    onPressed: fn,
    style: OutlinedButton.styleFrom(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      minimumSize: const Size(0, 0),
    ),
    child: Icon(icon),
  );

  void _adicionarDigito(String d) {
    if (_pinBuffer.length < 8) setState(() => _pinBuffer += d);
  }

  void _apagarPin() {
    if (_pinBuffer.isNotEmpty) {
      setState(() => _pinBuffer = _pinBuffer.substring(0, _pinBuffer.length - 1));
    }
  }

  // ── Acções ────────────────────────────────────────────────────
  Future<void> _loginEmail() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _erro = null; });
    try {
      await ref.read(sessaoProvider.notifier).loginEmail(
          _emailCtrl.text.trim(), _passwordCtrl.text);
      if (mounted) Navigator.of(context).pushReplacementNamed('/mesas');
    } on ApiException catch (e) {
      setState(() => _erro = e.isUnauthorized
          ? 'Email ou password incorrectos.'
          : e.message);
    } catch (e) {
      setState(() => _erro = 'Erro de ligação. Verifica a rede.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loginPin() async {
    if (_pinBuffer.length < 4) {
      setState(() => _erro = 'PIN deve ter pelo menos 4 dígitos');
      return;
    }
    setState(() { _loading = true; _erro = null; });
    try {
      await ref.read(sessaoProvider.notifier).loginPin(_pinBuffer);
      if (mounted) Navigator.of(context).pushReplacementNamed('/mesas');
    } on ApiException catch (e) {
      setState(() {
        _erro = e.isUnauthorized ? 'PIN incorrecto.' : e.message;
        _pinBuffer = '';
      });
    } catch (e) {
      setState(() { _erro = 'Erro de ligação. Verifica a rede.'; _pinBuffer = ''; });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }
}