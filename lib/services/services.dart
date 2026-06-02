import '../core/api/api_client.dart';
import '../core/storage/storage_service.dart';
import '../models/models.dart';

// ── Helper para extrair lista de qualquer resposta ────────────────────
List _extrairLista(dynamic data) {
  if (data is List) return data;
  if (data is Map) {
    if (data['data'] is List) return data['data'] as List;
    if (data['data'] is Map) return [data['data']];
  }
  return [];
}

dynamic _extrairObjeto(dynamic data) {
  if (data is Map) {
    if (data.containsKey('data')) return data['data'];
    return data;
  }
  return data;
}

// ══════════════════════════════════════════════════════════════════
// AUTH SERVICE
// ══════════════════════════════════════════════════════════════════
class AuthService {
  final ApiClient _api;
  final StorageService _storage;

  AuthService(this._api, this._storage);

  Future<Usuario> loginEmail({
    required String email,
    required String password,
  }) async {
    final res = await _api.post('/login', data: {
      'email': email,
      'password': password,
      'device_name': 'Ngolarest Flutter',
    });
    return _guardarSessao(res.data);
  }

  Future<Usuario> loginPin(String pin) async {
    final res = await _api.post('/login', data: {
      'pin': pin,
      'device_name': 'Ngolarest Flutter',
    });
    return _guardarSessao(res.data);
  }

  Future<void> logout() async {
    try { await _api.post('/logout'); } catch (_) {}
    await _storage.limparSessao();
  }

  Future<bool> get temSessao => _storage.temSessao;

  Future<Usuario> _guardarSessao(dynamic data) async {
    final map = data as Map<String, dynamic>;
    final usuario = Usuario.fromJson(map['usuario']);
    await _storage.salvarSessao(
      token:  map['token'],
      userId: usuario.id,
      nome:   usuario.nome,
      role:   usuario.role,
    );
    return usuario;
  }
}

// ══════════════════════════════════════════════════════════════════
// CARDAPIO SERVICE
// ══════════════════════════════════════════════════════════════════
class CardapioService {
  final ApiClient _api;
  final StorageService _storage;

  CardapioService(this._api, this._storage);

  Future<List<Familia>> familias({bool forcarAtualizar = false}) async {
    if (!forcarAtualizar && await _storage.cardapioValido) {
      try {
        final cache = await _storage.cardapioCache;
        if (cache != null) return _parseFamilias(cache);
      } catch (_) {
        // Cache corrompido — ir à API
      }
    }
    final res = await _api.get('/cardapio');
    final dados = res.data as Map<String, dynamic>;
    await _storage.salvarCardapio(dados);
    return _parseFamilias(dados);
  }

  List<Familia> _parseFamilias(Map<String, dynamic> dados) {
    final lista = _extrairLista(dados);
    return lista.map((f) => Familia.fromJson(f as Map<String, dynamic>)).toList();
  }

  Future<List<Artigo>> artigos(int familiaId) async {
    final res = await _api.get('/artigos', params: {'familia_id': familiaId});
    final lista = _extrairLista(res.data);
    return lista.map((a) => Artigo.fromJson(a as Map<String, dynamic>)).toList();
  }
}

// ══════════════════════════════════════════════════════════════════
// MESA SERVICE
// ══════════════════════════════════════════════════════════════════
class MesaService {
  final ApiClient _api;
  MesaService(this._api);

  Future<List<Ala>> alas() async {
    final res = await _api.get('/alas');
    final lista = _extrairLista(res.data);
    return lista.map((a) => Ala.fromJson(a as Map<String, dynamic>)).toList();
  }

  Future<List<Mesa>> mesas() async {
    final res = await _api.get('/mesas');
    final lista = _extrairLista(res.data);
    return lista.map((m) => Mesa.fromJson(m as Map<String, dynamic>)).toList();
  }

  Future<Mesa> mesa(int id) async {
    final res = await _api.get('/mesas/$id');
    return Mesa.fromJson(_extrairObjeto(res.data) as Map<String, dynamic>);
  }
}

// ══════════════════════════════════════════════════════════════════
// PEDIDO SERVICE
// ══════════════════════════════════════════════════════════════════
class PedidoService {
  final ApiClient _api;
  PedidoService(this._api);

  Future<Pedido> abrir(int mesaId, {int numPessoas = 1}) async {
    final res = await _api.post('/mesas/$mesaId/abrir', data: {
      'num_pessoas': numPessoas,
    });
    return Pedido.fromJson(_extrairObjeto(res.data) as Map<String, dynamic>);
  }

  Future<Pedido> pedido(int id) async {
    final res = await _api.get('/pedidos/$id');
    return Pedido.fromJson(_extrairObjeto(res.data) as Map<String, dynamic>);
  }

  Future<PedidoItem> adicionarItem(
    int pedidoId, {
    required int artigoId,
    required int quantidade,
    String? observacao,
  }) async {
    final res = await _api.post('/pedidos/$pedidoId/items', data: {
      'artigo_id':  artigoId,
      'quantidade': quantidade,
      if (observacao != null) 'observacao': observacao,
    });
    return PedidoItem.fromJson(res.data['item'] as Map<String, dynamic>);
  }

  Future<void> updateItem(int itemId, {int? quantidade, String? observacao}) async {
    await _api.patch('/items/$itemId', data: {
      if (quantidade != null) 'quantidade': quantidade,
      if (observacao != null) 'observacao': observacao,
    });
  }

  Future<void> cancelarItem(int itemId) async {
    await _api.delete('/items/$itemId');
  }

  Future<void> enviarCozinha(int pedidoId) async {
    await _api.post('/pedidos/$pedidoId/enviar');
  }

  Future<Pedido> fechar(int pedidoId, {double desconto = 0}) async {
    final res = await _api.post('/pedidos/$pedidoId/fechar', data: {
      if (desconto > 0) 'desconto': desconto,
    });
    return Pedido.fromJson(_extrairObjeto(res.data) as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> dadosConsulta(int pedidoId) async {
    final res = await _api.get('/pedidos/$pedidoId/consulta');
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> dadosFecho(int pedidoId) async {
    final res = await _api.get('/pedidos/$pedidoId/fecho');
    return res.data as Map<String, dynamic>;
  }
}