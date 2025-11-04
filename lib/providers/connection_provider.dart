import 'package:flutter/foundation.dart';
import '../models/telnet_connection.dart';
import '../services/database_service.dart';

class ConnectionProvider with ChangeNotifier {
  final DatabaseService _databaseService = DatabaseService();
  List<TelnetConnection> _connections = [];
  bool _isLoading = false;

  List<TelnetConnection> get connections => _connections;
  bool get isLoading => _isLoading;

  Future<void> loadConnections() async {
    _isLoading = true;
    notifyListeners();

    try {
      _connections = await _databaseService.getConnections();
      debugPrint('✅ Successfully loaded ${_connections.length} connections');
    } catch (e) {
      debugPrint('🔴 Error loading connections: $e');
      // Manter lista vazia se houver erro
      _connections = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addConnection(TelnetConnection connection) async {
    try {
      debugPrint(
        'Adding connection: ${connection.name}, host: ${connection.host}, username: ${connection.username}',
      );
      await _databaseService.insertConnection(connection);
      await loadConnections();
      debugPrint('✅ Connection added successfully');
    } catch (e) {
      debugPrint('🔴 Error adding connection: $e');
      debugPrint('Connection data: ${connection.toJson()}');
      rethrow;
    }
  }

  Future<void> updateConnection(TelnetConnection connection) async {
    try {
      await _databaseService.updateConnection(connection);
      await loadConnections();
      debugPrint('✅ Connection updated successfully');
    } catch (e) {
      debugPrint('🔴 Error updating connection: $e');
      rethrow;
    }
  }

  Future<void> deleteConnection(String id) async {
    try {
      await _databaseService.deleteConnection(id);
      await loadConnections();
      debugPrint('✅ Connection deleted successfully');
    } catch (e) {
      debugPrint('🔴 Error deleting connection: $e');
      rethrow;
    }
  }

  Future<void> updateLastConnected(String id) async {
    try {
      await _databaseService.updateLastConnected(id);
      await loadConnections();
    } catch (e) {
      debugPrint('🔴 Error updating last connected: $e');
      // Não re-lança porque este erro não é crítico
    }
  }
}
