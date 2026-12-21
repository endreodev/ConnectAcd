import 'dart:async';

/// Executa uma ação por vez e ignora chamadas repetidas enquanto a anterior
/// roda e durante um curto [cooldown] depois dela.
///
/// Usado em toques que abrem ou fecham telas: dois toques rápidos empilhavam
/// duas rotas durante a animação de transição, o que gera o erro
/// "RenderBox was not laid out: RenderFractionalTranslation" (issue #8).
class ActionGuard {
  ActionGuard({this.cooldown = defaultCooldown});

  /// Cobre a animação de troca de tela (~300 ms no Android).
  static const Duration defaultCooldown = Duration(milliseconds: 800);

  final Duration cooldown;
  bool _busy = false;

  /// Roda [action] se não houver outra em andamento. Devolve `true` se rodou
  /// e `false` se a chamada foi ignorada. Erros da ação são repassados.
  Future<bool> run(FutureOr<void> Function() action) async {
    if (_busy) return false;
    _busy = true;
    try {
      await action();
    } finally {
      if (cooldown == Duration.zero) {
        _busy = false;
      } else {
        Timer(cooldown, () => _busy = false);
      }
    }
    return true;
  }
}
