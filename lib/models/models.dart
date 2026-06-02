import 'package:equatable/equatable.dart';

// ══════════════════════════════════════════════════════════════════
// FAMILIA
// ══════════════════════════════════════════════════════════════════
class Familia extends Equatable {
  final int id;
  final String nome;
  final String? descricao;
  final String? cor;
  final int ordem;
  final int totalArtigos;

  const Familia({
    required this.id,
    required this.nome,
    this.descricao,
    this.cor,
    required this.ordem,
    this.totalArtigos = 0,
  });

  factory Familia.fromJson(Map<String, dynamic> j) => Familia(
    id:            _int(j['id']),
    nome:          j['nome']?.toString() ?? '',
    descricao:     j['descricao']?.toString(),
    cor:           j['cor']?.toString(),
    ordem:         _int(j['ordem'] ?? 0),
    totalArtigos:  _int(j['total_artigos'] ?? 0),
  );

  @override
  List<Object?> get props => [id];
}

// ══════════════════════════════════════════════════════════════════
// ARTIGO
// ══════════════════════════════════════════════════════════════════
class Artigo extends Equatable {
  final int id;
  final int familiaId;
  final String nome;
  final String? descricao;
  final double preco;
  final String? unidade;
  final String? imagem;
  final bool disponivel;
  final int ordem;

  const Artigo({
    required this.id,
    required this.familiaId,
    required this.nome,
    this.descricao,
    required this.preco,
    this.unidade,
    this.imagem,
    required this.disponivel,
    required this.ordem,
  });

  factory Artigo.fromJson(Map<String, dynamic> j) => Artigo(
    id:         _int(j['id']),
    familiaId:  _int(j['familia_id']),
    nome:       j['nome']?.toString() ?? '',
    descricao:  j['descricao']?.toString(),
    preco:      _double(j['preco']),
    unidade:    j['unidade']?.toString(),
    imagem:     j['imagem']?.toString(),
    disponivel: j['disponivel'] == true || j['disponivel'] == 1,
    ordem:      _int(j['ordem'] ?? 0),
  );

  String get precoFormatado => '${preco.toStringAsFixed(2)} Kz';

  @override
  List<Object?> get props => [id];
}

// ══════════════════════════════════════════════════════════════════
// ALA
// ══════════════════════════════════════════════════════════════════
class Ala extends Equatable {
  final int id;
  final String nome;
  final String? cor;
  final int ordem;
  final List<Mesa> mesas;

  const Ala({
    required this.id,
    required this.nome,
    this.cor,
    required this.ordem,
    this.mesas = const [],
  });

  factory Ala.fromJson(Map<String, dynamic> j) => Ala(
    id:    _int(j['id']),
    nome:  j['nome']?.toString() ?? '',
    cor:   j['cor']?.toString(),
    ordem: _int(j['ordem'] ?? 0),
    mesas: _normalizarLista(j['mesas'] as List? ?? [])
        .map((m) => Mesa.fromJson(_toStringMap(m)))
        .toList(),
  );

  @override
  List<Object?> get props => [id];
}

// ══════════════════════════════════════════════════════════════════
// MESA
// ══════════════════════════════════════════════════════════════════
enum EstadoMesa { livre, ocupada, reservada, inactiva }

class Mesa extends Equatable {
  final int id;
  final String nome;
  final int? capacidade;
  final EstadoMesa estado;
  final int ordem;
  final Pedido? pedidoActivo;

  const Mesa({
    required this.id,
    required this.nome,
    this.capacidade,
    required this.estado,
    required this.ordem,
    this.pedidoActivo,
  });

  factory Mesa.fromJson(Map<String, dynamic> j) => Mesa(
    id:           j['id'],
    nome:         j['nome'] ?? 'Mesa ${j['id']}',
    capacidade:   j['capacidade'],
    estado:       _parseEstado(j['estado']),
    ordem:        j['ordem'] ?? 0,
    pedidoActivo: j['pedido_activo'] != null
        ? Pedido.fromJson(j['pedido_activo'] as Map<String, dynamic>)
        : null,
  );

  static EstadoMesa _parseEstado(String? s) => switch (s) {
    'livre'     => EstadoMesa.livre,
    'ocupada'   => EstadoMesa.ocupada,
    'reservada' => EstadoMesa.reservada,
    _           => EstadoMesa.inactiva,
  };

  bool get isLivre   => estado == EstadoMesa.livre;
  bool get isOcupada => estado == EstadoMesa.ocupada;

  @override
  List<Object?> get props => [id, estado];
}

// ══════════════════════════════════════════════════════════════════
// PEDIDO
// ══════════════════════════════════════════════════════════════════
enum EstadoPedido { aberto, enviado, pago, cancelado }

class Pedido extends Equatable {
  final int id;
  final String referencia;
  final EstadoPedido estado;
  final int numPessoas;
  final double subtotal;
  final double desconto;
  final double total;
  final DateTime? openedAt;
  final DateTime? closedAt;
  final List<PedidoItem> items;

  const Pedido({
    required this.id,
    required this.referencia,
    required this.estado,
    required this.numPessoas,
    required this.subtotal,
    required this.desconto,
    required this.total,
    this.openedAt,
    this.closedAt,
    this.items = const [],
  });

  factory Pedido.fromJson(Map<String, dynamic> j) => Pedido(
    id:          _int(j['id']),
    referencia:  j['referencia']?.toString() ?? '',
    estado:      _parseEstado(j['estado']?.toString()),
    numPessoas:  _int(j['num_pessoas'] ?? 1),
    subtotal:    _double(j['subtotal']),
    desconto:    _double(j['desconto']),
    total:       _double(j['total']),
    openedAt:    j['opened_at'] != null ? DateTime.tryParse(j['opened_at'].toString()) : null,
    closedAt:    j['closed_at'] != null ? DateTime.tryParse(j['closed_at'].toString()) : null,
    items:       _normalizarLista(j['items'] as List? ?? [])
        .map((i) => PedidoItem.fromJson(_toStringMap(i)))
        .toList(),
  );

  static EstadoPedido _parseEstado(String? s) => switch (s) {
    'aberto'    => EstadoPedido.aberto,
    'enviado'   => EstadoPedido.enviado,
    'pago'      => EstadoPedido.pago,
    _           => EstadoPedido.cancelado,
  };

  bool get isAberto => estado == EstadoPedido.aberto || estado == EstadoPedido.enviado;

  List<PedidoItem> get itemsActivos =>
      items.where((i) => i.estado != 'cancelado').toList();

  String get totalFormatado => '${total.toStringAsFixed(2)} Kz';

  @override
  List<Object?> get props => [id, estado, total];
}

// ══════════════════════════════════════════════════════════════════
// PEDIDO ITEM
// ══════════════════════════════════════════════════════════════════
class PedidoItem extends Equatable {
  final int id;
  final int artigoId;
  final String nomeArtigo;
  final String? unidade;
  final int quantidade;
  final double precoUnit;
  final double subtotal;
  final String? observacao;
  final String estado;
  final int ordem;

  const PedidoItem({
    required this.id,
    required this.artigoId,
    required this.nomeArtigo,
    this.unidade,
    required this.quantidade,
    required this.precoUnit,
    required this.subtotal,
    this.observacao,
    required this.estado,
    required this.ordem,
  });

  factory PedidoItem.fromJson(Map<String, dynamic> j) {
    final artigo = j['artigo'] != null ? _toStringMap(j['artigo']) : null;
    return PedidoItem(
      id:          _int(j['id']),
      artigoId:    _int(j['artigo_id']),
      nomeArtigo:  artigo?['nome']?.toString() ?? j['nome']?.toString() ?? '—',
      unidade:     artigo?['unidade']?.toString() ?? j['unidade']?.toString(),
      quantidade:  _int(j['quantidade']),
      precoUnit:   _double(j['preco_unit']),
      subtotal:    _double(j['subtotal']),
      observacao:  j['observacao']?.toString(),
      estado:      j['estado']?.toString() ?? 'pendente',
      ordem:       _int(j['ordem'] ?? 0),
    );
  }

  String get subtotalFormatado => '${subtotal.toStringAsFixed(2)} Kz';

  PedidoItem copyWith({int? quantidade, String? observacao}) => PedidoItem(
    id: id, artigoId: artigoId, nomeArtigo: nomeArtigo, unidade: unidade,
    quantidade: quantidade ?? this.quantidade,
    precoUnit: precoUnit,
    subtotal: precoUnit * (quantidade ?? this.quantidade),
    observacao: observacao ?? this.observacao,
    estado: estado, ordem: ordem,
  );

  @override
  List<Object?> get props => [id, quantidade, estado];
}

// ══════════════════════════════════════════════════════════════════
// USUARIO
// ══════════════════════════════════════════════════════════════════
class Usuario extends Equatable {
  final int id;
  final String nome;
  final String email;
  final String role;

  const Usuario({
    required this.id,
    required this.nome,
    required this.email,
    required this.role,
  });

  factory Usuario.fromJson(Map<String, dynamic> j) => Usuario(
    id:    _int(j['id']),
    nome:  j['nome']?.toString() ?? j['name']?.toString() ?? '',
    email: j['email']?.toString() ?? '',
    role:  j['role']?.toString() ?? 'empregado',
  );

  bool get isAdmin    => role == 'admin';
  bool get isEmpregado => role == 'empregado';

  @override
  List<Object?> get props => [id];
}

// ══════════════════════════════════════════════════════════════════
// HELPERS DE CONVERSÃO SEGURA
// ══════════════════════════════════════════════════════════════════

/// Converte qualquer valor para int de forma segura
int _int(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is double) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

/// Converte qualquer valor para double de forma segura
double _double(dynamic v) {
  if (v == null) return 0.0;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0.0;
}

/// Converte Map<dynamic, dynamic> para Map<String, dynamic>
Map<String, dynamic> _toStringMap(dynamic m) {
  if (m is Map<String, dynamic>) return _normalizar(m);
  if (m is Map) return _normalizar(m.map((k, v) => MapEntry(k.toString(), v)));
  return {};
}

/// Normaliza recursivamente todo o mapa — converte todos os maps e listas aninhados
Map<String, dynamic> _normalizar(Map<String, dynamic> m) {
  return m.map((k, v) {
    if (v is Map) return MapEntry(k, _toStringMap(v));
    if (v is List) return MapEntry(k, _normalizarLista(v));
    return MapEntry(k, v);
  });
}

List _normalizarLista(List lista) {
  return lista.map((item) {
    if (item is Map) return _toStringMap(item);
    if (item is List) return _normalizarLista(item);
    return item;
  }).toList();
}