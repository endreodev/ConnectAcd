import 'dart:io';
import 'package:flutter/foundation.dart';

/// Configurações para TCP keep-alive e otimizações de socket
class SocketConfig {
  /// Tempo limite para conexão
  static const Duration connectionTimeout = Duration(seconds: 30);

  /// Habilita TCP keep-alive em um socket Dart padrão
  static void enableKeepAlive(Socket socket) {
    try {
      // Disable Nagle's algorithm for better responsiveness
      socket.setOption(SocketOption.tcpNoDelay, true);

      // Enable keep-alive based on platform
      if (Platform.isWindows) {
        _enableWindowsKeepAlive(socket);
      } else if (Platform.isLinux || Platform.isMacOS) {
        _enableUnixKeepAlive(socket);
      }
    } catch (e) {
      debugPrint('Warning: Could not configure socket options: $e');
    }
  }

  /// Configurações específicas para Windows
  static void _enableWindowsKeepAlive(Socket socket) {
    try {
      // SO_KEEPALIVE = 9
      socket.setRawOption(
        RawSocketOption.fromInt(
          RawSocketOption.levelSocket,
          9, // SO_KEEPALIVE
          1,
        ),
      );

      // TCP_KEEPIDLE (time before sending keep-alive probes)
      socket.setRawOption(
        RawSocketOption.fromInt(
          RawSocketOption.levelTcp,
          4, // TCP_KEEPIDLE
          300, // 5 minutes
        ),
      );

      // TCP_KEEPINTVL (interval between keep-alive probes)
      socket.setRawOption(
        RawSocketOption.fromInt(
          RawSocketOption.levelTcp,
          5, // TCP_KEEPINTVL
          60, // 1 minute
        ),
      );

      // TCP_KEEPCNT (number of keep-alive probes before declaring dead)
      socket.setRawOption(
        RawSocketOption.fromInt(
          RawSocketOption.levelTcp,
          6, // TCP_KEEPCNT
          3, // 3 probes
        ),
      );
    } catch (e) {
      debugPrint('Windows keep-alive configuration failed: $e');
    }
  }

  /// Configurações específicas para Unix/Linux/MacOS
  static void _enableUnixKeepAlive(Socket socket) {
    try {
      // SO_KEEPALIVE = 9
      socket.setRawOption(
        RawSocketOption.fromInt(
          RawSocketOption.levelSocket,
          9, // SO_KEEPALIVE
          1,
        ),
      );

      if (Platform.isLinux) {
        // Linux-specific TCP keep-alive settings
        // TCP_KEEPIDLE
        socket.setRawOption(
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            4, // TCP_KEEPIDLE
            300, // 5 minutes
          ),
        );

        // TCP_KEEPINTVL
        socket.setRawOption(
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            5, // TCP_KEEPINTVL
            60, // 1 minute
          ),
        );

        // TCP_KEEPCNT
        socket.setRawOption(
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            6, // TCP_KEEPCNT
            3, // 3 probes
          ),
        );
      } else if (Platform.isMacOS) {
        // macOS-specific TCP keep-alive settings
        // TCP_KEEPALIVE (same as TCP_KEEPIDLE on macOS)
        socket.setRawOption(
          RawSocketOption.fromInt(
            RawSocketOption.levelTcp,
            0x10, // TCP_KEEPALIVE on macOS
            300, // 5 minutes
          ),
        );
      }
    } catch (e) {
      debugPrint('Unix keep-alive configuration failed: $e');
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
