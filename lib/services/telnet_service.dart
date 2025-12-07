import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/telnet_connection.dart';
import 'socket_config.dart';

class TelnetService {
  Socket? _socket;
  bool _isConnected = false;
  StreamSubscription? _socketSubscription;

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

      debugPrint('🔗 Conectando a ${connection.host}:${connection.port}...');

      _socket = await Socket.connect(
        connection.host,
        connection.port,
      ).timeout(const Duration(seconds: 10));

      if (_socket == null) {
        throw Exception('Socket é nulo após conexão');
      }

      debugPrint('✅ Socket conectado');

      // Configure socket with TCP keep-alive and optimizations
      SocketConfig.configureBasicSocketOptions(_socket!);

      _isConnected = true;
      debugPrint('✅ Configuração TCP completa');

      // Send username if provided
      if (connection.username != null && connection.username!.isNotEmpty) {
        debugPrint('📤 Enviando username: ${connection.username}');
        _socket!.write('${connection.username}\r\n');
      }

      // Send password if provided
      if (connection.password != null && connection.password!.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 500));
        debugPrint('📤 Enviando password');
        _socket!.write('${connection.password}\r\n');
      }

      debugPrint('✅ Credenciais enviadas - conexão estabelecida');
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
      throw Exception('Tempo limite de conexão excedido (30s) - Host indisponível?');
    } catch (e) {
      debugPrint('🔴 General connection error: $e');
      _isConnected = false;
      _socket = null;
      throw Exception('Falha na conexão Telnet: $e');
    }
  }

  Stream<String> get outputStream {
    if (_socket == null) {
      debugPrint('🔴 Socket é nulo ao obter outputStream');
      return const Stream.empty();
    }
    
    // Transformar bytes em strings e tratar erros
    return _socket!.map((data) {
      try {
        return utf8.decode(data);
      } catch (e) {
        debugPrint('⚠️ Erro ao decodificar dados: $e');
        return '';
      }
    }).handleError((error) {
      debugPrint('🔴 Erro no stream de output: $error');
      _isConnected = false;
    });
  }

  void write(String data) {
    if (_socket == null) {
      debugPrint('🔴 Socket é nulo - não é possível enviar: "$data"');
      _isConnected = false;
      throw Exception('Socket não conectado');
    }
    
    if (!_isConnected) {
      debugPrint('🔴 Conexão encerrada - não é possível enviar: "$data"');
      throw Exception('Conexão Telnet encerrada');
    }

    try {
      _socket!.write(data);
      debugPrint('✅ Dados enviados: "${data.replaceAll('\r\n', '\\r\\n')}"');
    } catch (e) {
      debugPrint('🔴 Erro ao enviar dados: $e');
      _isConnected = false;
      throw Exception('Erro ao enviar dados: $e');
    }
  }

  Future<void> disconnect() async {
    try {
      debugPrint('🔌 Desconectando...');
      await _socketSubscription?.cancel();
      await _socket?.close();
      debugPrint('✅ Desconectado');
    } catch (e) {
      debugPrint('⚠️ Erro ao desconectar: $e');
    } finally {
      _socket = null;
      _isConnected = false;
    }
  }
}
