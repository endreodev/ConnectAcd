import 'dart:convert';

import 'package:connectacd/services/log_queue.dart';
import 'package:connectacd/services/log_uploader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _creds = LogCredentials(apiKey: 'K', code: 'C-1', deviceUid: 'uid-1');

void main() {
  late LogQueue queue;
  late DateTime now;
  var revalidations = 0;
  LogCredentials? creds;

  LogUploader uploader(MockClient client) => LogUploader(
    queue: queue,
    credentials: () async => creds,
    revalidateLicense: () async => revalidations++,
    appVersion: '1.0.0',
    client: client,
    clock: () => now,
  );

  void fill(int n, {LogLevel level = LogLevel.info}) {
    for (var i = 0; i < n; i++) {
      queue.add(LogEntry(level: level, tag: 't', message: 'm$i'));
    }
  }

  http.Response json(int code, Map<String, dynamic> body, {Map<String, String>? h}) =>
      http.Response(jsonEncode(body), code,
          headers: {'content-type': 'application/json', ...?h});

  setUp(() {
    queue = LogQueue(MemoryLogStore());
    now = DateTime(2026, 12, 21, 9);
    revalidations = 0;
    creds = _creds;
  });

  test('200 remove da fila os itens enviados e manda o contrato certo', () async {
    fill(3);
    late Map<String, dynamic> sent;
    final up = uploader(MockClient((req) async {
      sent = jsonDecode(req.body);
      return json(200, {'ok': true, 'accepted': 3, 'duplicates': 0, 'rejected': 0});
    }));
    await up.flush();
    expect(queue.isEmpty, isTrue);
    expect(sent['api_key'], 'K');
    expect(sent['code'], 'C-1');
    expect(sent['device_uid'], 'uid-1');
    expect(sent['app_version'], '1.0.0');
    expect((sent['logs'] as List).length, 3);
  });

  test('lote nunca passa de 100 itens: 250 itens vão em 3 envios', () async {
    fill(250);
    final tamanhos = <int>[];
    final up = uploader(MockClient((req) async {
      tamanhos.add((jsonDecode(req.body)['logs'] as List).length);
      return json(200, {'ok': true});
    }));
    await up.flush();
    expect(tamanhos, [100, 100, 50]);
    expect(queue.isEmpty, isTrue);
  });

  test('lote nunca passa de 512 KB', () {
    final big = LogQueue(MemoryLogStore(), maxItems: 500);
    for (var i = 0; i < 100; i++) {
      big.add(LogEntry(
        level: LogLevel.info,
        tag: 't',
        message: 'x' * 4000,
        context: {'texto': 'y' * 7000},
      ));
    }
    final up = LogUploader(
      queue: big,
      credentials: () async => _creds,
      revalidateLicense: () async {},
      appVersion: '1',
    );
    final batch = up.buildBatch(_creds);
    final body = jsonEncode({
      'api_key': 'K', 'code': 'C-1', 'device_uid': 'uid-1', 'app_version': '1',
      'logs': batch.map((e) => e.toApi()).toList(),
    });
    expect(batch.length, lessThan(100));
    expect(batch, isNotEmpty);
    expect(utf8.encode(body).length, lessThanOrEqualTo(LogUploader.maxBodyBytes));
  });

  test('429 respeita retry_after e não tenta antes', () async {
    fill(2);
    var chamadas = 0;
    final up = uploader(MockClient((req) async {
      chamadas++;
      return json(429, {'ok': false, 'status': 'rate_limited', 'retry_after': 120});
    }));
    await up.flush();
    expect(chamadas, 1);
    expect(queue.length, 2);
    expect(up.nextAttemptAt, now.add(const Duration(seconds: 120)));

    now = now.add(const Duration(seconds: 60));
    await up.flush();
    expect(chamadas, 1, reason: 'ainda dentro da espera');

    now = now.add(const Duration(seconds: 61));
    await up.flush();
    expect(chamadas, 2);
  });

  test('429 usa o cabeçalho Retry-After se o corpo não trouxer', () async {
    fill(1);
    final up = uploader(MockClient((req) async =>
        json(429, {'ok': false}, h: {'retry-after': '45'})));
    await up.flush();
    expect(up.nextAttemptAt, now.add(const Duration(seconds: 45)));
  });

  test('413 divide o lote pela metade e reenvia', () async {
    fill(8);
    final tamanhos = <int>[];
    final up = uploader(MockClient((req) async {
      final n = (jsonDecode(req.body)['logs'] as List).length;
      tamanhos.add(n);
      return n > 2 ? json(413, {'ok': false}) : json(200, {'ok': true});
    }));
    await up.flush();
    expect(tamanhos.first, 8);
    expect(tamanhos, containsAllInOrder([8, 4, 2]));
    expect(queue.isEmpty, isTrue);
  });

  test('erro de rede mantém a fila e usa backoff 30s, 60s, 120s', () async {
    fill(2);
    final up = uploader(MockClient((req) async => throw http.ClientException('sem rede')));
    await up.flush();
    expect(queue.length, 2);
    expect(up.nextAttemptAt, now.add(const Duration(seconds: 30)));

    now = now.add(const Duration(seconds: 31));
    await up.flush();
    expect(up.nextAttemptAt, now.add(const Duration(seconds: 60)));

    now = now.add(const Duration(seconds: 61));
    await up.flush();
    expect(up.nextAttemptAt, now.add(const Duration(seconds: 120)));
  });

  test('backoff para em 15 minutos', () async {
    fill(1);
    final up = uploader(MockClient((req) async => json(503, {'ok': false})));
    for (var i = 0; i < 12; i++) {
      await up.flush();
      now = up.nextAttemptAt!.add(const Duration(seconds: 1));
    }
    expect(up.nextAttemptAt!.difference(now).inSeconds, lessThanOrEqualTo(900));
    expect(queue.length, 1);
  });

  test('não envia sem licença validada (sem credenciais)', () async {
    fill(2);
    creds = null;
    var chamadas = 0;
    final up = uploader(MockClient((req) async { chamadas++; return json(200, {'ok': true}); }));
    await up.flush();
    expect(chamadas, 0);
    expect(queue.length, 2);
  });

  test('blocked limpa a fila e para até a licença liberar', () async {
    fill(3);
    var chamadas = 0;
    final up = uploader(MockClient((req) async {
      chamadas++;
      return json(403, {'ok': false, 'status': 'blocked'});
    }));
    await up.flush();
    expect(queue.isEmpty, isTrue);
    expect(up.isAwaitingValidation, isTrue);

    fill(1);
    await up.flush();
    expect(chamadas, 1, reason: 'parado até nova validação');

    up.onLicenseValidated(licensed: true);
    await up.flush();
    expect(chamadas, 2);
  });

  test('invalid_key e app_inactive param nesta sessão', () async {
    for (final status in ['invalid_key', 'app_inactive']) {
      queue = LogQueue(MemoryLogStore());
      fill(1);
      var chamadas = 0;
      final up = uploader(MockClient((req) async {
        chamadas++;
        return json(status == 'invalid_key' ? 401 : 403, {'ok': false, 'status': status});
      }));
      await up.flush();
      await up.flush();
      expect(up.isSessionStopped, isTrue, reason: status);
      expect(chamadas, 1, reason: status);
    }
  });

  test('device_not_found revalida a licença e mantém a fila', () async {
    fill(2);
    final up = uploader(MockClient((req) async =>
        json(404, {'ok': false, 'status': 'device_not_found'})));
    await up.flush();
    expect(revalidations, 1);
    expect(queue.length, 2);
  });

  test('invalid_code/code_mismatch esperam nova validação da licença', () async {
    fill(1);
    var chamadas = 0;
    final up = uploader(MockClient((req) async {
      chamadas++;
      return json(403, {'ok': false, 'status': 'code_mismatch'});
    }));
    await up.flush();
    await up.flush();
    expect(chamadas, 1);
    expect(queue.length, 1);
  });

  test('só um envio por vez', () async {
    fill(2);
    var chamadas = 0;
    final up = uploader(MockClient((req) async {
      chamadas++;
      await Future.delayed(const Duration(milliseconds: 50));
      return json(200, {'ok': true});
    }));
    await Future.wait([up.flush(), up.flush(), up.flush()]);
    expect(chamadas, 1);
  });

  test('resposta 200 com diagnostic é repassada ao app', () async {
    fill(1);
    Map<String, dynamic>? recebido;
    final up = uploader(MockClient((req) async => json(200, {"ok": true, "diagnostic": true})));
    up.onResponse = (d) => recebido = d;
    await up.flush();
    expect(recebido?['diagnostic'], true);
  });

  test('heartbeat manda logs vazio e lê o comando sem mexer na fila', () async {
    fill(2);
    late Map<String, dynamic> sent;
    Map<String, dynamic>? recebido;
    final up = uploader(MockClient((req) async {
      sent = jsonDecode(req.body);
      return json(200, {'ok': true, 'diagnostic': {'enabled': true, 'minutes': 5}});
    }));
    up.onResponse = (d) => recebido = d;
    await up.heartbeat();
    expect(sent['heartbeat'], true);
    expect(sent['logs'], isEmpty);
    expect(queue.length, 2);
    expect(recebido?['diagnostic']['minutes'], 5);
  });

  test('heartbeat com erro não aciona espera nem para o envio normal', () async {
    fill(1);
    var chamadas = 0;
    final up = uploader(MockClient((req) async {
      chamadas++;
      final b = jsonDecode(req.body) as Map<String, dynamic>;
      if (b['heartbeat'] == true) return json(400, {'ok': false, 'status': 'empty_logs'});
      return json(200, {'ok': true});
    }));
    await up.heartbeat();
    await up.flush();
    expect(chamadas, 2);
    expect(queue.isEmpty, isTrue);
  });
}
