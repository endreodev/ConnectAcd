import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'diagnostic_mode.dart';
import 'log_masker.dart';
import 'log_queue.dart';
import 'log_uploader.dart';

export 'log_queue.dart' show LogLevel;

/// Tags padrão. Use sempre uma destas para facilitar o filtro no painel.
class LogTag {
  static const boot = 'boot';
  static const licenca = 'licenca';
  static const api = 'api';
  static const telnet = 'telnet';
  static const ui = 'ui';
  static const scanner = 'scanner';
  static const banco = 'banco';
  static const crash = 'crash';
}

/// Log do app: imprime no console em debug, grava um log local (que o
/// usuário pode baixar) e enfileira os eventos para envio ao painel da IBYT.
///
/// Nunca lança: uma falha de log jamais pode derrubar ou travar o app.
/// Dados sensíveis são mascarados por [LogMasker] antes de qualquer gravação.
class AppLog {
  AppLog._();

  static const MethodChannel _channel = MethodChannel(
    'com.ibyt.connect_acd/logs',
  );
  static const Duration flushInterval = Duration(seconds: 60);
  static const Duration urgentDelay = Duration(seconds: 5);
  static const int _maxMessage = 4000;
  static const int _maxTag = 60;
  static const int _maxStack = 6000;
  static const int _maxLocalBytes = 1024 * 1024;

  /// Nível mínimo enviado ao painel. Em produção, info (debug só local).
  /// Pode ser trocado para [LogLevel.debug] para diagnóstico remoto.
  static LogLevel minRemoteLevel = LogLevel.info;

  static LogQueue? _queue;
  static LogUploader? _uploader;
  static File? _localFile;
  static Timer? _periodic;
  static Timer? _urgent;
  static Timer? _diagTimer;
  static Timer? _diagFlush;
  static Timer? _heartbeatTimer;
  static final DiagnosticMode _diagnostic = DiagnosticMode();

  /// Intervalo do heartbeat que pergunta ao painel se há comando de diagnóstico.
  static const Duration heartbeatInterval = Duration(seconds: 60);

  /// Intervalo de envio enquanto o modo diagnóstico está ligado.
  static const Duration diagnosticFlushInterval = Duration(seconds: 5);

  /// True enquanto o painel mantém o modo diagnóstico ligado neste aparelho.
  static bool get diagnosticActive => _diagnostic.isActive;
  static Map<String, dynamic> _device = {};
  static String _appVersion = 'desconhecida';
  static bool _initialized = false;
  static Future<void> _localWrite = Future.value();
  static int _localAppends = 0;
  static final List<_Early> _early = [];

  static bool get isInitialized => _initialized;
  static String get appVersion => _appVersion;

  /// Prepara fila, log local e envio. Chame uma vez, cedo, no `main`.
  /// [credentials] e [revalidateLicense] vêm do serviço de licença.
  static Future<void> init({
    required Future<LogCredentials?> Function() credentials,
    required Future<void> Function() revalidateLicense,
    http.Client? client,
    Directory? directory,
  }) async {
    if (_initialized) return;
    try {
      final dir = directory ?? await getApplicationSupportDirectory();
      final queue = LogQueue(FileLogStore(File('${dir.path}/log_queue.json')));
      await queue.load();
      _queue = queue;
      _localFile = File('${dir.path}/app_log.txt');

      try {
        final info = await _channel.invokeMapMethod<String, dynamic>(
          'deviceInfo',
        );
        if (info != null) {
          _device = {
            'modelo': info['model'],
            'fabricante': info['manufacturer'],
            'android': info['release'],
            'sdk': info['sdk'],
          };
          final name = info['versionName']?.toString();
          final code = info['versionCode']?.toString();
          if (name != null && name.isNotEmpty) {
            _appVersion = code == null ? name : '$name+$code';
          }
        }
      } catch (_) {}

      _uploader = LogUploader(
        queue: queue,
        credentials: credentials,
        revalidateLicense: revalidateLicense,
        appVersion: _appVersion,
        client: client,
      );
      _uploader!.onResponse = _onServerResponse;
      _initialized = true;

      _periodic?.cancel();
      _periodic = Timer.periodic(flushInterval, (_) => flushNow());
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(
        heartbeatInterval,
        (_) => unawaited(_uploader?.heartbeat() ?? Future<void>.value()),
      );

      for (final e in _early) {
        _record(e.level, e.tag, e.message, e.context, e.error, e.stack);
      }
      _early.clear();

      await _collectNativeCrash();
    } catch (e) {
      debugPrint('⚠️ AppLog não iniciou: $e');
    }
  }

  static void d(String tag, String message, {Map<String, dynamic>? context}) =>
      log(LogLevel.debug, tag, message, context: context);

  static void i(String tag, String message, {Map<String, dynamic>? context}) =>
      log(LogLevel.info, tag, message, context: context);

  static void w(
    String tag,
    String message, {
    Map<String, dynamic>? context,
    Object? error,
    StackTrace? stackTrace,
  }) => log(
    LogLevel.warning,
    tag,
    message,
    context: context,
    error: error,
    stackTrace: stackTrace,
  );

  static void e(
    String tag,
    String message, {
    Map<String, dynamic>? context,
    Object? error,
    StackTrace? stackTrace,
  }) => log(
    LogLevel.error,
    tag,
    message,
    context: context,
    error: error,
    stackTrace: stackTrace,
  );

  static void f(
    String tag,
    String message, {
    Map<String, dynamic>? context,
    Object? error,
    StackTrace? stackTrace,
  }) => log(
    LogLevel.fatal,
    tag,
    message,
    context: context,
    error: error,
    stackTrace: stackTrace,
  );

  static void log(
    LogLevel level,
    String tag,
    String message, {
    Map<String, dynamic>? context,
    Object? error,
    StackTrace? stackTrace,
  }) {
    try {
      if (!_initialized) {
        if (_early.length < 100) {
          _early.add(_Early(level, tag, message, context, error, stackTrace));
        }
        if (kDebugMode) debugPrint('[${level.name}] $tag: $message');
        return;
      }
      _record(level, tag, message, context, error, stackTrace);
    } catch (e) {
      debugPrint('⚠️ AppLog.log falhou: $e');
    }
  }

  static void _record(
    LogLevel level,
    String tag,
    String message,
    Map<String, dynamic>? context,
    Object? error,
    StackTrace? stack,
  ) {
    var text = message;
    if (error != null) text = '$text | erro: $error';
    text = LogMasker.maskText(text);
    if (text.length > _maxMessage) text = text.substring(0, _maxMessage);
    final safeTag = tag.length > _maxTag ? tag.substring(0, _maxTag) : tag;

    final ctx = <String, dynamic>{...?context};
    if (stack != null) {
      var s = stack.toString();
      if (s.length > _maxStack) s = s.substring(0, _maxStack);
      ctx['stack'] = s;
    }
    if (_device.isNotEmpty) ctx['aparelho'] = _device;
    ctx['fila'] = _queue?.length ?? 0;
    final maskedCtx = LogMasker.maskContext(ctx);

    final entry = LogEntry(
      level: level,
      tag: safeTag,
      message: text,
      context: maskedCtx,
    );

    if (kDebugMode) debugPrint('[${level.name}] $safeTag: $text');
    _appendLocal(entry);

    if (level.index < minRemoteLevel.index) return;
    final queue = _queue;
    if (queue == null) return;
    queue.add(entry);
    if (entry.isPriority) {
      unawaited(queue.save());
      _scheduleUrgentFlush();
    } else {
      queue.scheduleSave();
    }
  }

  static void _scheduleUrgentFlush() {
    _urgent?.cancel();
    _urgent = Timer(urgentDelay, flushNow);
  }

  /// Tenta enviar a fila agora. Nunca lança.
  static Future<void> flushNow() async {
    try {
      await _uploader?.flush();
    } catch (e) {
      debugPrint('⚠️ AppLog.flush falhou: $e');
    }
  }

  /// O app foi para segundo plano: grava a fila e tenta enviar.
  static void onBackground() {
    try {
      final queue = _queue;
      if (queue != null) unawaited(queue.save());
      unawaited(flushNow());
    } catch (_) {}
  }

  /// A licença foi validada (ou revalidada): libera o envio e tenta enviar.
  static void onLicenseValidated({required bool licensed}) {
    try {
      _uploader?.onLicenseValidated(licensed: licensed);
      unawaited(flushNow());
    } catch (_) {}
  }

  // ---- Modo diagnóstico (comando do painel) -------------------------------

  static void _onServerResponse(Map<String, dynamic> data) {
    final action = _diagnostic.apply(DiagnosticCommand.fromResponse(data));
    if (action == DiagnosticAction.started) {
      _startDiagnostic(DiagnosticCommand.fromResponse(data).minutes);
    } else if (action == DiagnosticAction.stopped) {
      _endDiagnostic('desligado pelo painel');
    }
  }

  static void _startDiagnostic(int minutes) {
    minRemoteLevel = LogLevel.debug;
    _diagFlush?.cancel();
    _diagFlush = Timer.periodic(diagnosticFlushInterval, (_) => flushNow());
    _diagTimer?.cancel();
    _diagTimer = Timer(Duration(minutes: minutes), () {
      _diagnostic.stop();
      _endDiagnostic('tempo esgotado');
    });
    i(LogTag.boot, 'Modo diagnóstico ligado', context: {'minutos': minutes});
  }

  static void _endDiagnostic(String reason) {
    i(LogTag.boot, 'Modo diagnóstico desligado', context: {'motivo': reason});
    _diagTimer?.cancel();
    _diagFlush?.cancel();
    _diagTimer = null;
    _diagFlush = null;
    minRemoteLevel = LogLevel.info;
    unawaited(flushNow());
  }

  // ---- Erros não tratados -------------------------------------------------

  static void recordFlutterError(FlutterErrorDetails details) {
    f(
      LogTag.crash,
      'Erro do Flutter: ${details.exceptionAsString()}',
      context: {'library': details.library ?? ''},
      stackTrace: details.stack,
    );
  }

  static void recordUncaught(Object error, StackTrace? stack) {
    final c = classifyUncaught(error, stack);
    log(
      c.level,
      c.tag,
      c.message,
      context: c.context,
      error: error,
      stackTrace: c.stack,
    );
  }

  /// Decide como um erro não tratado é registrado. Erros de rede
  /// ([SocketException], ex.: escrita em conexão derrubada) são avisos
  /// da tag telnet; os demais são fatais. Sem pilha (erro nascido no código
  /// nativo), registra o tipo do erro e `stack_indisponivel`.
  @visibleForTesting
  static ({
    LogLevel level,
    String tag,
    String message,
    Map<String, dynamic> context,
    StackTrace? stack,
  })
  classifyUncaught(Object error, StackTrace? stack) {
    final hasStack = stack != null && stack.toString().trim().isNotEmpty;
    final ctx = <String, dynamic>{'tipo': error.runtimeType.toString()};
    if (!hasStack) ctx['stack_indisponivel'] = true;
    final usable = hasStack ? stack : null;
    if (error is SocketException) {
      ctx['errno'] = error.osError?.errorCode;
      final addr = error.address;
      if (addr != null) ctx['endereco'] = addr.address;
      if (error.port != null) ctx['porta'] = error.port;
      return (
        level: LogLevel.warning,
        tag: LogTag.telnet,
        message: 'Erro de rede não tratado',
        context: ctx,
        stack: usable,
      );
    }
    return (
      level: LogLevel.fatal,
      tag: LogTag.crash,
      message: 'Erro não tratado',
      context: ctx,
      stack: usable,
    );
  }

  /// Lê o crash nativo gravado antes do app fechar e o registra como fatal.
  static Future<void> _collectNativeCrash() async {
    try {
      final raw = await _channel.invokeMethod<String>('takeNativeCrash');
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      f(
        LogTag.crash,
        'Crash nativo: ${data['message'] ?? ''}',
        context: {
          'thread': data['thread'],
          'ocorrido_em': data['at'],
          'stack': data['stack'],
        },
      );
      final queue = _queue;
      if (queue != null) unawaited(queue.save());
      _scheduleUrgentFlush();
    } catch (_) {}
  }

  // ---- Log local e download ----------------------------------------------

  static void _appendLocal(LogEntry e) {
    final file = _localFile;
    if (file == null) return;
    final ctx = e.context == null ? '' : ' ${jsonEncode(e.context)}';
    final line =
        '${isoWithOffset(e.loggedAt)} [${e.level.name.toUpperCase()}] '
        '${e.tag}: ${e.message}$ctx\n';
    _localWrite = _localWrite.then((_) async {
      try {
        await file.parent.create(recursive: true);
        await file.writeAsString(line, mode: FileMode.append);
        if (++_localAppends % 50 == 0) await _trimLocal(file);
      } catch (_) {}
    });
  }

  static Future<void> _trimLocal(File file) async {
    final length = await file.length();
    if (length <= _maxLocalBytes) return;
    final bytes = await file.readAsBytes();
    var start = bytes.length - _maxLocalBytes ~/ 2;
    while (start < bytes.length && bytes[start] != 10) {
      start++;
    }
    await file.writeAsBytes(bytes.sublist(start + 1));
  }

  /// Texto do log local (vazio se não houver).
  static Future<String> readLocalLog() async {
    await _localWrite;
    final file = _localFile;
    if (file == null || !await file.exists()) return '';
    return file.readAsString();
  }

  /// Grava o log local em Downloads e, só se deu certo, apaga o log local.
  /// Devolve o caminho exibido ao usuário ou null se não conseguiu.
  static Future<String?> downloadLocalLog() async {
    try {
      final body = await readLocalLog();
      final stamp = DateTime.now()
          .toIso8601String()
          .split('.')
          .first
          .replaceAll(':', '-');
      final header =
          'ConnectACD $_appVersion\n'
          'Aparelho: ${jsonEncode(_device)}\n'
          'Gerado em: ${isoWithOffset(DateTime.now())}\n\n';
      final content = body.isEmpty ? '$header(log vazio)\n' : header + body;
      final saved = await _channel.invokeMethod<String>('saveToDownloads', {
        'name': 'connectacd-log-$stamp.txt',
        'content': content,
      });
      if (saved == null) return null;
      await clearLocalLog();
      return saved;
    } catch (e) {
      debugPrint('⚠️ Erro ao baixar o log: $e');
      return null;
    }
  }

  static Future<void> clearLocalLog() async {
    await _localWrite;
    final file = _localFile;
    if (file != null && await file.exists()) await file.delete();
  }
}

class _Early {
  _Early(this.level, this.tag, this.message, this.context, this.error, this.stack);
  final LogLevel level;
  final String tag;
  final String message;
  final Map<String, dynamic>? context;
  final Object? error;
  final StackTrace? stack;
}
