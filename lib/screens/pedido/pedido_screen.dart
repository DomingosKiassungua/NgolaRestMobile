import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/bluetooth_printer_service.dart';

class PedidoScreen extends ConsumerStatefulWidget {
  const PedidoScreen({super.key});

  @override
  ConsumerState<PedidoScreen> createState() => _PedidoScreenState();
}

class _PedidoScreenState extends ConsumerState<PedidoScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  Familia? _familiaActiva;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    final pedidoAsync = ref.watch(pedidoProvider);

    return pedidoAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error:   (e, _) => Scaffold(body: Center(child: Text(e.toString()))),
      data:    (pedido) => pedido == null
          ? const Scaffold(body: Center(child: Text('Sem pedido activo.')))
          : _buildScaffold(pedido),
    );
  }

  Widget _buildScaffold(Pedido pedido) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Mesa — ${pedido.referencia}'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: [
            Tab(text: 'Cardápio'),
            Tab(text: 'Conta (${pedido.itemsActivos.length})'),
          ],
        ),
        actions: [
          // Enviar à cozinha
          if (pedido.estado == EstadoPedido.aberto)
            IconButton(
              icon: const Icon(Icons.send_outlined),
              tooltip: 'Enviar à cozinha',
              onPressed: () => _enviarCozinha(pedido),
            ),
          // Imprimir consulta
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'Imprimir consulta',
            onPressed: () => _imprimirConsulta(pedido),
          ),
          // Fechar mesa
          IconButton(
            icon: const Icon(Icons.check_circle_outline),
            tooltip: 'Fechar mesa',
            onPressed: () => _fecharMesa(pedido),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _TabCardapio(
            onAdicionar: (artigo) => _adicionarItem(artigo, pedido),
          ),
          _TabConta(pedido: pedido),
        ],
      ),
    );
  }

  // ── Acções ────────────────────────────────────────────────────
  Future<void> _adicionarItem(Artigo artigo, Pedido pedido) async {
    try {
      await ref.read(pedidoProvider.notifier).adicionarItem(
          artigo.id, artigo.nome, artigo.preco);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${artigo.nome} adicionado'),
          duration: const Duration(seconds: 1),
          backgroundColor: AppTheme.success,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppTheme.danger,
        ));
      }
    }
  }

  Future<void> _enviarCozinha(Pedido pedido) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Enviar à cozinha?'),
        content: Text('${pedido.itemsActivos.where((i) => i.estado == 'pendente').length} item(s) pendente(s)'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Não')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enviar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(pedidoProvider.notifier).enviarCozinha();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enviado à cozinha!'), backgroundColor: AppTheme.success));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.danger));
    }
  }

  Future<void> _imprimirConsulta(Pedido pedido) async {
    try {
      final printer = ref.read(printerServiceProvider);
      if (!printer.isConnected) {
        final ok = await printer.reconectarGuardado();
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Impressora não conectada. Vai às configurações.'),
            backgroundColor: AppTheme.warning,
          ));
          return;
        }
      }
      final dados = await ref.read(pedidoServiceProvider).dadosConsulta(pedido.id);
      final config = await ref.read(storageProvider).configImpressora;
      await printer.imprimirConsulta(dados,
          largura: config['largura'] ?? '80',
          corte: config['corte'] == 'true');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Consulta impressa!'), backgroundColor: AppTheme.success));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.danger));
    }
  }

  Future<void> _fecharMesa(Pedido pedido) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Fechar mesa?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Total: ${pedido.totalFormatado}'),
          const SizedBox(height: 4),
          const Text('A mesa ficará livre.', style: TextStyle(color: Colors.grey)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      final fechado = await ref.read(pedidoProvider.notifier).fechar();

      // Imprimir fecho automaticamente
      final printer = ref.read(printerServiceProvider);
      if (printer.isConnected) {
        final dados = await ref.read(pedidoServiceProvider).dadosFecho(fechado.id);
        final config = await ref.read(storageProvider).configImpressora;
        await printer.imprimirFecho(dados,
            largura: config['largura'] ?? '80',
            corte: config['corte'] == 'true');
      }

      if (mounted) {
        ref.refresh(alasProvider);
        Navigator.of(context).pop(); // voltar ao mapa de mesas
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mesa fechada!'), backgroundColor: AppTheme.success));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.danger));
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }
}

// ══════════════════════════════════════════════════════════════════
// TAB CARDÁPIO
// ══════════════════════════════════════════════════════════════════
class _TabCardapio extends ConsumerStatefulWidget {
  final void Function(Artigo) onAdicionar;
  const _TabCardapio({required this.onAdicionar});

  @override
  ConsumerState<_TabCardapio> createState() => _TabCardapioState();
}

class _TabCardapioState extends ConsumerState<_TabCardapio> {
  Familia? _familiaActiva;
  List<Artigo> _artigos = [];
  bool _loadingArtigos = false;
  String? _erroArtigos;

  @override
  Widget build(BuildContext context) {
    final cardapioAsync = ref.watch(cardapioProvider);

    return cardapioAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:   (e, _) => Center(child: Text(e.toString())),
      data:    (familias) {
        if (familias.isEmpty) return const Center(child: Text('Sem artigos disponíveis.'));

        // Carregar família inicial só uma vez
        if (_familiaActiva == null) {
          _familiaActiva = familias.first;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _carregarArtigos(_familiaActiva!);
          });
        }

        return Column(
          children: [
            // Scroll horizontal de famílias
            SizedBox(
              height: 48,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: familias.length,
                itemBuilder: (_, i) {
                  final f = familias[i];
                  final sel = _familiaActiva?.id == f.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.nome),
                      selected: sel,
                      selectedColor: AppTheme.primary,
                      labelStyle: TextStyle(
                          color: sel ? Colors.white : null,
                          fontWeight: sel ? FontWeight.w600 : null),
                      onSelected: (_) {
                        setState(() {
                          _familiaActiva = f;
                          _artigos = [];
                        });
                        _carregarArtigos(f);
                      },
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),

            // Grid de artigos
            Expanded(
              child: _loadingArtigos
                  ? const Center(child: CircularProgressIndicator())
                  : _erroArtigos != null
                      ? Center(child: Text(_erroArtigos!))
                      : _artigos.isEmpty
                          ? const Center(child: Text('Sem artigos nesta família.'))
                          : GridView.builder(
                              padding: const EdgeInsets.all(12),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 0.88,
                              ),
                              itemCount: _artigos.length,
                              itemBuilder: (_, i) => _ArtigoCard(
                                artigo: _artigos[i],
                                onTap: () => widget.onAdicionar(_artigos[i]),
                              ),
                            ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _carregarArtigos(Familia familia) async {
    if (!mounted) return;
    setState(() { _loadingArtigos = true; _erroArtigos = null; });
    try {
      final lista = await ref.read(cardapioServiceProvider).artigos(familia.id);
      if (!mounted) return;
      setState(() { _artigos = lista; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _erroArtigos = e.toString(); });
    } finally {
      if (mounted) setState(() { _loadingArtigos = false; });
    }
  }
}

class _ArtigoCard extends StatelessWidget {
  final Artigo artigo;
  final VoidCallback onTap;
  const _ArtigoCard({required this.artigo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: artigo.imagem != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(artigo.imagem!,
                            fit: BoxFit.cover, width: double.infinity,
                            errorBuilder: (_, __, ___) => const _SemImagem()),
                      )
                    : const _SemImagem(),
              ),
              const SizedBox(height: 8),
              Text(artigo.nome,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(artigo.precoFormatado,
                    style: const TextStyle(color: AppTheme.primary,
                        fontWeight: FontWeight.w700, fontSize: 13)),
                Container(
                  decoration: const BoxDecoration(
                    color: AppTheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 20),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _SemImagem extends StatelessWidget {
  const _SemImagem();
  @override
  Widget build(BuildContext context) => Container(
      decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8)),
      child: const Icon(Icons.fastfood_outlined, color: Colors.grey, size: 36));
}

// ══════════════════════════════════════════════════════════════════
// TAB CONTA
// ══════════════════════════════════════════════════════════════════
class _TabConta extends ConsumerWidget {
  final Pedido pedido;
  const _TabConta({required this.pedido});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = pedido.itemsActivos;

    if (items.isEmpty) {
      return const Center(child: Text('Sem itens no pedido.'));
    }

    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) => _ItemRow(
              item: items[i],
              onCancelar: () => ref.read(pedidoProvider.notifier).cancelarItem(items[i].id),
            ),
          ),
        ),

        // Rodapé com total
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08),
                blurRadius: 8, offset: const Offset(0, -2))],
          ),
          child: Column(children: [
            if (pedido.desconto > 0) ...[
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Subtotal'),
                Text(pedido.subtotal.toStringAsFixed(2) + ' Kz'),
              ]),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Desconto', style: TextStyle(color: AppTheme.success)),
                Text('-${pedido.desconto.toStringAsFixed(2)} Kz',
                    style: const TextStyle(color: AppTheme.success)),
              ]),
              const Divider(),
            ],
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('TOTAL',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(pedido.totalFormatado,
                  style: const TextStyle(fontWeight: FontWeight.w700,
                      fontSize: 18, color: AppTheme.primary)),
            ]),
          ]),
        ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  final PedidoItem item;
  final VoidCallback onCancelar;
  const _ItemRow({required this.item, required this.onCancelar});

  @override
  Widget build(BuildContext context) {
    final estadoCor = switch(item.estado) {
      'pendente'   => AppTheme.warning,
      'em_preparo' => AppTheme.info,
      'pronto'     => AppTheme.success,
      _            => Colors.grey,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        // Quantidade
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8)),
          child: Center(child: Text('${item.quantidade}x',
              style: const TextStyle(fontWeight: FontWeight.w700,
                  color: AppTheme.primary, fontSize: 12))),
        ),
        const SizedBox(width: 10),

        // Nome e obs
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.nomeArtigo,
                style: const TextStyle(fontWeight: FontWeight.w500)),
            if (item.observacao != null && item.observacao!.isNotEmpty)
              Text(item.observacao!,
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ]),
        ),

        // Estado
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
              color: estadoCor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(6)),
          child: Text(item.estado,
              style: TextStyle(fontSize: 10, color: estadoCor,
                  fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 8),

        // Subtotal
        Text(item.subtotalFormatado,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(width: 4),

        // Cancelar
        IconButton(
          icon: const Icon(Icons.close, size: 18, color: Colors.grey),
          onPressed: onCancelar,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        ),
      ]),
    );
  }
}