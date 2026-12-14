import 'dart:io';
import 'package:flutter/foundation.dart';

/// Configurações para TCP keep-alive e otimizações de socket
class SocketConfig {
  /// Tempo limite para conexão
  static const Duration connectionTimeout = Duration(seconds: 30);

  // Números das opções no Linux/Android (mesmo kernel).
  static const int _soKeepAlive = 9;
  static const int _tcpKeepIdle = 4;
  static const int _tcpKeepIntvl = 5;
  static const int _tcpKeepCnt = 6;
  static const int _tcpKeepAliveMacOS = 0x10;

  /// Primeira sonda após 5 min sem tráfego.
  static const int keepAliveIdleSeconds = 300;

  /// Intervalo entre sondas.
  static const int keepAliveIntervalSeconds = 60;

  /// Sondas sem resposta antes de considerar a conexão morta.
  static const int keepAliveProbes = 3;

  /// Opções de keep-alive para o sistema [os] (valor de
  /// `Platform.operatingSystem`). Separado de [enableKeepAlive] para poder ser
  /// testado sem aparelho.
  ///
  /// O Android usa as opções do Linux: `Platform.isLinux` é falso no Android,
  /// e por isso o keep-alive nunca era ativado no coletor (issue #2).
  static List<RawSocketOption> keepAliveOptions(String os) {
    switch (os) {
      case 'android':
      case 'linux':
      case 'windows':
        return [
          RawSocketOption.fromInt(RawSocketOption.levelSocket, _soKeepAlive, 1),
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            _tcpKeepIdle,
            keepAliveIdleSeconds,
          ),
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            _tcpKeepIntvl,
            keepAliveIntervalSeconds,
          ),
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            _tcpKeepCnt,
            keepAliveProbes,
          ),
        ];
      case 'macos':
        return [
          RawSocketOption.fromInt(RawSocketOption.levelSocket, _soKeepAlive, 1),
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            _tcpKeepAliveMacOS,
            keepAliveIdleSeconds,
          ),
        ];
      default:
        return const [];
    }
  }

  /// Desliga o algoritmo de Nagle e ativa o TCP keep-alive no [socket].
  /// Uma opção que falhar é registrada no log e não impede as demais nem a
  /// conexão.
  static void enableKeepAlive(Socket socket) {
    try {
      socket.setOption(SocketOption.tcpNoDelay, true);
    } catch (e) {
      debugPrint('Warning: Could not set tcpNoDelay: $e');
    }

    for (final option in keepAliveOptions(Platform.operatingSystem)) {
      try {
        socket.setRawOption(option);
      } catch (e) {
        debugPrint(
          'Keep-alive: falha na opção ${option.level}/${option.option}: $e',
        );
      }
    }
  }

  /// Configurações básicas de socket para melhor estabilidade
  static void configureBasicSocketOptions(Socket socket) {
    try {
      // Enable TCP keep-alive
      enableKeepAlive(socket);

      // Set socket buffer sizes (optional optimization)
      socket.setRawOption(
        RawSocketOption.fromInt(
          RawSocketOption.levelSocket,
          7, // SO_SNDBUF
          65536, // 64KB send buffer
        ),
      );

      socket.setRawOption(
        RawSocketOption.fromInt(
          RawSocketOption.levelSocket,
          8, // SO_RCVBUF
          65536, // 64KB receive buffer
        ),
      );
    } catch (e) {
      debugPrint('Socket configuration failed: $e');
    }
  }
}
