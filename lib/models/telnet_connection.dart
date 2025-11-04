import 'package:uuid/uuid.dart';

class TelnetConnection {
  final String id;
  final String name;
  final String host;
  final int port;
  final String? username;
  final String? password;
  final DateTime createdAt;
  final DateTime? lastConnected;

  TelnetConnection({
    String? id,
    required this.name,
    required this.host,
    int? port,
    this.username,
    this.password,
    DateTime? createdAt,
    this.lastConnected,
  }) : id = id ?? const Uuid().v4(),
       port = port ?? 23, // Default Telnet port
       createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'host': host,
      'port': port,
      'username': username ?? '',
      'password': password ?? '',
      'createdAt': createdAt.millisecondsSinceEpoch,
      'lastConnected': lastConnected?.millisecondsSinceEpoch,
    };
  }

  factory TelnetConnection.fromJson(Map<String, dynamic> json) {
    return TelnetConnection(
      id: json['id'],
      name: json['name'],
      host: json['host'],
      port: json['port'] ?? 23,
      username: json['username'] == null || json['username'] == ''
          ? null
          : json['username'],
      password: json['password'] == null || json['password'] == ''
          ? null
          : json['password'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt']),
      lastConnected: json['lastConnected'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['lastConnected'])
          : null,
    );
  }

  TelnetConnection copyWith({
    String? name,
    String? host,
    int? port,
    String? username,
    String? password,
    DateTime? lastConnected,
  }) {
    return TelnetConnection(
      id: id,
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      username: username ?? this.username,
      password: password ?? this.password,
      createdAt: createdAt,
      lastConnected: lastConnected ?? this.lastConnected,
    );
  }
}
