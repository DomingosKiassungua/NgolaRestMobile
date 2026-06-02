import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../core/storage/storage_service.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../services/bluetooth_printer_service.dart';

// ══════════════════════════════════════════════════════════════════
// INFRA
// ══════════════════════════════════════════════════════════════════
final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final storageProvider = Provider<StorageService>((ref) => StorageService());

// ══════════════════════════════════════════════════════════════════
// SERVICES
// ══════════════════════════════════════════════════════════════════
final authServiceProvider = Provider<AuthService>((ref) =>
    AuthService(ref.read(apiClientProvider), ref.read(storageProvider)));

final cardapioServiceProvider = Provider<CardapioService>((ref) =>
    CardapioService(ref.read(apiClientProvider), ref.read(storageProvider)));

final mesaServiceProvider = Provider<MesaService>((ref) =>
    MesaService(ref.read(apiClientProvider)));

final pedidoServiceProvider = Provider<PedidoService>((ref) =>
    PedidoService(ref.read(apiClientProvider)));

final printerServiceProvider = Provider<BluetoothPrinterService>((ref) =>
    BluetoothPrinterService(ref.read(storageProvider)));

// ══════════════════════════════════════════════════════════════════
// ESTADO DE SESSÃO
// ══════════════════════════════════════════════════════════════════
class SessaoNotifier extends StateNotifier<Usuario?> {
  final AuthService _auth;
  SessaoNotifier(this._auth) : super(null);

  Future<void> loginEmail(String email, String password) async {
    state = await _auth.loginEmail(email: email, password: password);
  }

  Future<void> loginPin(String pin) async {
    state = await _auth.loginPin(pin);
  }

  Future<void> logout() async {
    await _auth.logout();
    state = null;
  }
}

final sessaoProvider = StateNotifierProvider<SessaoNotifier, Usuario?>((ref) =>
    SessaoNotifier(ref.read(authServiceProvider)));

// ══════════════════════════════════════════════════════════════════
// CARDÁPIO
// ══════════════════════════════════════════════════════════════════
final familiaSeleccionadaProvider = StateProvider<Familia?>((ref) => null);

final cardapioProvider = FutureProvider.autoDispose<List<Familia>>((ref) async {
  return ref.read(cardapioServiceProvider).familias();
});

// ══════════════════════════════════════════════════════════════════
// MESAS
// ══════════════════════════════════════════════════════════════════
final alasProvider = FutureProvider.autoDispose<List<Ala>>((ref) async {
  return ref.read(mesaServiceProvider).alas();
});

final mesaDetalheProvider = FutureProvider.autoDispose.family<Mesa, int>((ref, id) async {
  return ref.read(mesaServiceProvider).mesa(id);
});

// ══════════════════════════════════════════════════════════════════
// PEDIDO ACTIVO
// ══════════════════════════════════════════════════════════════════
class PedidoNotifier extends StateNotifier<AsyncValue<Pedido?>> {
  final PedidoService _service;
  PedidoNotifier(this._service) : super(const AsyncData(null));

  Future<void> abrirMesa(int mesaId) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _service.abrir(mesaId));
  }

  Future<void> carregar(int pedidoId) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _service.pedido(pedidoId));
  }

  Future<void> adicionarItem(int artigoId, String nomeArtigo, double preco, {
    int quantidade = 1,
    String? observacao,
  }) async {
    final pedido = state.value;
    if (pedido == null) return;
    await _service.adicionarItem(pedido.id,
        artigoId: artigoId,
        quantidade: quantidade,
        observacao: observacao);
    // Recarregar pedido actualizado
    state = await AsyncValue.guard(() => _service.pedido(pedido.id));
  }

  Future<void> cancelarItem(int itemId) async {
    final pedido = state.value;
    if (pedido == null) return;
    await _service.cancelarItem(itemId);
    state = await AsyncValue.guard(() => _service.pedido(pedido.id));
  }

  Future<void> enviarCozinha() async {
    final pedido = state.value;
    if (pedido == null) return;
    await _service.enviarCozinha(pedido.id);
    state = await AsyncValue.guard(() => _service.pedido(pedido.id));
  }

  Future<Pedido> fechar({double desconto = 0}) async {
    final pedido = state.value!;
    final fechado = await _service.fechar(pedido.id, desconto: desconto);
    state = const AsyncData(null);
    return fechado;
  }

  void limpar() => state = const AsyncData(null);
}

final pedidoProvider = StateNotifierProvider<PedidoNotifier, AsyncValue<Pedido?>>((ref) =>
    PedidoNotifier(ref.read(pedidoServiceProvider)));

// ══════════════════════════════════════════════════════════════════
// IMPRESSORA
// ══════════════════════════════════════════════════════════════════
final impressoraConectadaProvider = StateProvider<bool>((ref) => false);
