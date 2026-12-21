import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

enum LogLevel { debug, info, warning, error, fatal }

/// Data e hora ISO-8601 com fuso (ex.: 2026-12-21T09:25:01-04:00).
String isoWithOffset(DateTime time) {
  final local = time.toLocal();
  final offset = local.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final abs = offset.abs();
  final hh = abs.inHours.toString().padLeft(2, '0');
  final mm = (abs.inMinutes % 60).toString().padLeft(2, '0');
  final base = local.toIso8601String().split('.').first;
  return '$base$sign$hh:$mm';
}

/// Um evento de log já mascarado, pronto para guardar e enviar.
class LogEntry {
  LogEntry({
    required this.level,
    required this.tag,
    required this.message,
    this.context,
    DateTime? loggedAt,
    String? eventId,
  }) : loggedAt = loggedAt ?? DateTime.now(),
       eventId = eventId ?? const Uuid().v4();

  final LogLevel level;
  final String tag;
  final String message;
  final Map<String, dynamic>? context;
  final DateTime loggedAt;
  final String eventId;

  /// `error` e `fatal` têm prioridade: são os últimos a serem descartados.
  bool get isPriority => level.index >= LogLevel.error.index;

  /// Formato do contrato com a API (`device-log.php`).
  Map<String, dynamic> toApi() => {
    'level': level.name,
    'tag': tag,
    'message': message,
    if (context != null) 'context': context,
    'logged_at': isoWithOffset(loggedAt),
    'event_id': eventId,
  };

  factory LogEntry.fromJson(Map<String, dynamic> json) => LogEntry(
    level: LogLevel.values.firstWhere(
      (l) => l.name == json['level'],
      orElse: () => LogLevel.info,
    ),
    tag: (json['tag'] ?? '').toString(),
    message: (json['message'] ?? '').toString(),
    context: json['context'] is Map
        ? Map<String, dynamic>.from(json['context'] as Map)
        : null,
    loggedAt: DateTime.tryParse((json['logged_at'] ?? '').toString()),
    eventId: (json['event_id'] ?? '').toString().isEmpty
        ? null
        : json['event_id'].toString(),
  );
}

/// Onde a fila fica guardada entre aberturas do app.
abstract class LogStore {
  Future<String?> read();
  Future<void> write(String content);
}

class FileLogStore implements LogStore {
  FileLogStore(this.file);
  final File file;

  @override
  Future<String?> read() async =>
      await file.exists() ? file.readAsString() : null;

  @override
  Future<void> write(String content) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(file.path);
  }
}

class MemoryLogStore implements LogStore {
  String? content;

  @override
  Future<String?> read() async => content;

  @override
  Future<void> write(String value) async => content = value;
}

/// Fila local persistida de logs a enviar. Guarda no máximo [maxItems];
/// ao encher descarta os mais antigos, poupando `error` e `fatal`.
class LogQueue {
  LogQueue(this._store, {this.maxItems = 500});

  static const Duration saveDelay = Duration(seconds: 2);

  final LogStore _store;
  final int maxItems;
  final List<LogEntry> _items = [];
  Timer? _saveTimer;
  Future<void> _saving = Future.value();

  List<LogEntry> get items => List.unmodifiable(_items);
  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;

  Future<void> load() async {
    try {
      final raw = await _store.read();
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List;
      _items
        ..clear()
        ..addAll(
          list.map((e) => LogEntry.fromJson(Map<String, dynamic>.from(e))),
        );
      _trim();
    } catch (e) {
      debugPrint('⚠️ Fila de logs ilegível, recomeçando vazia: $e');
      _items.clear();
    }
  }

  void add(LogEntry entry) {
    _items.add(entry);
    _trim();
  }

  void removeByIds(Set<String> ids) =>
      _items.removeWhere((e) => ids.contains(e.eventId));

  void clear() => _items.clear();

  void _trim() {
    while (_items.length > maxItems) {
      final i = _items.indexWhere((e) => !e.isPriority);
      _items.removeAt(i >= 0 ? i : 0);
    }
  }

  /// Agenda a gravação em disco (agrupa várias entradas seguidas).
  void scheduleSave() {
    _saveTimer ??= Timer(saveDelay, () {
      _saveTimer = null;
      unawaited(save());
    });
  }

  /// Grava agora. Gravações são feitas uma de cada vez e nunca lançam.
  Future<void> save() {
    _saveTimer?.cancel();
    _saveTimer = null;
    _saving = _saving.then((_) async {
      try {
        await _store.write(
          jsonEncode(_items.map((e) => e.toApi()).toList()),
        );
      } catch (e) {
        debugPrint('⚠️ Erro ao gravar a fila de logs: $e');
      }
    });
    return _saving;
  }
}
