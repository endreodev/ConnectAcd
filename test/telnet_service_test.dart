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
}
