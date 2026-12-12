import 'dart:convert';

import 'package:connectacd/services/telnet_service.dart';
import 'package:flutter_test/flutter_test.dart';

const iac = TelnetProtocol.iac;
const will = TelnetProtocol.will;
const wont = TelnetProtocol.wont;
const doCmd = TelnetProtocol.doCmd;
const dont = TelnetProtocol.dont;
const sb = TelnetProtocol.sb;
const se = TelnetProtocol.se;

void main() {
  late List<List<int>> sent;
  late TelnetProtocol protocol;

  setUp(() {
    sent = [];
    protocol = TelnetProtocol(sent.add);
  });

  group('texto', () {
    test('texto ASCII passa sem alteração', () {
      expect(protocol.process(ascii.encode('login: ')), 'login: ');
      expect(sent, isEmpty);
    });

    test('acentos em Windows-1252 (Protheus) são decodificados', () {
      // "Endereço: Ação" em Windows-1252
      final bytes = [...ascii.encode('Endere'), 0xE7, ...ascii.encode('o: A'),
        0xE7, 0xE3, 0x6F];
      expect(protocol.process(bytes), 'Endereço: Ação');
    });

    test('faixa 0x80-0x9F do Windows-1252', () {
      expect(protocol.process([0x80, 0x93, 0x94, 0x96]), '€“”–');
    });

    test('envio é codificado em Windows-1252', () {
      expect(TelnetProtocol.encode('ção€\r\n'),
          [0xE7, 0xE3, 0x6F, 0x80, 13, 10]);
    });

    test('envio troca caracteres sem representação por ?', () {
      expect(TelnetProtocol.encode('a😀b'), [0x61, 0x3F, 0x62]);
    });

    test('envio dobra o byte 255', () {
      expect(TelnetProtocol.encode('ÿ'), [iac, iac]);
    });

    test('CR NUL vira CR', () {
      expect(protocol.process([65, 13, 0, 66]), 'A\rB');
    });

    test('IAC IAC é o byte 255 literal', () {
      expect(protocol.process([65, iac, iac]), 'Aÿ');
    });
  });

  group('negociação', () {
    test('comandos IAC não aparecem no texto', () {
      final text = protocol.process([
        iac, will, TelnetProtocol.optEcho, //
        ...ascii.encode('Usuario: '),
      ]);
      expect(text, 'Usuario: ');
    });

    test('aceita ECHO e SGA do servidor', () {
      protocol.process([iac, will, 1, iac, will, 3]);
      expect(sent, [
        [iac, doCmd, 1],
        [iac, doCmd, 3],
      ]);
    });

    test('recusa opções não suportadas', () {
      protocol.process([iac, doCmd, 31, iac, will, 5]); // NAWS, STATUS
      expect(sent, [
        [iac, wont, 31],
        [iac, dont, 5],
      ]);
    });

    test('não repete a mesma resposta (sem laço)', () {
      protocol.process([iac, will, 1]);
      protocol.process([iac, will, 1]);
      expect(sent, [
        [iac, doCmd, 1],
      ]);
    });

    test('não responde WONT de opção que já estava desativada', () {
      protocol.process([iac, wont, 1, iac, dont, 24]);
      expect(sent, isEmpty);
    });

    test('comando partido entre pacotes', () {
      expect(protocol.process([iac]), '');
      expect(protocol.process([will]), '');
      expect(protocol.process([1, 65]), 'A');
      expect(sent, [
        [iac, doCmd, 1],
      ]);
    });

    test('informa o tipo de terminal quando o servidor pede', () {
      protocol.process([iac, doCmd, 24]);
      protocol.process([iac, sb, 24, 1, iac, se]);
      expect(sent, [
        [iac, will, 24],
        [iac, sb, 24, 0, ...ascii.encode('VT100'), iac, se],
      ]);
    });
  });
}
