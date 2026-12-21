import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Liga e desliga o serviço em primeiro plano do Android que mantém a sessão
/// Telnet viva com o app em segundo plano (Wi-Fi ativo, CPU acordada e
/// notificação "Sessão Protheus ativa"). Falhas nunca derrubam a sessão.
class KeepAliveService {
  static const MethodChannel _channel = MethodChannel(
    'com.ibyt.connect_acd/keepalive',
  );

  static bool _running = false;

  static bool get isRunning => _running;

  static Future<void> start() async {
    if (_running) return;
    _running = true;
    try {
      await _channel.invokeMethod<bool>('start');
      debugPrint('🛡️ KeepAlive: serviço iniciado');
    } catch (e) {
      debugPrint('⚠️ KeepAlive: não foi possível iniciar - $e');
    }
  }

  static Future<void> stop() async {
    if (!_running) return;
    _running = false;
    try {
      await _channel.invokeMethod<bool>('stop');
      debugPrint('🛡️ KeepAlive: serviço parado');
    } catch (e) {
      debugPrint('⚠️ KeepAlive: não foi possível parar - $e');
    }
  }
}
