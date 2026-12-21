import 'package:connectacd/services/traffic_trace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('envio não revela o que foi digitado', () {
    expect(TrafficTrace.describeSent('senha123\r\n'), '•••••••• <CR><LF>'.replaceAll(' ', ''));
  });

  test('guarda só os últimos eventos e conta bytes', () {
    final t = TrafficTrace(maxEvents: 3);
    for (var i = 0; i < 5; i++) {
      t.rx([1, 2, 3], 'tela $i');
    }
    t.tx([13], kind: '<CR>');
    final s = t.snapshot();
    expect((s['eventos'] as List).length, 3);
    expect(s['bytes_rx'], 15);
    expect(s['bytes_tx'], 1);
    expect(s['ultimo_rx_ha_s'], 0);
  });

  test('trecho recebido é limpo e truncado', () {
    final t = TrafficTrace();
    t.rx(List.filled(5, 65), '\x1B[2J\x1B[H${'x' * 100}');
    final e = (t.snapshot()['eventos'] as List).single as String;
    expect(e.contains('\x1B'), isFalse);
    expect(e.length < 80, isTrue);
  });
}
