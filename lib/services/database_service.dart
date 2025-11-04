import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart';
import '../models/telnet_connection.dart';

class DatabaseService {
  static Database? _database;
  static SharedPreferences? _prefs;
  static const String _databaseName = 'telnet_connections.db';
  static const int _databaseVersion = 3;
  static const String _prefsKey = 'telnet_connections';

  static const String _tableConnections = 'connections';

  // Detecta se está rodando na web
  bool get isWeb => kIsWeb;

  Future<void> _initSharedPreferences() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('🔴 Error initializing SharedPreferences: $e');
      // Tentar novamente após um pequeno delay
      await Future.delayed(const Duration(milliseconds: 100));
      try {
        _prefs = await SharedPreferences.getInstance();
      } catch (retryError) {
        debugPrint(
          '🔴 CRITICAL: SharedPreferences initialization failed: $retryError',
        );
        rethrow;
      }
    }
  }

  Future<Database> get database async {
    if (isWeb) {
      throw UnsupportedError(
        'SQLite not supported on web. Use SharedPreferences instead.',
      );
    }

    try {
      if (_database != null) return _database!;
      _database = await _initDatabase();
      return _database!;
    } catch (e) {
      debugPrint('🔴 CRITICAL: Database initialization failed: $e');
      // Tentar recriar o banco de dados
      try {
        final dbPath = join(await getDatabasesPath(), _databaseName);
        await deleteDatabase(dbPath);
        _database = await _initDatabase();
        return _database!;
      } catch (recreateError) {
        debugPrint('🔴 CRITICAL: Failed to recreate database: $recreateError');
        rethrow;
      }
    }
  }

  // Métodos para SharedPreferences (Web)
  Future<List<TelnetConnection>> _getConnectionsFromPrefs() async {
    await _initSharedPreferences();
    final String? connectionsJson = _prefs!.getString(_prefsKey);
    if (connectionsJson == null) return [];

    final List<dynamic> connectionsList = jsonDecode(connectionsJson);
    return connectionsList
        .map((json) => TelnetConnection.fromJson(json))
        .toList();
  }

  Future<void> _saveConnectionsToPrefs(
    List<TelnetConnection> connections,
  ) async {
    await _initSharedPreferences();
    final String connectionsJson = jsonEncode(
      connections.map((c) => c.toJson()).toList(),
    );
    await _prefs!.setString(_prefsKey, connectionsJson);
  }

  // Métodos públicos que escolhem a implementação baseada na plataforma
  Future<List<TelnetConnection>> getConnections() async {
    try {
      if (isWeb) {
        return await _getConnectionsFromPrefs();
      } else {
        return await _getConnectionsFromDatabase();
      }
    } catch (e) {
      debugPrint('🔴 Error getting connections: $e');
      // Retorna lista vazia em caso de erro para evitar crash
      return [];
    }
  }

  Future<void> insertConnection(TelnetConnection connection) async {
    try {
      if (isWeb) {
        final connections = await _getConnectionsFromPrefs();
        connections.add(connection);
        await _saveConnectionsToPrefs(connections);
      } else {
        await _insertConnectionToDatabase(connection);
      }
    } catch (e) {
      debugPrint('🔴 Error inserting connection: $e');
      rethrow; // Re-lança para que a UI possa mostrar erro
    }
  }

  Future<void> updateConnection(TelnetConnection connection) async {
    try {
      if (isWeb) {
        final connections = await _getConnectionsFromPrefs();
        final index = connections.indexWhere((c) => c.id == connection.id);
        if (index != -1) {
          connections[index] = connection;
          await _saveConnectionsToPrefs(connections);
        }
      } else {
        await _updateConnectionInDatabase(connection);
      }
    } catch (e) {
      debugPrint('🔴 Error updating connection: $e');
      rethrow; // Re-lança para que a UI possa mostrar erro
    }
  }

  Future<void> deleteConnection(String id) async {
    try {
      if (isWeb) {
        final connections = await _getConnectionsFromPrefs();
        connections.removeWhere((c) => c.id == id);
        await _saveConnectionsToPrefs(connections);
      } else {
        await _deleteConnectionFromDatabase(id);
      }
    } catch (e) {
      debugPrint('🔴 Error deleting connection: $e');
      rethrow; // Re-lança para que a UI possa mostrar erro
    }
  }

  Future<void> updateLastConnected(String id) async {
    try {
      if (isWeb) {
        final connections = await _getConnectionsFromPrefs();
        final index = connections.indexWhere((c) => c.id == id);
        if (index != -1) {
          final updatedConnection = TelnetConnection(
            id: connections[index].id,
            name: connections[index].name,
            host: connections[index].host,
            port: connections[index].port,
            username: connections[index].username,
            password: connections[index].password,
            createdAt: connections[index].createdAt,
            lastConnected: DateTime.now(),
          );
          connections[index] = updatedConnection;
          await _saveConnectionsToPrefs(connections);
        }
      } else {
        await _updateLastConnectedInDatabase(id);
      }
    } catch (e) {
      debugPrint('🔴 Error updating last connected: $e');
      // Não re-lança porque este erro não é crítico
    }
  }

  // Métodos SQLite (Mobile)
  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), _databaseName);
    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableConnections (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        host TEXT NOT NULL,
        port INTEGER NOT NULL,
        connectionType TEXT NOT NULL DEFAULT 'ssh',
        username TEXT,
        password TEXT,
        privateKey TEXT,
        usePrivateKey INTEGER NOT NULL DEFAULT 0,
        createdAt INTEGER NOT NULL,
        lastConnected INTEGER
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        ALTER TABLE $_tableConnections 
        ADD COLUMN connectionType TEXT NOT NULL DEFAULT 'ssh'
      ''');
    }

    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE ${_tableConnections}_new (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          host TEXT NOT NULL,
          port INTEGER NOT NULL,
          connectionType TEXT NOT NULL DEFAULT 'ssh',
          username TEXT,
          password TEXT,
          privateKey TEXT,
          usePrivateKey INTEGER NOT NULL DEFAULT 0,
          createdAt INTEGER NOT NULL,
          lastConnected INTEGER
        )
      ''');

      await db.execute('''
        INSERT INTO ${_tableConnections}_new
        (
          id, name, host, port, connectionType, username, password, 
          privateKey, usePrivateKey, createdAt, lastConnected
        )
        SELECT 
          id, name, host, port, 
          COALESCE(connectionType, 'ssh') as connectionType,
          username, password, privateKey, usePrivateKey, 
          createdAt, lastConnected
        FROM $_tableConnections
      ''');

      await db.execute('DROP TABLE $_tableConnections');
      await db.execute(
        'ALTER TABLE ${_tableConnections}_new RENAME TO $_tableConnections',
      );
    }
  }

  Future<List<TelnetConnection>> _getConnectionsFromDatabase() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(_tableConnections);

    return List.generate(maps.length, (i) {
      return TelnetConnection.fromJson(maps[i]);
    });
  }

  Future<void> _insertConnectionToDatabase(TelnetConnection connection) async {
    final db = await database;
    await db.insert(
      _tableConnections,
      connection.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _updateConnectionInDatabase(TelnetConnection connection) async {
    final db = await database;
    await db.update(
      _tableConnections,
      connection.toJson(),
      where: 'id = ?',
      whereArgs: [connection.id],
    );
  }

  Future<void> _deleteConnectionFromDatabase(String id) async {
    final db = await database;
    await db.delete(_tableConnections, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> _updateLastConnectedInDatabase(String id) async {
    final db = await database;
    await db.update(
      _tableConnections,
      {'lastConnected': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
