import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/providers.dart';
import '../../services/bluetooth_printer_service.dart';

class ImpressoraScreen extends ConsumerStatefulWidget {
  const ImpressoraScreen({super.key});

  @override
  ConsumerState<ImpressoraScreen> createState() => _ImpressoraScreenState();
}

class _ImpressoraScreenState extends ConsumerState<ImpressoraScreen> {
  List<PrinterDevice> _dispositivos = [];
  PrinterDevice? _seleccionado;
  Map<String, String?> _config = {};

  String _largura  = '80';
  bool   _corte    = true;
  String _charset  = 'CP850';
  bool   _scanning = false;
  bool   _ligando  = false;
  String? _erro;
  String? _sucesso;

  @override
  void initState() {
    super.initState();
    _carregarConfig();
  }

  Future<void> _carregarConfig() async {
    final config = await ref.read(storageProvider).configImpressora;
    setState(() {
      _config   = config;
      _largura  = config['largura']  ?? '80';
      _corte    = config['corte']    == 'true';
      _charset  = config['charset']  ?? 'CP850';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isConectado = ref.watch(impressoraConectadaProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Configuração de Impressora')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // ── Estado actual ──────────────────────────────────────
          _SectionCard(
            title: 'Estado',
            child: Row(children: [
              Icon(
                isConectado ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                color: isConectado ? AppTheme.success : Colors.grey,
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isConectado ? 'Conectada' : 'Desconectada',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isConectado ? AppTheme.success : Colors.grey)),
                  if (_config['nome'] != null)
                    Text(_config['nome']!, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              )),
              if (!isConectado && _config['mac'] != null)
                TextButton.icon(
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Reconectar'),
                  onPressed: _reconectar,
                ),
            ]),
          ),

          const SizedBox(height: 12),

          // ── Scan ──────────────────────────────────────────────
          _SectionCard(
            title: 'Procurar impressoras',
            child: Column(children: [
              if (_erro != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_erro!, style: const TextStyle(color: AppTheme.danger, fontSize: 13)),
                ),
              if (_sucesso != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_sucesso!, style: const TextStyle(color: AppTheme.success, fontSize: 13)),
                ),

              FilledButton.icon(
                onPressed: _scanning ? null : _iniciarScan,
                icon: _scanning
                    ? const SizedBox(width: 16, height: 16,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.bluetooth_searching),
                label: Text(_scanning ? 'A procurar...' : 'Iniciar scan Bluetooth'),
              ),

              if (_dispositivos.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...(_dispositivos.map((d) => ListTile(
                  leading: const Icon(Icons.print),
                  title: Text(d.nome),
                  subtitle: Text(d.id, style: const TextStyle(fontSize: 11)),
                  trailing: _seleccionado?.id == d.id && _ligando
                      ? const SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : (_config['mac'] == d.id
                          ? const Icon(Icons.check_circle, color: AppTheme.success)
                          : const Icon(Icons.bluetooth, color: Colors.grey)),
                  onTap: () => _conectar(d),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  tileColor: _seleccionado?.id == d.id
                      ? AppTheme.primary.withOpacity(0.08)
                      : null,
                ))),
              ],
            ]),
          ),

          const SizedBox(height: 12),

          // ── Configurações ─────────────────────────────────────
          _SectionCard(
            title: 'Configurações',
            child: Column(children: [

              // Largura do papel
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Largura do papel'),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: '58', label: Text('58mm')),
                    ButtonSegment(value: '80', label: Text('80mm')),
                  ],
                  selected: {_largura},
                  onSelectionChanged: (v) => setState(() => _largura = v.first),
                  style: const ButtonStyle(
                    minimumSize: WidgetStatePropertyAll(Size(64, 36)),
                  ),
                ),
              ]),

              const Divider(height: 20),

              // Corte de papel
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Corte automático'),
                subtitle: const Text('Corta o papel após imprimir'),
                value: _corte,
                onChanged: (v) => setState(() => _corte = v),
                activeColor: AppTheme.primary,
              ),

              const Divider(height: 20),

              // Charset
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Charset'),
                DropdownButton<String>(
                  value: _charset,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 'CP850', child: Text('CP850 (recomendado)')),
                    DropdownMenuItem(value: 'CP437', child: Text('CP437')),
                    DropdownMenuItem(value: 'UTF8',  child: Text('UTF-8')),
                  ],
                  onChanged: (v) => setState(() => _charset = v!),
                ),
              ]),

              const SizedBox(height: 12),

              // Guardar config
              FilledButton.icon(
                onPressed: _guardarConfig,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Guardar configurações'),
              ),
            ]),
          ),

          const SizedBox(height: 12),

          // ── Teste ─────────────────────────────────────────────
          _SectionCard(
            title: 'Testar impressão',
            child: Column(children: [
              const Text(
                'Imprime um talão de teste para verificar o alinhamento e fonte.',
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: isConectado ? _imprimirTeste : null,
                icon: const Icon(Icons.print_outlined),
                label: const Text('Imprimir talão de teste'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
              if (!isConectado)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Conecta uma impressora para testar.',
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  // ── Acções ────────────────────────────────────────────────────

  Future<void> _iniciarScan() async {
    setState(() { _scanning = true; _dispositivos = []; _erro = null; _sucesso = null; });
    try {
      final lista = await ref.read(printerServiceProvider).scan();
      setState(() => _dispositivos = lista);
      if (lista.isEmpty) {
        setState(() => _erro =
            'Nenhuma impressora encontrada. Emparelha a impressora primeiro em Definicoes -> Bluetooth do Android.');
      }
    } catch (e) {
      setState(() => _erro = e.toString());
    } finally {
      setState(() => _scanning = false);
    }
  }

  Future<void> _conectar(PrinterDevice device) async {
    setState(() { _seleccionado = device; _ligando = true; _erro = null; });
    try {
      final printer = ref.read(printerServiceProvider);
      await printer.conectar(device);
      ref.read(impressoraConectadaProvider.notifier).state = true;
      setState(() { _sucesso = '${device.nome} conectada com sucesso!'; _config['mac'] = device.id; _config['nome'] = device.nome; });
    } catch (e) {
      setState(() => _erro = 'Erro ao conectar: $e');
    } finally {
      setState(() => _ligando = false);
    }
  }

  Future<void> _reconectar() async {
    setState(() { _ligando = true; _erro = null; });
    try {
      final ok = await ref.read(printerServiceProvider).reconectarGuardado();
      ref.read(impressoraConectadaProvider.notifier).state = ok;
      setState(() => ok
          ? _sucesso = 'Reconectado com sucesso!'
          : _erro = 'Não foi possível reconectar.');
    } finally {
      setState(() => _ligando = false);
    }
  }

  Future<void> _guardarConfig() async {
    await ref.read(storageProvider).salvarImpressora(
      mac:     _config['mac'] ?? '',
      nome:    _config['nome'] ?? '',
      largura: _largura,
      corte:   _corte,
      charset: _charset,
    );
    setState(() => _sucesso = 'Configurações guardadas!');
  }

  Future<void> _imprimirTeste() async {
    try {
      await ref.read(printerServiceProvider)
          .imprimirTeste('Ngolarest', largura: _largura);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Talão de teste enviado!'),
            backgroundColor: AppTheme.success));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.danger));
    }
  }
}

// ── Widget auxiliar ───────────────────────────────────────────────────
class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700, color: AppTheme.primary)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}