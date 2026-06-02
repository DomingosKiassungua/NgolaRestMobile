import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../core/storage/storage_service.dart';

// ── UUIDs típicos de impressoras térmicas BLE ─────────────────────────
const _serviceUuid   = '000018f0-0000-1000-8000-00805f9b34fb';
const _charWriteUuid = '00002af1-0000-1000-8000-00805f9b34fb';

class PrinterDevice {
  final String id;   // MAC address
  final String nome;
  PrinterDevice({required this.id, required this.nome});
}

class BluetoothPrinterService {
  final StorageService _storage;

  BluetoothDevice? _device;
  BluetoothCharacteristic? _characteristic;
  bool _ligado = false;

  BluetoothPrinterService(this._storage);

  bool get isConnected => _ligado && (_device?.isConnected ?? false);

  // ── Scan ──────────────────────────────────────────────────────
  Stream<List<PrinterDevice>> scan({Duration timeout = const Duration(seconds: 8)}) async* {
    await FlutterBluePlus.startScan(timeout: timeout);

    yield* FlutterBluePlus.scanResults.map((results) => results
        .where((r) => r.device.platformName.isNotEmpty)
        .map((r) => PrinterDevice(
              id:   r.device.remoteId.str,
              nome: r.device.platformName,
            ))
        .toList());
  }

  Future<void> stopScan() => FlutterBluePlus.stopScan();

  // ── Conectar ──────────────────────────────────────────────────
  Future<void> conectar(PrinterDevice printer) async {
    _device = BluetoothDevice.fromId(printer.id);
    await _device!.connect(timeout: const Duration(seconds: 10));
    await _descobrirServico();
    _ligado = true;

    // Guardar config para reconexão automática
    await _storage.salvarImpressora(
      mac:  printer.id,
      nome: printer.nome,
    );

    // Ouvir desconexão
    _device!.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        _ligado = false;
        _reconectar();
      }
    });
  }

  /// Reconectar automaticamente ao MAC guardado.
  Future<bool> reconectarGuardado() async {
    final config = await _storage.configImpressora;
    final mac = config['mac'];
    if (mac == null) return false;

    try {
      _device = BluetoothDevice.fromId(mac);
      await _device!.connect(timeout: const Duration(seconds: 6));
      await _descobrirServico();
      _ligado = true;
      return true;
    } catch (_) {
      _ligado = false;
      return false;
    }
  }

  void desconectar() {
    _device?.disconnect();
    _ligado = false;
  }

  // ── Imprimir ──────────────────────────────────────────────────
  Future<void> imprimir(List<int> bytes) async {
    if (!isConnected) throw Exception('Impressora não conectada.');

    const chunkSize = 512;
    for (var i = 0; i < bytes.length; i += chunkSize) {
      final fim   = (i + chunkSize).clamp(0, bytes.length);
      final chunk = bytes.sublist(i, fim);
      await _characteristic!.write(chunk, withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }

  // ── ESC/POS: Consulta de Mesa ─────────────────────────────────
  Future<void> imprimirConsulta(Map<String, dynamic> dados, {
    String largura = '80',
    bool corte = true,
  }) async {
    final b = EscPosBuilder(largura: int.parse(largura));

    b.inicializar();
    b.alinhar(EscAlign.centro);
    b.negrito(true);
    b.tamanhoGrande(true);
    b.texto(dados['restaurante']?['nome'] ?? 'Restaurante');
    b.novaLinha();
    b.tamanhoGrande(false);
    b.negrito(false);

    if (dados['restaurante']?['morada'] != null && (dados['restaurante']['morada'] as String).isNotEmpty) {
      b.texto(dados['restaurante']['morada']);
      b.novaLinha();
    }

    b.alinhar(EscAlign.esquerda);
    b.separador();
    b.texto('CONSULTA DE MESA');
    b.novaLinha();
    b.texto('Mesa    : ${dados['mesa'] ?? ''}');
    b.novaLinha();
    b.texto('Ref.    : ${dados['referencia'] ?? ''}');
    b.novaLinha();
    b.texto('Pessoas : ${dados['num_pessoas'] ?? 1}');
    b.novaLinha();
    b.texto('Data    : ${dados['impresso_em'] ?? ''}');
    b.novaLinha();
    b.separador();

    // Cabeçalho items
    final col1 = b.colunas - 14;
    b.texto(_col('ARTIGO', col1) + _col('QTD', 4, dir: true) + _col('TOTAL', 10, dir: true));
    b.novaLinha();
    b.separador(char: '-');

    // Items
    for (final item in (dados['items'] as List? ?? [])) {
      final nome  = (item['nome'] as String).length > col1
          ? (item['nome'] as String).substring(0, col1)
          : item['nome'] as String;
      final qty   = '${item['quantidade']}';
      final total = _moeda(item['subtotal']);
      b.texto(_col(nome, col1) + _col(qty, 4, dir: true) + _col(total, 10, dir: true));
      b.novaLinha();
      if (item['observacao'] != null && (item['observacao'] as String).isNotEmpty) {
        b.texto('  * ${item['observacao']}');
        b.novaLinha();
      }
    }

    b.separador();
    b.negrito(true);
    b.texto(_col('TOTAL', b.colunas - 12) + _col(_moeda(dados['total']), 12, dir: true));
    b.novaLinha();
    b.negrito(false);

    if ((dados['desconto'] as num? ?? 0) > 0) {
      b.texto(_col('Desconto', b.colunas - 12) + _col('-${_moeda(dados['desconto'])}', 12, dir: true));
      b.novaLinha();
    }

    b.separador();
    b.alinhar(EscAlign.centro);
    b.texto('Documento interno - nao serve de factura');
    b.novaLinha();
    b.novaLinha();
    b.novaLinha();

    if (corte) b.cortar();

    await imprimir(b.bytes);
  }

  // ── ESC/POS: Fecho de Mesa (igual à consulta + label FECHO) ──
  Future<void> imprimirFecho(Map<String, dynamic> dados, {
    String largura = '80',
    bool corte = true,
  }) async {
    // Reutiliza o mesmo layout — só muda o título
    final dadosFecho = Map<String, dynamic>.from(dados);
    await imprimirConsulta(dadosFecho, largura: largura, corte: corte);
  }

  // ── ESC/POS: Talão de teste ───────────────────────────────────
  Future<void> imprimirTeste(String nomeRestaurante, {String largura = '80'}) async {
    final b = EscPosBuilder(largura: int.parse(largura));
    b.inicializar();
    b.alinhar(EscAlign.centro);
    b.negrito(true);
    b.texto(nomeRestaurante);
    b.novaLinha();
    b.negrito(false);
    b.texto('--- TALAO DE TESTE ---');
    b.novaLinha();
    b.texto('Impressora OK');
    b.novaLinha();
    b.texto('Largura: ${largura}mm');
    b.novaLinha();
    b.novaLinha();
    b.novaLinha();
    b.cortar();
    await imprimir(b.bytes);
  }

  // ── Privado ───────────────────────────────────────────────────
  Future<void> _descobrirServico() async {
    final servicos = await _device!.discoverServices();
    for (final s in servicos) {
      if (s.uuid.toString().toLowerCase().contains('18f0') ||
          s.isPrimary) {
        for (final c in s.characteristics) {
          if (c.properties.write || c.properties.writeWithoutResponse) {
            _characteristic = c;
            return;
          }
        }
      }
    }
    // fallback: primeiro characteristic com write
    for (final s in servicos) {
      for (final c in s.characteristics) {
        if (c.properties.write || c.properties.writeWithoutResponse) {
          _characteristic = c;
          return;
        }
      }
    }
    throw Exception('Serviço de impressão não encontrado na impressora.');
  }

  Future<void> _reconectar() async {
    await Future.delayed(const Duration(seconds: 2));
    try {
      await _device!.connect(timeout: const Duration(seconds: 6));
      await _descobrirServico();
      _ligado = true;
    } catch (_) {}
  }

  // ── Helpers de formatação ─────────────────────────────────────
  String _col(String texto, int largura, {bool dir = false}) {
    if (dir) return texto.padLeft(largura);
    return texto.padRight(largura);
  }

  String _moeda(dynamic valor) =>
      '${(valor as num).toStringAsFixed(2)} Kz';
}

// ══════════════════════════════════════════════════════════════════
// ESC/POS BUILDER — comandos em Dart
// ══════════════════════════════════════════════════════════════════
enum EscAlign { esquerda, centro, direita }

class EscPosBuilder {
  final int largura; // mm → 58mm=32 cols, 80mm=48 cols
  final List<int> _bytes = [];

  EscPosBuilder({required this.largura});

  int get colunas => largura == 58 ? 32 : 48;
  List<int> get bytes => List.unmodifiable(_bytes);

  void inicializar()  => _add([0x1B, 0x40]);
  void novaLinha()    => _add([0x0A]);

  void alinhar(EscAlign a) => _add([0x1B, 0x61, switch(a) {
    EscAlign.esquerda => 0x00,
    EscAlign.centro   => 0x01,
    EscAlign.direita  => 0x02,
  }]);

  void negrito(bool on)      => _add([0x1B, 0x45, on ? 0x01 : 0x00]);
  void tamanhoGrande(bool on) => _add([0x1D, 0x21, on ? 0x11 : 0x00]);

  void cortar() => _add([0x1D, 0x56, 0x41, 0x10]);

  void separador({String char = '='}) =>
      texto(char * colunas);

  void texto(String s) {
    // Substituir caracteres com acento para CP850 básico
    final normalizado = s
        .replaceAll('á', 'a').replaceAll('à', 'a').replaceAll('ã', 'a')
        .replaceAll('â', 'a').replaceAll('Á', 'A').replaceAll('À', 'A')
        .replaceAll('Ã', 'A').replaceAll('é', 'e').replaceAll('ê', 'e')
        .replaceAll('É', 'E').replaceAll('í', 'i').replaceAll('Í', 'I')
        .replaceAll('ó', 'o').replaceAll('ô', 'o').replaceAll('õ', 'o')
        .replaceAll('Ó', 'O').replaceAll('ú', 'u').replaceAll('Ú', 'U')
        .replaceAll('ç', 'c').replaceAll('Ç', 'C').replaceAll('ñ', 'n');
    _bytes.addAll(latin1.encode(normalizado));
  }

  void _add(List<int> cmd) => _bytes.addAll(cmd);
}
