import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

// ── Normaliza Map<dynamic,dynamic> → Map<String,dynamic> recursivamente
dynamic _normalizar(dynamic v) {
  if (v is Map) {
    return Map<String, dynamic>.fromEntries(
      v.entries.map((e) => MapEntry(e.key.toString(), _normalizar(e.value))),
    );
  }
  if (v is List) return v.map(_normalizar).toList();
  return v;
}

class StorageService {
  static const _secureStorage = FlutterSecureStorage();

  // ── Chaves ────────────────────────────────────────────────────
  static const _kToken        = 'auth_token';
  static const _kUserId       = 'user_id';
  static const _kUserNome     = 'user_nome';
  static const _kUserRole     = 'user_role';
  static const _kPrinterMac   = 'printer_mac';
  static const _kPrinterNome  = 'printer_nome';
  static const _kPrinterLarg  = 'printer_largura';  // '58' ou '80'
  static const _kPrinterCorte = 'printer_corte';    // 'true'/'false'
  static const _kPrinterChar  = 'printer_charset';  // 'CP850' etc.

  // ── Token / Sessão ────────────────────────────────────────────
  Future<void> salvarSessao({
    required String token,
    required int userId,
    required String nome,
    required String role,
  }) async {
    await Future.wait([
      _secureStorage.write(key: _kToken,    value: token),
      _secureStorage.write(key: _kUserId,   value: userId.toString()),
      _secureStorage.write(key: _kUserNome, value: nome),
      _secureStorage.write(key: _kUserRole, value: role),
    ]);
  }

  Future<String?> get token    => _secureStorage.read(key: _kToken);
  Future<String?> get userNome => _secureStorage.read(key: _kUserNome);
  Future<String?> get userRole => _secureStorage.read(key: _kUserRole);

  Future<bool> get temSessao async => (await token) != null;

  Future<void> limparSessao() async {
    await Future.wait([
      _secureStorage.delete(key: _kToken),
      _secureStorage.delete(key: _kUserId),
      _secureStorage.delete(key: _kUserNome),
      _secureStorage.delete(key: _kUserRole),
    ]);
  }

  // ── Impressora ────────────────────────────────────────────────
  Future<void> salvarImpressora({
    required String mac,
    required String nome,
    String largura  = '80',
    bool corte      = true,
    String charset  = 'CP850',
  }) async {
    await Future.wait([
      _secureStorage.write(key: _kPrinterMac,   value: mac),
      _secureStorage.write(key: _kPrinterNome,  value: nome),
      _secureStorage.write(key: _kPrinterLarg,  value: largura),
      _secureStorage.write(key: _kPrinterCorte, value: corte.toString()),
      _secureStorage.write(key: _kPrinterChar,  value: charset),
    ]);
  }

  Future<Map<String, String?>> get configImpressora async => {
    'mac'     : await _secureStorage.read(key: _kPrinterMac),
    'nome'    : await _secureStorage.read(key: _kPrinterNome),
    'largura' : await _secureStorage.read(key: _kPrinterLarg)  ?? '80',
    'corte'   : await _secureStorage.read(key: _kPrinterCorte) ?? 'true',
    'charset' : await _secureStorage.read(key: _kPrinterChar)  ?? 'CP850',
  };

  Future<bool> get temImpressoraConfigurada async =>
      (await _secureStorage.read(key: _kPrinterMac)) != null;

  Future<void> limparImpressora() async {
    await Future.wait([
      _secureStorage.delete(key: _kPrinterMac),
      _secureStorage.delete(key: _kPrinterNome),
    ]);
  }

  // ── Cache Hive — Cardápio ─────────────────────────────────────
  static const _boxCardapio = 'cardapio';

  Future<void> salvarCardapio(Map<String, dynamic> dados) async {
    final box = await Hive.openBox(_boxCardapio);
    // Guardar como JSON string — evita o problema Map<dynamic,dynamic> do Hive
    await box.put('dados', jsonEncode(dados));
    await box.put('timestamp', DateTime.now().toIso8601String());
  }

  Future<Map<String, dynamic>?> get cardapioCache async {
    final box = await Hive.openBox(_boxCardapio);
    final raw = box.get('dados');
    if (raw == null) return null;
    // Se já for String (novo formato) — deserializar
    if (raw is String) {
      return _normalizar(jsonDecode(raw)) as Map<String, dynamic>;
    }
    // Fallback para formato antigo (Map directo)
    return _normalizar(raw) as Map<String, dynamic>;
  }

  Future<bool> get cardapioValido async {
    final box  = await Hive.openBox(_boxCardapio);
    final ts   = box.get('timestamp') as String?;
    if (ts == null) return false;
    final diff = DateTime.now().difference(DateTime.parse(ts));
    return diff.inHours < 24; // cache válido por 24h
  }

  // ── Cache Hive — Rascunho de pedido ──────────────────────────
  static const _boxRascunho = 'rascunho';

  Future<void> salvarRascunho(int mesaId, List<Map<String, dynamic>> items) async {
    final box = await Hive.openBox(_boxRascunho);
    await box.put('mesa_$mesaId', jsonEncode(items));
  }

  Future<List<Map<String, dynamic>>?> getRascunho(int mesaId) async {
    final box = await Hive.openBox(_boxRascunho);
    final raw = box.get('mesa_$mesaId');
    if (raw == null) return null;
    if (raw is String) {
      final lista = jsonDecode(raw) as List;
      return lista.map((i) => _normalizar(i) as Map<String, dynamic>).toList();
    }
    return (raw as List).map((i) => _normalizar(i) as Map<String, dynamic>).toList();
  }

  Future<void> limparRascunho(int mesaId) async {
    final box = await Hive.openBox(_boxRascunho);
    await box.delete('mesa_$mesaId');
  }
}