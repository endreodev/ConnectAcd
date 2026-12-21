import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';

/// Pede ao Android para isentar o app da otimização de bateria, que pode
/// suspender rede e CPU e derrubar a sessão Telnet. O sistema sempre mostra
/// um diálogo de confirmação (não dá para isentar em silêncio).
class BatteryOptimizationService {
  static const MethodChannel _channel = MethodChannel(
    'com.ibyt.connect_acd/keepalive',
  );
  static const String _prefsKey = 'battery_opt_last_asked';
  static const Duration askAgainAfter = Duration(days: 7);

  /// Decisão pura: pergunta se não está isento e não perguntou há pouco.
  static bool shouldAsk({
    required bool ignoring,
    required DateTime? lastAsked,
    required DateTime now,
  }) {
    if (ignoring) return false;
    if (lastAsked == null) return true;
    return now.difference(lastAsked) >= askAgainAfter;
  }

  /// Chame ao abrir o app. Nunca lança.
  static Future<void> askIfNeeded() async {
    try {
      final ignoring =
          await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          true;
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_prefsKey);
      final last = ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
      final now = DateTime.now();
      AppLog.i(
        LogTag.boot,
        'Otimização de bateria',
        context: {'isento': ignoring},
      );
      if (!shouldAsk(ignoring: ignoring, lastAsked: last, now: now)) return;
      await prefs.setInt(_prefsKey, now.millisecondsSinceEpoch);
      await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations');
    } catch (e) {
      debugPrint('⚠️ Bateria: não foi possível pedir a isenção - $e');
    }
  }
}
