import 'dart:async';

import 'package:connectacd/utils/action_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ignora a segunda chamada enquanto a primeira ainda roda', () async {
    final guard = ActionGuard(cooldown: Duration.zero);
    final liberar = Completer<void>();
    var execucoes = 0;

    final primeira = guard.run(() async {
      execucoes++;
      await liberar.future;
    });
    final segunda = await guard.run(() async => execucoes++);

    expect(segunda, isFalse);
    liberar.complete();
    expect(await primeira, isTrue);
    expect(execucoes, 1);
  });

  test('ignora chamadas durante o cooldown e libera depois', () async {
    final guard = ActionGuard(cooldown: const Duration(milliseconds: 200));
    var execucoes = 0;

    expect(await guard.run(() async => execucoes++), isTrue);
    expect(await guard.run(() async => execucoes++), isFalse);

    await Future.delayed(const Duration(milliseconds: 250));
    expect(await guard.run(() async => execucoes++), isTrue);
    expect(execucoes, 2);
  });

  test('libera de novo mesmo quando a ação falha', () async {
    final guard = ActionGuard(cooldown: Duration.zero);

    await expectLater(
      guard.run(() async => throw StateError('falhou')),
      throwsStateError,
    );

    expect(await guard.run(() async {}), isTrue);
  });
}
