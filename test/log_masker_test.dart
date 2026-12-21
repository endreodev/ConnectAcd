import 'package:connectacd/services/log_masker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(LogMasker.clearSecretsForTesting);

  group('mascara dados sensíveis', () {
    test('e-mail', () {
      expect(LogMasker.maskText('erro de joao.silva@empresa.com.br no login'),
          'erro de *** no login');
    });

    test('CPF com e sem pontuação', () {
      expect(LogMasker.maskText('cpf 123.456.789-09'), 'cpf ***');
      expect(LogMasker.maskText('cpf 12345678909'), 'cpf ***');
    });

    test('CNPJ com e sem pontuação', () {
      expect(LogMasker.maskText('12.345.678/0001-95'), '***');
      expect(LogMasker.maskText('12345678000195'), '***');
    });

    test('telefone', () {
      expect(LogMasker.maskText('ligar (65) 98171-9837'), 'ligar ***');
      expect(LogMasker.maskText('fone +55 65 98171-9837'), 'fone ***');
    });

    test('Bearer e JWT', () {
      expect(LogMasker.maskText('Authorization: Bearer abc.def-123'),
          'Authorization: ***');
      expect(
        LogMasker.maskText(
          'jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcDEF123456 fim',
        ),
        'jwt *** fim',
      );
    });

    test('número de cartão válido (Luhn)', () {
      expect(LogMasker.maskText('cartao 4111 1111 1111 1111'), 'cartao ***');
    });

    test('chave=valor sensível em texto', () {
      expect(LogMasker.maskText('password=abc123 e token: xyz'),
          'password=*** e token: ***');
      expect(LogMasker.maskText('{"senha":"minha"}'), '{"senha":"***"}');
    });

    test('código de ativação registrado como segredo', () {
      LogMasker.addSecret('ABCD-1234');
      expect(LogMasker.maskText('licença ABCD-1234 ok'), 'licença *** ok');
    });

    test('contexto: chaves sensíveis e valores aninhados', () {
      final r = LogMasker.maskContext({
        'api_key': 'IBYT-123',
        'code': 'X',
        'tela': 'home',
        'aninhado': {'password': '1', 'email': 'a@b.com', 'ok': 3},
        'lista': ['a@b.com', 'texto'],
      })!;
      expect(r['api_key'], '***');
      expect(r['code'], '***');
      expect(r['tela'], 'home');
      expect(r['aninhado'], {'password': '***', 'email': '***', 'ok': 3});
      expect(r['lista'], ['***', 'texto']);
    });
  });

  group('não mascara o que não é sensível', () {
    test('texto comum, versão, IP e duração', () {
      const t = 'Conectando a 192.168.0.10:23 em 350ms, versão 1.6.10';
      expect(LogMasker.maskText(t), t);
    });

    test('timestamp em milissegundos e número que falha no Luhn', () {
      expect(LogMasker.maskText('ts 1766319900123'), 'ts 1766319900123');
      expect(LogMasker.maskText('id 1234 5678 9012 3456'),
          'id 1234 5678 9012 3456');
    });

    test('contexto grande é truncado', () {
      final r = LogMasker.maskContext({'x': 'a' * 9000})!;
      expect(r['truncated'], isTrue);
    });
  });
}
