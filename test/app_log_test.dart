import 'dart:io';

import 'package:connectacd/services/app_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('classificação de erros não tratados', () {
    test('SocketException é aviso de rede, não fatal', () {
      final c = AppLog.classifyUncaught(
        const SocketException(
          'Software caused connection abort',
          osError: OSError('Software caused connection abort', 103),
          address: null,
          port: 36322,
        ),
        null,
      );
      expect(c.level, LogLevel.warning);
      expect(c.tag, LogTag.telnet);
      expect(c.context['errno'], 103);
      expect(c.context['tipo'], 'SocketException');
    });

    test('erro comum continua fatal', () {
      final c = AppLog.classifyUncaught(StateError('quebrou'), StackTrace.current);
      expect(c.level, LogLevel.fatal);
      expect(c.tag, LogTag.crash);
    });

    test('sem pilha, registra que ela está indisponível e o tipo do erro', () {
      final c = AppLog.classifyUncaught(StateError('x'), StackTrace.empty);
      expect(c.context['stack_indisponivel'], isTrue);
      expect(c.context['tipo'], 'StateError');
    });
  });
}
