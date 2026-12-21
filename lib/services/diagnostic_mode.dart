/// Comando de diagnóstico enviado pelo painel da IBYT na resposta da API de
/// logs: `"diagnostic": true` ou `"diagnostic": {"enabled": true, "minutes": 30}`.
class DiagnosticCommand {
  const DiagnosticCommand({required this.enabled, this.minutes = defaultMinutes});

  static const int defaultMinutes = 30;
  static const int maxMinutes = 60;

  final bool enabled;
  final int minutes;

  factory DiagnosticCommand.fromResponse(Map<String, dynamic> data) {
    final raw = data['diagnostic'];
    if (raw == true) return const DiagnosticCommand(enabled: true);
    if (raw is Map && raw['enabled'] == true) {
      final m = raw['minutes'];
      final minutes = m is num ? m.toInt() : int.tryParse('$m');
      return DiagnosticCommand(
        enabled: true,
        minutes: (minutes == null || minutes < 1)
            ? defaultMinutes
            : (minutes > maxMinutes ? maxMinutes : minutes),
      );
    }
    return const DiagnosticCommand(enabled: false);
  }
}

enum DiagnosticAction { none, started, stopped }

/// Estado do modo diagnóstico: liga pelo comando do painel, expira sozinho e
/// só religa depois que o painel limpar o comando (evita loop).
class DiagnosticMode {
  DiagnosticMode({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  DateTime? _until;
  bool _armed = true;

  bool get isActive => _until != null && _clock().isBefore(_until!);

  DiagnosticAction apply(DiagnosticCommand cmd) {
    if (!cmd.enabled) {
      _armed = true;
      if (isActive) {
        _until = null;
        return DiagnosticAction.stopped;
      }
      return DiagnosticAction.none;
    }
    if (isActive || !_armed) return DiagnosticAction.none;
    _armed = false;
    _until = _clock().add(Duration(minutes: cmd.minutes));
    return DiagnosticAction.started;
  }

  /// Encerra por expiração (chamado pelo timer do app).
  void stop() => _until = null;
}
