import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';

class MesasScreen extends ConsumerWidget {
  const MesasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alasAsync = ref.watch(alasProvider);
    final usuario   = ref.watch(sessaoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mesas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.refresh(alasProvider),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).pushNamed('/impressora'),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (value) {
              if (value == 'logout') {
                ref.read(sessaoProvider.notifier).logout().then((_) {
                  Navigator.of(context).pushReplacementNamed('/login');
                });
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'info',
                enabled: false,
                child: Text('${usuario?.nome ?? ''} (${usuario?.role ?? ''})'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(children: [
                  Icon(Icons.logout, size: 18),
                  SizedBox(width: 8),
                  Text('Sair'),
                ]),
              ),
            ],
          ),
        ],
      ),
      body: alasAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:   (e, _) => _Erro(mensagem: e.toString(), onRetry: () => ref.refresh(alasProvider)),
        data:    (alas) => _MapaMesas(alas: alas),
      ),
    );
  }
}

// ── Mapa de mesas ─────────────────────────────────────────────────────
class _MapaMesas extends StatelessWidget {
  final List<Ala> alas;
  const _MapaMesas({required this.alas});

  @override
  Widget build(BuildContext context) {
    if (alas.isEmpty) {
      return const Center(child: Text('Sem mesas configuradas.'));
    }

    return Column(
      children: [
        // Legenda
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            _LegendaItem(cor: AppTheme.mesaLivre,     label: 'Livre'),
            const SizedBox(width: 16),
            _LegendaItem(cor: AppTheme.mesaOcupada,   label: 'Ocupada'),
            const SizedBox(width: 16),
            _LegendaItem(cor: AppTheme.mesaReservada, label: 'Reservada'),
          ]),
        ),
        const Divider(height: 1),

        // Alas com mesas
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: alas.length,
            itemBuilder: (ctx, i) => _AlaSection(ala: alas[i]),
          ),
        ),
      ],
    );
  }
}

class _AlaSection extends StatelessWidget {
  final Ala ala;
  const _AlaSection({required this.ala});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            if (ala.cor != null)
              Container(
                width: 12, height: 12,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: _hexCor(ala.cor!),
                  shape: BoxShape.circle,
                ),
              ),
            Text(ala.nome,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(width: 8),
            Text('(${ala.mesas.length} mesas)',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Colors.grey)),
          ]),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.1,
          ),
          itemCount: ala.mesas.length,
          itemBuilder: (ctx, i) => _MesaCard(mesa: ala.mesas[i]),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Color _hexCor(String hex) {
    try {
      return Color(int.parse(hex.replaceAll('#', '0xFF')));
    } catch (_) {
      return Colors.grey;
    }
  }
}

class _MesaCard extends ConsumerWidget {
  final Mesa mesa;
  const _MesaCard({required this.mesa});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = AppTheme.corEstadoMesa(mesa.estado.name);

    return GestureDetector(
      onTap: () => _abrirMesa(context, ref),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: cor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cor, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              mesa.isOcupada ? Icons.table_restaurant : Icons.table_restaurant_outlined,
              color: cor, size: 28,
            ),
            const SizedBox(height: 6),
            Text(mesa.nome,
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: cor, fontSize: 13),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            if (mesa.isOcupada && mesa.pedidoActivo != null)
              Text(mesa.pedidoActivo!.totalFormatado,
                  style: TextStyle(fontSize: 11, color: cor.withOpacity(0.8))),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirMesa(BuildContext context, WidgetRef ref) async {
    if (mesa.estado == EstadoMesa.inactiva) return;

    if (mesa.isLivre) {
      // Confirmar abertura
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text('Abrir ${mesa.nome}?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, true),
                child: const Text('Abrir')),
          ],
        ),
      );
      if (confirmar != true || !context.mounted) return;

      try {
        await ref.read(pedidoProvider.notifier).abrirMesa(mesa.id);
        if (context.mounted) {
          Navigator.of(context).pushNamed('/pedido');
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.danger));
        }
      }
    } else if (mesa.isOcupada && mesa.pedidoActivo != null) {
      // Carregar pedido activo
      await ref.read(pedidoProvider.notifier).carregar(mesa.pedidoActivo!.id);
      if (context.mounted) {
        Navigator.of(context).pushNamed('/pedido');
      }
    }
  }
}

// ── Widgets auxiliares ────────────────────────────────────────────────
class _LegendaItem extends StatelessWidget {
  final Color cor;
  final String label;
  const _LegendaItem({required this.cor, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(width: 12, height: 12,
          decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ]);
  }
}

class _Erro extends StatelessWidget {
  final String mensagem;
  final VoidCallback onRetry;
  const _Erro({required this.mensagem, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.wifi_off, size: 48, color: Colors.grey),
        const SizedBox(height: 12),
        Text(mensagem, textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Tentar novamente'),
        ),
      ]),
    );
  }
}