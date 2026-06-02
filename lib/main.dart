import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/theme/app_theme.dart';
import 'providers/providers.dart';
import 'screens/auth/login_screen.dart';
import 'screens/mesas/mesas_screen.dart';
import 'screens/pedido/pedido_screen.dart';
import 'screens/impressora/impressora_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar Hive (cache local)
  await Hive.initFlutter();

  runApp(
    const ProviderScope(
      child: NgolarestApp(),
    ),
  );
}

class NgolarestApp extends ConsumerWidget {
  const NgolarestApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Ngolarest',
      debugShowCheckedModeBanner: false,
      theme:      AppTheme.light,
      darkTheme:  AppTheme.dark,
      themeMode:  ThemeMode.light,
      initialRoute: '/splash',
      routes: {
        '/splash':     (_) => const SplashScreen(),
        '/login':      (_) => const LoginScreen(),
        '/mesas':      (_) => const MesasScreen(),
        '/pedido':     (_) => const PedidoScreen(),
        '/impressora': (_) => const ImpressoraScreen(),
      },
    );
  }
}

// ── Splash — verifica sessão e redirige ───────────────────────────────
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    _verificarSessao(context, ref);

    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.restaurant, size: 80, color: Colors.white),
            SizedBox(height: 16),
            Text('Ngolarest',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700,
                    color: Colors.white)),
            SizedBox(height: 8),
            Text('A carregar...', style: TextStyle(color: Colors.white70)),
            SizedBox(height: 32),
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }

  Future<void> _verificarSessao(BuildContext context, WidgetRef ref) async {
    await Future.delayed(const Duration(milliseconds: 800));

    if (!context.mounted) return;

    final temSessao = await ref.read(storageProvider).temSessao;

    if (!context.mounted) return;

    if (temSessao) {
      Navigator.of(context).pushReplacementNamed('/mesas');

      // Reconectar impressora em background — sem usar ref depois de navegar
      final printer = ref.read(printerServiceProvider);
      final impressoraNotifier = ref.read(impressoraConectadaProvider.notifier);
      printer.reconectarGuardado().then((ok) {
        try {
          impressoraNotifier.state = ok;
        } catch (_) {}
      });
    } else {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }
}