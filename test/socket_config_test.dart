import 'dart:io';
import 'dart:typed_data';

import 'package:connectacd/services/socket_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// Issue #2: o TCP keep-alive não era ativado no Android.
void main() {
  int valor(RawSocketOption opcao) =>
      ByteData.sublistView(opcao.value).getInt32(0, Endian.host);

  /// Converte as opções em {(nível, opção): valor} para comparar fácil.
  Map<(int, int), int> mapa(List<RawSocketOption> opcoes) => {
    for (final o in opcoes) (o.level, o.option): valor(o),
  };

  final esperadoLinux = {
    (RawSocketOption.levelSocket, 9): 1, // SO_KEEPALIVE
    (RawSocketOption.levelTcp, 4): 300, // TCP_KEEPIDLE: 5 min parado
    (RawSocketOption.levelTcp, 5): 60, // TCP_KEEPINTVL: sonda a cada 1 min
    (RawSocketOption.levelTcp, 6): 3, // TCP_KEEPCNT: 3 sondas sem resposta
  };

  group('keepAliveOptions', () {
    test('android liga o keep-alive com as opções TCP do Linux', () {
      expect(mapa(SocketConfig.keepAliveOptions('android')), esperadoLinux);
    });

    test('linux mantém as mesmas opções', () {
      expect(mapa(SocketConfig.keepAliveOptions('linux')), esperadoLinux);
    });

    test('macos mantém SO_KEEPALIVE e TCP_KEEPALIVE de 5 min', () {
      expect(mapa(SocketConfig.keepAliveOptions('macos')), {
        (RawSocketOption.levelSocket, 9): 1,
        (RawSocketOption.levelTcp, 0x10): 300,
      });
    });

    test('sistema não suportado não recebe opções', () {
      expect(SocketConfig.keepAliveOptions('fuchsia'), isEmpty);
    });
  });
}
