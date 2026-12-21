import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'log_queue.dart';

/// Dados do aparelho exigidos pela API de logs (os mesmos da licença).
class LogCredentials {
  const LogCredentials({
    required this.apiKey,
    required this.code,
    required this.deviceUid,
  });
  final String apiKey;
  final String code;
  final String deviceUid;
}

/// Envia a fila de logs ao painel da IBYT, em lotes, um envio por vez.
/// Nenhuma falha daqui pode travar ou derrubar o app: tudo é capturado.
class LogUploader {
  LogUploader({
    required this.queue,
    required this.credentials,
    required this.revalidateLicense,
    required this.appVersion,
    http.Client? client,
    Uri? url,
    DateTime Function()? clock,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client,
       url = url ?? defaultUrl,
       _clock = clock ?? DateTime.now;

  static final Uri defaultUrl = Uri.parse(
    'https://ibyt.com.br/api/device-log.php',
  );
  static const int maxItems = 100;
  static const int maxBodyBytes = 512 * 1024;
  static const Duration backoffStart = Duration(seconds: 30);
  static const Duration backoffMax = Duration(minutes: 15);
  static const Duration defaultRetryAfter = Duration(seconds: 60);

  final LogQueue queue;

  /// Devolve null enquanto não houver código de ativação e device_uid salvos.
  final Future<LogCredentials?> Function() credentials;

  /// Revalida a licença (isso também cadastra o aparelho no servidor).
  final Future<void> Function() revalidateLicense;
  final String appVersion;
  final Uri url;
  final Duration timeout;
  final http.Client? _client;
  final DateTime Function() _clock;

  /// Chamado com o corpo JSON de toda resposta 200 (inclusive heartbeat).
  void Function(Map<String, dynamic> data)? onResponse;

  bool _sending = false;
  bool _heartbeating = false;
  bool _sessionStopped = false;
  bool _awaitingValidation = false;
  int _failures = 0;
  DateTime? _nextAttemptAt;

  bool get isSessionStopped => _sessionStopped;
  bool get isAwaitingValidation => _awaitingValidation;
  DateTime? get nextAttemptAt => _nextAttemptAt;

  /// Chamado quando a licença é validada. Libera o envio se o aparelho
  /// está licenciado.
  void onLicenseValidated({required bool licensed}) {
    if (licensed) _awaitingValidation = false;
  }

  /// Monta o próximo lote: até [limit] itens e até 512 KB de corpo.
  @visibleForTesting
  List<LogEntry> buildBatch(
    LogCredentials creds, {
    int limit = maxItems,
    int maxBytes = maxBodyBytes,
  }) {
    final base = utf8.encode(_body(creds, const [])).length;
    final batch = <LogEntry>[];
    var size = base;
    for (final entry in queue.items) {
      if (batch.length >= limit) break;
      final entrySize = utf8.encode(jsonEncode(entry.toApi())).length + 1;
      if (batch.isNotEmpty && size + entrySize > maxBytes) break;
      batch.add(entry);
      size += entrySize;
    }
    return batch;
  }

  String _body(
    LogCredentials creds,
    List<LogEntry> batch, {
    bool heartbeat = false,
  }) => jsonEncode({
    if (heartbeat) 'heartbeat': true,
    'api_key': creds.apiKey,
    'code': creds.code,
    'device_uid': creds.deviceUid,
    'app_version': appVersion,
    'logs': batch.map((e) => e.toApi()).toList(),
  });

  /// Tenta enviar o que está na fila. Só roda um envio por vez.
  Future<void> flush() async {
    if (_sending || _sessionStopped || _awaitingValidation) return;
    if (queue.isEmpty) return;
    final next = _nextAttemptAt;
    if (next != null && _clock().isBefore(next)) return;

    _sending = true;
    try {
      final creds = await credentials();
      if (creds == null) return;

      var limit = maxItems;
      while (!queue.isEmpty && !_sessionStopped && !_awaitingValidation) {
        final batch = buildBatch(creds, limit: limit);
        final outcome = await _sendBatch(creds, batch);
        if (outcome == _Outcome.halve) {
          if (batch.length <= 1) {
            // Item sozinho grande demais: descarta para não travar a fila.
            queue.removeByIds({batch.first.eventId});
          } else {
            limit = (batch.length / 2).ceil();
          }
          continue;
        }
        if (outcome == _Outcome.stop) break;
      }
      await queue.save();
    } catch (e) {
      debugPrint('⚠️ Erro inesperado no envio de logs: $e');
    } finally {
      _sending = false;
    }
  }

  void _notify(Map<String, dynamic> data) {
    try {
      onResponse?.call(data);
    } catch (e) {
      debugPrint('⚠️ onResponse falhou: $e');
    }
  }

  /// Consulta o painel sem enviar logs (para receber o comando de
  /// diagnóstico). Qualquer falha é ignorada: não mexe em espera nem na fila.
  Future<void> heartbeat() async {
    if (_heartbeating || _sending || _sessionStopped || _awaitingValidation) {
      return;
    }
    _heartbeating = true;
    final client = _client ?? http.Client();
    try {
      final creds = await credentials();
      if (creds == null) return;
      final response = await client
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: _body(creds, const [], heartbeat: true),
          )
          .timeout(timeout);
      if (response.statusCode != 200) return;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['ok'] != false) {
        _notify(decoded);
      }
    } catch (e) {
      debugPrint('⚠️ Heartbeat de logs falhou: $e');
    } finally {
      _heartbeating = false;
      if (_client == null) client.close();
    }
  }

  Future<_Outcome> _sendBatch(
    LogCredentials creds,
    List<LogEntry> batch,
  ) async {
    final client = _client ?? http.Client();
    try {
      final response = await client
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: _body(creds, batch),
          )
          .timeout(timeout);

      Map<String, dynamic> data = {};
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {}
      final status = (data['status'] ?? '').toString();
      final code = response.statusCode;

      if (code == 200 && data['ok'] != false) {
        _notify(data);
        queue.removeByIds(batch.map((e) => e.eventId).toSet());
        _failures = 0;
        _nextAttemptAt = null;
        return _Outcome.sent;
      }

      if (code == 413 || status == 'too_many_items') return _Outcome.halve;

      if (code == 429 || status == 'rate_limited') {
        final seconds =
            _asInt(data['retry_after']) ??
            _asInt(response.headers['retry-after']);
        _nextAttemptAt = _clock().add(
          seconds != null ? Duration(seconds: seconds) : defaultRetryAfter,
        );
        return _Outcome.stop;
      }

      switch (status) {
        case 'device_not_found':
        case 'missing_device':
          try {
            await revalidateLicense();
          } catch (e) {
            debugPrint('⚠️ Erro ao revalidar a licença: $e');
          }
          return _Outcome.stop; // tenta de novo no próximo ciclo
        case 'missing_code':
        case 'invalid_code':
        case 'code_mismatch':
          _awaitingValidation = true;
          return _Outcome.stop;
        case 'blocked':
          queue.clear();
          _awaitingValidation = true;
          return _Outcome.stop;
        case 'invalid_key':
        case 'app_inactive':
          _sessionStopped = true;
          return _Outcome.stop;
      }

      if (code == 401 || (code == 403 && status.isEmpty)) {
        _sessionStopped = true;
        return _Outcome.stop;
      }

      _backoff();
      return _Outcome.stop;
    } catch (e) {
      debugPrint('⚠️ Falha de rede no envio de logs: $e');
      _backoff();
      return _Outcome.stop;
    } finally {
      if (_client == null) client.close();
    }
  }

  /// Espera 30 s, 1 min, 2 min... até 15 min entre tentativas.
  void _backoff() {
    _failures++;
    final seconds = backoffStart.inSeconds * (1 << (_failures - 1).clamp(0, 10));
    final wait = Duration(
      seconds: seconds > backoffMax.inSeconds ? backoffMax.inSeconds : seconds,
    );
    _nextAttemptAt = _clock().add(wait);
  }

  static int? _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '');
  }
}

enum _Outcome { sent, halve, stop }
