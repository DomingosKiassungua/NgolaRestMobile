import 'dart:convert';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../core/storage/storage_service.dart';

// ══════════════════════════════════════════════════════════════════
// PRINTER DEVICE — wrapper simples, compatível com o ecrã
// ══════════════════════════════════════════════════════════════════
class PrinterDevice {
  final String id;   // MAC address
  final String nome;

  PrinterDevice({required this.id, required this.nome});

  factory PrinterDevice.fromBluetoothInfo(BluetoothInfo info) =>
      PrinterDevice(id: info.macAdress, nome: info.name);

  @override
  String toString() => '$nome ($id)';
}

// ══════════════════════════════════════════════════════════════════
// BLUETOOTH PRINTER SERVICE
// ══════════════════════════════════════════════════════════════════
class BluetoothPrinterService {
  final StorageService _storage;
  bool _ligado = false;

  BluetoothPrinterService(this._storage);

  bool get isConnected => _ligado;

  // ── Listar impressoras emparelhadas ───────────────────────────
  Future<List<PrinterDevice>> scan() async {
    final bluetoothActivo = await PrintBluetoothThermal.bluetoothEnabled;
    if (!bluetoothActivo) {
      throw Exception(
          'Bluetooth nao esta activado. Activa o Bluetooth nas definicoes do dispositivo.');
    }
    final lista = await PrintBluetoothThermal.pairedBluetooths;
    return lista.map((info) => PrinterDevice.fromBluetoothInfo(info)).toList();
  }

  // ── Conectar por PrinterDevice ────────────────────────────────
  Future<bool> conectar(PrinterDevice device) async {
    _ligado = await PrintBluetoothThermal.connect(
      macPrinterAddress: device.id,
    );
    if (_ligado) {
      await _storage.salvarImpressora(
        mac:  device.id,
        nome: device.nome,
      );
    }
    return _ligado;
  }

  // ── Reconectar ao MAC guardado automaticamente ────────────────
  Future<bool> reconectarGuardado() async {
    final config = await _storage.configImpressora;
    final mac = config['mac'];
    if (mac == null) return false;
    try {
      _ligado = await PrintBluetoothThermal.connect(
        macPrinterAddress: mac,
      );
      return _ligado;
    } catch (_) {
      _ligado = false;
      return false;
    }
  }

  // ── Verificar estado da ligação ───────────────────────────────
  Future<bool> verificarLigacao() async {
    _ligado = await PrintBluetoothThermal.connectionStatus;
    return _ligado;
  }

  // ── Desconectar ───────────────────────────────────────────────
  Future<void> desconectar() async {
    await PrintBluetoothThermal.disconnect;
    _ligado = false;
  }

  // ── Enviar bytes ESC/POS para a impressora ────────────────────
  Future<void> imprimir(List<int> bytes) async {
    final ligado = await verificarLigacao();
    if (!ligado) throw Exception('Impressora nao conectada.');
    final resultado = await PrintBluetoothThermal.writeBytes(bytes);
    if (!resultado) throw Exception('Falha ao enviar dados para a impressora.');
  }

  // ══════════════════════════════════════════════════════════════
  // TEMPLATES DE IMPRESSÃO
  // ══════════════════════════════════════════════════════════════

  // ── Consulta de Mesa ─────────────────────────────────────────
  Future<void> imprimirConsulta(
    Map<String, dynamic> dados, {
    String largura = '80',
    bool corte = true,
  }) async {
    final b = EscPosBuilder(largura: int.parse(largura));

    b.inicializar();
    b.alinhar(EscAlign.centro);
    b.negrito(true);
    b.textoCentradoGrande(dados['restaurante']?['nome'] ?? 'Restaurante');
    b.novaLinha();
    b.negrito(false);

    final morada = dados['restaurante']?['morada'] as String? ?? '';
    if (morada.isNotEmpty) { b.textoCentrado(morada); b.novaLinha(); }

    final telefone = dados['restaurante']?['telefone'] as String? ?? '';
    if (telefone.isNotEmpty) { b.texto('Tel: $telefone'); b.novaLinha(); }

    b.alinhar(EscAlign.esquerda);
    b.separador();
    b.negrito(true);
    b.texto('CONSULTA DE MESA');
    b.negrito(false);
    b.novaLinha();
    b.texto('Mesa     : ${dados['mesa'] ?? ''}');
    b.novaLinha();

    final ala = dados['ala'] as String? ?? '';
    if (ala.isNotEmpty) { b.texto('Sector   : $ala'); b.novaLinha(); }

    b.texto('Ref.     : ${dados['referencia'] ?? ''}');
    b.novaLinha();
    b.texto('Pessoas  : ${dados['num_pessoas'] ?? 1}');
    b.novaLinha();
    b.texto('Abertura : ${dados['aberto_em'] ?? ''}');
    b.novaLinha();
    b.texto('Impresso : ${dados['impresso_em'] ?? ''}');
    b.novaLinha();
    b.separador();

    final colNome = b.colunas - 14;
    b.texto(_col('ARTIGO', colNome) + _col('QT', 3, dir: true) + _col('TOTAL', 11, dir: true));
    b.novaLinha();
    b.separador(char: '-');

    for (final item in (dados['items'] as List? ?? [])) {
      final nome = item['nome'] as String;
      final nomeCorte = nome.length > colNome ? nome.substring(0, colNome) : nome;
      b.texto(_col(nomeCorte, colNome) + _col('${item['quantidade']}', 3, dir: true) + _col(_moeda(item['subtotal']), 11, dir: true));
      b.novaLinha();
      final obs = item['observacao'] as String? ?? '';
      if (obs.isNotEmpty) { b.texto('  * $obs'); b.novaLinha(); }
    }

    b.separador();
    if ((dados['desconto'] as num? ?? 0) > 0) {
      b.texto(_col('Subtotal', b.colunas - 14) + _col(_moeda(dados['subtotal']), 14, dir: true));
      b.novaLinha();
      b.texto(_col('Desconto', b.colunas - 14) + _col('-${_moeda(dados['desconto'])}', 14, dir: true));
      b.novaLinha();
      b.separador(char: '-');
    }

    b.negrito(true);
    final totalStr = _moeda(dados['total']);
    final totalCol = totalStr.length + 1; 
    final labelCol = b.colunas - totalCol;
    b.texto(_col('TOTAL', labelCol) + _col(totalStr, totalCol, dir: true));
    b.novaLinha();
    b.negrito(false);
    b.separador();
    b.alinhar(EscAlign.centro);
    b.texto('Documento interno');
    b.novaLinha();
    b.texto('Nao serve de factura');
    b.novaLinha();
    b.novaLinha();
    b.novaLinha();
    if (corte) b.cortar();

    await imprimir(b.bytes);
  }

  // ── Fecho de Mesa ─────────────────────────────────────────────
  Future<void> imprimirFecho(
    Map<String, dynamic> dados, {
    String largura = '80',
    bool corte = true,
  }) async {
    final b = EscPosBuilder(largura: int.parse(largura));

    b.inicializar();
    b.alinhar(EscAlign.centro);
    b.negrito(true);
    b.textoCentradoGrande(dados['restaurante']?['nome'] ?? 'Restaurante');
    b.novaLinha();
    b.negrito(false);

    final morada = dados['restaurante']?['morada'] as String? ?? '';
    if (morada.isNotEmpty) { b.textoCentrado(morada); b.novaLinha(); }

    b.alinhar(EscAlign.esquerda);
    b.separador();
    b.negrito(true);
    b.texto('FECHO DE MESA');
    b.negrito(false);
    b.novaLinha();
    b.texto('Mesa     : ${dados['mesa'] ?? ''}');
    b.novaLinha();

    final ala = dados['ala'] as String? ?? '';
    if (ala.isNotEmpty) { b.texto('Sector   : $ala'); b.novaLinha(); }

    b.texto('Ref.     : ${dados['referencia'] ?? ''}');
    b.novaLinha();
    b.texto('Abertura : ${dados['aberto_em'] ?? ''}');
    b.novaLinha();
    b.texto('Fecho    : ${dados['fechado_em'] ?? ''}');
    b.novaLinha();
    b.texto('Impresso : ${dados['impresso_em'] ?? ''}');
    b.novaLinha();
    b.separador();

    final colNome = b.colunas - 14;
    b.texto(_col('ARTIGO', colNome) + _col('QT', 3, dir: true) + _col('TOTAL', 11, dir: true));
    b.novaLinha();
    b.separador(char: '-');

    for (final item in (dados['items'] as List? ?? [])) {
      final nome = item['nome'] as String;
      final nomeCorte = nome.length > colNome ? nome.substring(0, colNome) : nome;
      b.texto(_col(nomeCorte, colNome) + _col('${item['quantidade']}', 3, dir: true) + _col(_moeda(item['subtotal']), 11, dir: true));
      b.novaLinha();
      final obs = item['observacao'] as String? ?? '';
      if (obs.isNotEmpty) { b.texto('  * $obs'); b.novaLinha(); }
    }

    b.separador();
    if ((dados['desconto'] as num? ?? 0) > 0) {
      b.texto(_col('Subtotal', b.colunas - 14) + _col(_moeda(dados['subtotal']), 14, dir: true));
      b.novaLinha();
      b.texto(_col('Desconto', b.colunas - 14) + _col('-${_moeda(dados['desconto'])}', 14, dir: true));
      b.novaLinha();
      b.separador(char: '-');
    }

    // BLOCO DO TOTAL CORRIGIDO (Evita a distorção horizontal)
    b.negrito(true);
    b.tamanhoGrande(true);
    
    final colunasGrandes = b.colunas ~/ 2; 
    final totalStr = _moeda(dados['total']);
    final espacoLabel = colunasGrandes - totalStr.length;

    b.texto(_col('TOTAL', espacoLabel) + _col(totalStr, totalStr.length, dir: true));
    b.novaLinha();
    
    b.tamanhoGrande(false);
    b.negrito(false);
    b.separador();
    
    b.alinhar(EscAlign.centro);
    b.texto('Obrigado pela preferencia!');
    b.novaLinha();
    b.texto('Documento interno - nao serve de factura');
    b.novaLinha();
    b.novaLinha();
    b.novaLinha();
    if (corte) b.cortar();

    await imprimir(b.bytes);
  }

  // ── Talão de Teste ────────────────────────────────────────────
  Future<void> imprimirTeste(String nomeRestaurante, {String largura = '80'}) async {
    final b = EscPosBuilder(largura: int.parse(largura));

    b.inicializar();
    b.alinhar(EscAlign.centro);
    b.negrito(true);
    b.textoCentradoGrande(nomeRestaurante);
    b.novaLinha();
    b.negrito(false);
    b.separador();
    b.texto('TALAO DE TESTE');
    b.novaLinha();
    b.separador(char: '-');
    b.alinhar(EscAlign.esquerda);
    b.texto('Impressora : OK');
    b.novaLinha();
    b.texto('Largura    : ${largura}mm');
    b.novaLinha();
    b.texto('Colunas    : ${int.parse(largura) == 58 ? 32 : 48}');
    b.novaLinha();
    b.texto('Bluetooth  : SPP');
    b.novaLinha();
    b.separador();
    b.alinhar(EscAlign.centro);
    b.texto('1234567890');
    b.novaLinha();
    b.texto('ABCDEFGHIJKLMNOPQRSTUVWXYZ');
    b.novaLinha();
    b.texto('abcdefghijklmnopqrstuvwxyz');
    b.novaLinha();
    b.separador();
    b.novaLinha();
    b.novaLinha();
    b.novaLinha();
    b.cortar();

    await imprimir(b.bytes);
  }

  // ── Helpers Internos ──────────────────────────────────────────
  String _col(String texto, int largura, {bool dir = false}) {
    if (texto.length > largura) texto = texto.substring(0, largura);
    return dir ? texto.padLeft(largura) : texto.padRight(largura);
  }

  String _moeda(dynamic valor) => '${(valor as num).toStringAsFixed(2)} Kz';
}

// ══════════════════════════════════════════════════════════════════
// ESC/POS BUILDER
// ══════════════════════════════════════════════════════════════════
enum EscAlign { esquerda, centro, direita }

class EscPosBuilder {
  final int largura;
  final List<int> _bytes = [];

  EscPosBuilder({required this.largura});

  int get colunas => largura == 58 ? 32 : 48;
  List<int> get bytes => List.unmodifiable(_bytes);

  void inicializar()          => _add([0x1B, 0x40]);
  void novaLinha()            => _add([0x0A]);
  void cortar()               => _add([0x1D, 0x56, 0x41, 0x10]);
  void negrito(bool on)       => _add([0x1B, 0x45, on ? 0x01 : 0x00]);
  void tamanhoGrande(bool on) => _add([0x1D, 0x21, on ? 0x11 : 0x00]);

  void alinhar(EscAlign a) => _add([0x1B, 0x61, switch (a) {
    EscAlign.esquerda => 0x00,
    EscAlign.centro   => 0x01,
    EscAlign.direita  => 0x02,
  }]);

  void separador({String char = '='}) => texto(char * colunas);

  /// Método base de injeção de texto com normalização completa de caracteres
  void texto(String s) {
    // Resolve o travessão longo (—) e variações typográficas
    String n = s.replaceAll(RegExp(r'[\u2014\u2013\u2012\u2015]'), '-');
    
    // Normaliza acentuações para o padrão aceito pelo latin1 (ISO-8859-1)
    n = n
      .replaceAll(RegExp(r'[áàãâä]'), 'a').replaceAll(RegExp(r'[ÁÀÃÂÄ]'), 'A')
      .replaceAll(RegExp(r'[éèêë]'), 'e').replaceAll(RegExp(r'[ÉÈÊË]'), 'E')
      .replaceAll(RegExp(r'[íìîï]'), 'i').replaceAll(RegExp(r'[ÍÌÎÏ]'), 'I')
      .replaceAll(RegExp(r'[óòôõö]'), 'o').replaceAll(RegExp(r'[ÓÒÔÕÖ]'), 'O')
      .replaceAll(RegExp(r'[úùûü]'), 'u').replaceAll(RegExp(r'[ÚÙÛÜ]'), 'U')
      .replaceAll('ç', 'c').replaceAll('Ç', 'C')
      .replaceAll('ñ', 'n').replaceAll('Ñ', 'N');

    _bytes.addAll(latin1.encode(n));
  }

  /// Imprime texto centrado quebrando em múltiplas linhas se necessário
  /// Adicionado [colunasCustom] para recalcular limites quando fontes especiais/grandes são usadas
  void textoCentrado(String s, {int? colunasCustom}) {
    final cols = colunasCustom ?? colunas;
    
    // Insere espaços manuais à esquerda para simular alinhamento central perfeitamente distribuído
    String centralizarLinha(String texto, int larguraMax) {
      if (texto.length >= larguraMax) return texto;
      final espacosEsquerda = (larguraMax - texto.length) ~/ 2;
      return ' ' * espacosEsquerda + texto;
    }

    if (s.length <= cols) {
      texto(centralizarLinha(s, cols));
    } else {
      final palavras = s.split(' ');
      var linha = '';
      for (final p in palavras) {
        if ((linha + (linha.isEmpty ? '' : ' ') + p).length <= cols) {
          linha += (linha.isEmpty ? '' : ' ') + p;
        } else {
          if (linha.isNotEmpty) { 
            texto(centralizarLinha(linha, cols)); 
            novaLinha(); 
          }
          linha = p;
        }
      }
      if (linha.isNotEmpty) {
        texto(centralizarLinha(linha, cols));
      }
    }
  }

  /// Ativa o tamanho grande exclusivamente durante a escrita deste bloco,
  /// prevenindo contaminação de buffers e forçando a quebra de linha inteligente.
  void textoCentradoGrande(String s) {
    _add([0x1D, 0x21, 0x11]); // Ativa tamanho duplo padrão ESC/POS de forma limpa
    
    // Uma vez que o tamanho da fonte duplica, o espaço útil de colunas cai para metade.
    final colunasGrandes = colunas ~/ 2; 
    
    textoCentrado(s, colunasCustom: colunasGrandes);
    
    _add([0x1D, 0x21, 0x00]); // Desativa imediatamente
  }

  void _add(List<int> cmd) => _bytes.addAll(cmd);
}