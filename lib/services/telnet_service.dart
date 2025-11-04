import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/telnet_connection.dart';
import 'socket_config.dart';

class TelnetService {
  Socket? _socket;
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  Future<bool> connect(TelnetConnection connection) async {
    try {
      // Validar parâmetros de entrada
      if (connection.host.isEmpty) {
        throw Exception('Host não pode estar vazio');
      }
      if (connection.port <= 0 || connection.port > 65535) {
        throw Exception('Porta deve estar entre 1 e 65535');
      }

      _socket = await Socket.connect(
        connection.host,
        connection.port,
      ).timeout(const Duration(seconds: 10));

      // Configure socket with TCP keep-alive and optimizations
      SocketConfig.configureBasicSocketOptions(_socket!);

      _isConnected = true;

      // Send username if provided
      if (connection.username != null && connection.username!.isNotEmpty) {
        _socket!.write('${connection.username}\r\n');
      }

      // Send password if provided
      if (connection.password != null && connection.password!.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 500));
        _socket!.write('${connection.password}\r\n');
      }

      return true;
    } on SocketException catch (e) {
      debugPrint('🔴 Socket error: $e');
      _isConnected = false;
      _socket = null;
      throw Exception('Erro de conexão de rede: ${e.message}');
    } on TimeoutException catch (e) {
      debugPrint('🔴 Connection timeout: $e');
      _isConnected = false;
      _socket = null;
      throw Exception('Tempo limite de conexão excedido');
    } catch (e) {
      debugPrint('🔴 General connection error: $e');
      _isConnected = false;
      _socket = null;
      throw Exception('Falha na conexão Telnet: $e');
    }
  }

  Stream<String> get outputStream {
    if (_socket != null) {
      return _socket!.map((data) => utf8.decode(data));
    }
    return const Stream.empty();
  }

  void write(String data) {
    if (_socket != null && _isConnected) {
      _socket!.write(data);
    }
  }

  Future<void> disconnect() async {
    try {
      await _socket?.close();
    } catch (e) {
      // Ignore disconnect errors
    } finally {
      _socket = null;
      _isConnected = false;
    }
  }
}
