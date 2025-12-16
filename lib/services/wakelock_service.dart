import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:flutter/foundation.dart';

/// Serviço para gerenciar WakeLock e manter a tela ativa
class WakeLockService {
  static bool _isWakeLockEnabled = false;
  
  /// Habilita WakeLock - mantém a tela ativa
  static Future<void> enable() async {
    try {
      await WakelockPlus.enable();
      _isWakeLockEnabled = true;
      debugPrint('🔋 WakeLock: Tela será mantida ativa');
    } catch (e) {
      debugPrint('⚠️ WakeLock: Erro ao ativar - $e');
    }
  }
  
  /// Desabilita WakeLock - permite que a tela bloqueie
  static Future<void> disable() async {
    try {
      await WakelockPlus.disable();
      _isWakeLockEnabled = false;
      debugPrint('🔋 WakeLock: Tela pode bloquear normalmente');
    } catch (e) {
      debugPrint('⚠️ WakeLock: Erro ao desativar - $e');
    }
  }
  
  /// Verifica se WakeLock está habilitado
  static bool get isEnabled => _isWakeLockEnabled;
  
  /// Toggle WakeLock
  static Future<void> toggle() async {
    if (_isWakeLockEnabled) {
      await disable();
    } else {
      await enable();
    }
  }
}
