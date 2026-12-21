/// Rastro curto do tráfego Telnet para diagnosticar quedas.
///
/// Guarda os últimos eventos de recebimento (rx) e envio (tx) com a hora
/// relativa ao início da conexão. O que o operador digita NUNCA é gravado:
/// no envio só entram o tamanho e as teclas de controle (Enter, Esc, setas);
/// letras e números viram `•`. No recebimento entra um trecho curto do texto
/// da tela (o mascaramento do log ainda é aplicado depois).
class TrafficTrace {
  TrafficTrace({this.maxEvents = 20, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _start = (clock ?? DateTime.now)();

  static const int maxSnippet = 40;

  final int maxEvents;
  final DateTime Function() _clock;
  final DateTime _start;
  final List<String> _events = [];

  int bytesRx = 0;
  int bytesTx = 0;
  int packetsRx = 0;
  int packetsTx = 0;
  DateTime? lastRx;
  DateTime? lastTx;

  void rx(List<int> data, [String? text]) {
    bytesRx += data.length;
    packetsRx++;
    lastRx = _clock();
    final snippet = _clean(text ?? '');
    _add('rx ${data.length}B${snippet.isEmpty ? '' : ' "$snippet"'}');
  }

  void tx(List<int> data, {String kind = ''}) {
    bytesTx += data.length;
    packetsTx++;
    lastTx = _clock();
    _add('tx ${data.length}B${kind.isEmpty ? '' : ' $kind'}');
  }

  /// Descreve o que foi enviado sem revelar o conteúdo digitado.
  static String describeSent(String data) {
    final b = StringBuffer();
    for (final u in data.runes) {
      if (u == 13) {
        b.write('<CR>');
      } else if (u == 10) {
        b.write('<LF>');
      } else if (u == 27) {
        b.write('<ESC>');
      } else if (u == 9) {
        b.write('<TAB>');
      } else if (u == 8 || u == 127) {
        b.write('<BS>');
      } else if (u < 32) {
        b.write('<0x${u.toRadixString(16)}>');
      } else {
        b.write('•');
      }
    }
    final s = b.toString();
    return s.length > 30 ? '${s.substring(0, 30)}…' : s;
  }

  void _add(String text) {
    final t = _clock().difference(_start).inMilliseconds / 1000;
    _events.add('+${t.toStringAsFixed(1)}s $text');
    if (_events.length > maxEvents) _events.removeAt(0);
  }

  /// Trecho curto e limpo do texto recebido (para o log de diagnóstico).
  static String describeReceived(String text) => _clean(text);

  static String _clean(String text) {
    final s = text
        .replaceAll(RegExp(r'\x1B\[[0-9;?]*[A-Za-z]'), '')
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]+'), ' ')
        .trim();
    return s.length > maxSnippet ? '${s.substring(0, maxSnippet)}…' : s;
  }

  /// Contexto para o log de queda.
  Map<String, dynamic> snapshot() {
    final now = _clock();
    int? ago(DateTime? t) => t == null ? null : now.difference(t).inSeconds;
    return {
      'conectado_ha_s': now.difference(_start).inSeconds,
      'ultimo_rx_ha_s': ago(lastRx),
      'ultimo_tx_ha_s': ago(lastTx),
      'bytes_rx': bytesRx,
      'bytes_tx': bytesTx,
      'pacotes_rx': packetsRx,
      'pacotes_tx': packetsTx,
      'eventos': List<String>.of(_events),
    };
  }
}
