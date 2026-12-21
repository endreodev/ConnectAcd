import 'dart:io';

import 'package:connectacd/services/log_queue.dart';
import 'package:flutter_test/flutter_test.dart';

LogEntry e(LogLevel level, String msg) =>
    LogEntry(level: level, tag: 'teste', message: msg);

void main() {
  test('nunca passa de 500 itens e descarta os mais antigos', () {
    final q = LogQueue(MemoryLogStore());
    for (var i = 0; i < 520; i++) {
      q.add(e(LogLevel.info, 'm$i'));
    }
    expect(q.length, 500);
    expect(q.items.first.message, 'm20');
    expect(q.items.last.message, 'm519');
  });

  test('error e fatal têm prioridade no descarte', () {
    final q = LogQueue(MemoryLogStore(), maxItems: 5);
    q.add(e(LogLevel.error, 'erro1'));
    q.add(e(LogLevel.fatal, 'fatal1'));
    for (var i = 0; i < 10; i++) {
      q.add(e(LogLevel.info, 'info$i'));
    }
    final msgs = q.items.map((x) => x.message).toList();
    expect(q.length, 5);
    expect(msgs, containsAll(['erro1', 'fatal1']));
    expect(msgs.last, 'info9');
  });

  test('se só houver prioritários, descarta o mais antigo deles', () {
    final q = LogQueue(MemoryLogStore(), maxItems: 3);
    for (var i = 0; i < 5; i++) {
      q.add(e(LogLevel.error, 'e$i'));
    }
    expect(q.items.map((x) => x.message), ['e2', 'e3', 'e4']);
  });

  test('persiste e recarrega após reiniciar, mantendo event_id', () async {
    final store = MemoryLogStore();
    final q1 = LogQueue(store);
    final a = e(LogLevel.warning, 'um');
    q1.add(a);
    q1.add(
      LogEntry(
        level: LogLevel.error,
        tag: 'api',
        message: 'dois',
        context: {'status': 500},
      ),
    );
    await q1.save();

    final q2 = LogQueue(store);
    await q2.load();
    expect(q2.length, 2);
    expect(q2.items.first.eventId, a.eventId);
    expect(q2.items.last.context, {'status': 500});
    expect(q2.items.last.level, LogLevel.error);
  });

  test('persiste em arquivo de verdade', () async {
    final dir = await Directory.systemTemp.createTemp('logq');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/fila.json');
    final q1 = LogQueue(FileLogStore(file));
    q1.add(e(LogLevel.info, 'no arquivo'));
    await q1.save();

    final q2 = LogQueue(FileLogStore(file));
    await q2.load();
    expect(q2.items.single.message, 'no arquivo');
  });

  test('arquivo corrompido recomeça vazio sem lançar', () async {
    final store = MemoryLogStore()..content = '{isso não é json';
    final q = LogQueue(store);
    await q.load();
    expect(q.isEmpty, isTrue);
  });

  test('logged_at sai em ISO-8601 com fuso', () {
    final json = e(LogLevel.info, 'x').toApi();
    expect(
      json['logged_at'],
      matches(RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d[+-]\d\d:\d\d$')),
    );
    expect(json['event_id'], isNotEmpty);
  });
}
