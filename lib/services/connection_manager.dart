import 'package:flutter/foundation.dart';
import 'keep_alive_service.dart';
import 'telnet_service.dart';
import '../models/telnet_connection.dart';

class ConnectionManager with ChangeNotifier {
  static final ConnectionManager _instance = ConnectionManager._internal();
  factory ConnectionManager() => _instance;
  ConnectionManager._internal();

  final Map<String, TelnetService> _activeConnections = {};
  final Map<String, TelnetConnection> _connectionConfigs = {};

  Map<String, TelnetService> get activeConnections =>
      Map.unmodifiable(_activeConnections);
  bool get hasActiveConnections => _activeConnections.isNotEmpty;

  /// Adiciona uma conexão ativa
  void addActiveConnection(
    String connectionId,
    TelnetService service,
    TelnetConnection config,
  ) {
    _activeConnections[connectionId] = service;
    _connectionConfigs[connectionId] = config;
    debugPrint('Telnet connection added: $connectionId');
    KeepAliveService.start();
    notifyListeners();
  }

  /// Remove uma conexão ativa
  void removeActiveConnection(String connectionId) {
    _activeConnections.remove(connectionId);
    _connectionConfigs.remove(connectionId);
    debugPrint('Telnet connection removed: $connectionId');
    if (_activeConnections.isEmpty) KeepAliveService.stop();
    notifyListeners();
  }

  /// Desconecta uma conexão específica
  Future<void> disconnectConnection(String connectionId) async {
    final service = _activeConnections[connectionId];
    final config = _connectionConfigs[connectionId];

    if (service != null && config != null) {
      try {
        debugPrint('Disconnecting Telnet: $connectionId');
        await service.disconnect();
      } catch (e) {
        debugPrint('Error disconnecting $connectionId: $e');
      } finally {
        removeActiveConnection(connectionId);
      }
    }
  }

  /// Desconecta todas as conexões ativas
  Future<void> disconnectAllConnections() async {
    debugPrint(
      'Disconnecting all active connections (${_activeConnections.length})',
    );

    final connectionIds = List<String>.from(_activeConnections.keys);

    for (final connectionId in connectionIds) {
      await disconnectConnection(connectionId);
    }

    debugPrint('All connections disconnected');
  }

  /// Verifica se uma conexão está ativa
  bool isConnectionActive(String connectionId) {
    return _activeConnections.containsKey(connectionId);
  }

  /// Obtém o serviço de uma conexão ativa
  TelnetService? getConnectionService(String connectionId) {
    return _activeConnections[connectionId];
  }

  /// Obtém a configuração de uma conexão ativa
  TelnetConnection? getConnectionConfig(String connectionId) {
    return _connectionConfigs[connectionId];
  }

  /// Lista todas as conexões ativas com suas informações
  List<Map<String, dynamic>> getActiveConnectionsInfo() {
    return _connectionConfigs.entries.map((entry) {
      final config = entry.value;
      return {
        'id': entry.key,
        'name': config.name,
        'host': config.host,
        'port': config.port,
        'type': 'telnet',
        'isActive': _activeConnections.containsKey(entry.key),
      };
    }).toList();
  }
}
