import 'dart:async';
import 'dart:io';

import 'package:connectacd/models/telnet_connection.dart';
import 'package:connectacd/services/telnet_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Servidor Telnet falso em loopback para testar queda de conexão.
void main() {
  late ServerSocket server;
  final clients = <Socket>[];
  late TelnetService service;

  TelnetConnection conexao() =>
      TelnetConnection(name: 'teste', host: '127.0.0.1', port: server.port);

  /// Aguarda o cliente aceito pelo servidor.
  Future<Socket> aceitar() async {
    while (clients.isEmpty) {
      await Future.delayed(const Duration(milliseconds: 10));
    }
    return clients.last;
  }

  setUp(() async {
    clients.clear();
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(clients.add);
    service = TelnetService(
      inactivityTimeout: const Duration(milliseconds: 400),
    );
  });

  tearDown(() async {
    await service.disconnect();
    for (final c in clients) {
      c.destroy();
    }
    await server.close();
  });

  test('servidor que silencia dispara a queda após o limite de inatividade',
      () async {
    var quedas = 0;
    service.onConnectionLost.listen((_) => quedas++);

    await service.connect(conexao());
    final cliente = await aceitar();
    cliente.add([72, 105]); // "Hi" e depois silêncio

    await Future.delayed(const Duration(milliseconds: 1000));

    expect(quedas, 1);
    expect(service.isConnected, isFalse);
  });

  test('servidor que fecha a conexão notifica uma única vez', () async {
    var quedas = 0;
    service.onConnectionLost.listen((_) => quedas++);

    await service.connect(conexao());
    final cliente = await aceitar();
    await cliente.close();
    cliente.destroy();

    await Future.delayed(const Duration(milliseconds: 1200));

    expect(quedas, 1);
    expect(service.isConnected, isFalse);
  });

  test('dados contínuos só de IAC AYT mantêm a conexão viva', () async {
    var quedas = 0;
    service.onConnectionLost.listen((_) => quedas++);

    await service.connect(conexao());
    final cliente = await aceitar();

    final timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      cliente.add([255, 246]); // IAC AYT: não gera texto
    });
    await Future.delayed(const Duration(milliseconds: 1200));
    timer.cancel();

    expect(quedas, 0);
    expect(service.isConnected, isTrue);
  });

  test('o texto recebido chega no outputStream', () async {
    final recebido = <String>[];
    await service.connect(conexao());
    service.outputStream.listen(recebido.add);
    final cliente = await aceitar();
    cliente.add([72, 105]);

    await Future.delayed(const Duration(milliseconds: 200));

    expect(recebido.join(), 'Hi');
  });

  test('disconnect manual não notifica queda', () async {
    var quedas = 0;
    service.onConnectionLost.listen((_) => quedas++);

    await service.connect(conexao());
    await aceitar();
    await service.disconnect();

    await Future.delayed(const Duration(milliseconds: 800));

    expect(quedas, 0);
  });

  group('sinal de vida (IAC NOP)', () {
    late TelnetService vivo;

    setUp(() {
      vivo = TelnetService(
        inactivityTimeout: const Duration(seconds: 5),
        keepAliveInterval: const Duration(milliseconds: 200),
      );
    });

    tearDown(() async => vivo.disconnect());

    test('envia IAC NOP quando o app fica sem enviar nada', () async {
      await vivo.connect(conexao());
      final cliente = await aceitar();
      final recebido = <int>[];
      cliente.listen(recebido.addAll);

      await Future.delayed(const Duration(milliseconds: 700));

      expect(recebido.length, greaterThanOrEqualTo(4));
      for (var i = 0; i + 1 < recebido.length; i += 2) {
        expect(recebido.sublist(i, i + 2), [255, 241]);
      }
    });

    test('escrita real reinicia a contagem e não envia NOP', () async {
      await vivo.connect(conexao());
      final cliente = await aceitar();
      final recebido = <int>[];
      cliente.listen(recebido.addAll);

      final timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        vivo.write('a');
      });
      await Future.delayed(const Duration(milliseconds: 800));
      timer.cancel();

      expect(recebido.contains(255), isFalse);
      expect(recebido, isNotEmpty);
    });

    test('depois de disconnect não envia mais nada', () async {
      await vivo.connect(conexao());
      final cliente = await aceitar();
      final recebido = <int>[];
      cliente.listen(recebido.addAll);

      await vivo.disconnect();
      recebido.clear();
      await Future.delayed(const Duration(milliseconds: 600));

      expect(recebido, isEmpty);
    });
  });

  test('escrever numa conexão derrubada não gera erro não tratado', () async {
    final naoTratados = <Object>[];
    var quedas = 0;

    await runZonedGuarded(() async {
      final vivo = TelnetService(
        inactivityTimeout: const Duration(seconds: 5),
        keepAliveInterval: Duration.zero,
      );
      vivo.onConnectionLost.listen((_) => quedas++);
      await vivo.connect(conexao());
      final cliente = await aceitar();
      cliente.destroy(); // o servidor derruba a conexão

      // Escreve em cima da conexão morta, como faz o teclado.
      for (var i = 0; i < 30; i++) {
        try {
          vivo.write('a');
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 30));
      }
      await Future.delayed(const Duration(milliseconds: 300));
      await vivo.disconnect();
    }, (e, st) => naoTratados.add(e));

    expect(naoTratados, isEmpty);
    expect(quedas, 1);
  });
}
