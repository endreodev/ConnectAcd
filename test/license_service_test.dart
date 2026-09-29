import 'dart:convert';

import 'package:connectacd/services/license_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late int requests;
  late Map<String, dynamic> lastBody;

  /// Servidor falso que responde sempre com [body]
  void serverReturns(Map<String, dynamic> body, {int status = 200}) {
    LicenseService.httpClient = MockClient((request) async {
      requests++;
      lastBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
  }

  Map<String, dynamic> license({
    String status = 'valid',
    bool licensed = true,
    String? expiresAt = '2028-02-10',
  }) => {
    'ok': licensed,
    'licensed': licensed,
    'status': status,
    'app': 'Connect Acd',
    'client': 'Empresa Demo Ltda',
    'cnpj': '11222333000181',
    'code': 'DEMO-0001',
    'contracted_at': '2026-02-10',
    'expires_at': expiresAt,
    'message': 'Licença ativa.',
  };

  /// Aparelho já ativado, com vigência de 10/02/2026 a 10/02/2027
  void deviceActivated() {
    SharedPreferences.setMockInitialValues({
      'license_code': 'DEMO-0001',
      'license_start_date': '2026-02-10',
      'license_expiration_date': '2027-02-10',
      'license_no_expiry': false,
      'license_server_licensed': true,
      'license_server_status': 'valid',
    });
  }

  setUp(() {
    LicenseService.resetForTesting();
    deviceActivated();
    requests = 0;
    lastBody = {};
  });

  tearDown(LicenseService.resetForTesting);

  group('bloqueio', () {
    test('sem ativação a licença não é válida', () async {
      SharedPreferences.setMockInitialValues({});
      LicenseService.clock = () => DateTime(2026, 9, 27);
      serverReturns(license());

      await LicenseService.syncValidity();

      expect(requests, 0);
      expect(LicenseService.isLicenseValid(), isFalse);
      expect(LicenseService.statusLabel, 'Não ativada');
      expect(LicenseService.validityPeriod, 'Não ativada');
    });

    test('ativada e dentro da vigência é válida', () async {
      LicenseService.clock = () => DateTime(2026, 9, 27);

      await LicenseService.syncValidity();

      expect(LicenseService.isLicenseValid(), isTrue);
      expect(LicenseService.statusLabel, 'Válida');
      expect(LicenseService.validityPeriod, '10/02/2026 a 10/02/2027');
    });

    test('no último dia de vigência ainda é válida', () async {
      LicenseService.clock = () => DateTime(2027, 2, 10, 23, 59);
      serverReturns(license(expiresAt: '2027-02-10'));

      await LicenseService.syncValidity();

      expect(LicenseService.isLicenseValid(), isTrue);
    });

    test('vencida e sem conexão fica bloqueada', () async {
      LicenseService.clock = () => DateTime(2027, 2, 11);
      LicenseService.httpClient = MockClient(
        (request) async => throw http.ClientException('sem rede'),
      );

      await LicenseService.syncValidity();

      expect(LicenseService.isLicenseValid(), isFalse);
      expect(LicenseService.statusLabel, 'Expirada');
    });

    test('vencida e renovada no servidor volta a ser válida', () async {
      LicenseService.clock = () => DateTime(2027, 3, 1);
      serverReturns(license(expiresAt: '2028-02-10'));

      final result = await LicenseService.syncValidity();

      expect(requests, 1);
      expect(result.changed, isTrue);
      expect(LicenseService.isLicenseValid(), isTrue);
      expect(LicenseService.expirationDate, DateTime(2028, 2, 10));
    });

    test('suspensa no servidor bloqueia e fica salva', () async {
      LicenseService.clock = () => DateTime(2027, 2, 5);
      serverReturns(
        license(status: 'suspended', licensed: false, expiresAt: '2027-02-10'),
      );
      await LicenseService.syncValidity();

      expect(LicenseService.isLicenseValid(), isFalse);
      expect(LicenseService.statusLabel, 'Suspensa');

      // Nova abertura do app, sem conexão: continua bloqueada.
      LicenseService.resetForTesting();
      LicenseService.clock = () => DateTime(2027, 2, 6);
      LicenseService.httpClient = MockClient(
        (request) async => throw http.ClientException('sem rede'),
      );
      await LicenseService.syncValidity();

      expect(LicenseService.isLicenseValid(), isFalse);
      expect(LicenseService.statusLabel, 'Suspensa');
    });

    test('código regenerado no admin bloqueia na janela', () async {
      LicenseService.clock = () => DateTime(2027, 2, 5);
      serverReturns({
        'ok': false,
        'licensed': false,
        'status': 'invalid_code',
        'app': 'Connect Acd',
        'code': 'DEMO-0001',
        'message': 'Código de ativação inválido.',
      }, status: 404);

      final result = await LicenseService.syncValidity();

      expect(result.message, 'Código de ativação inválido.');
      expect(LicenseService.isLicenseValid(), isFalse);
      expect(LicenseService.statusLabel, 'Inválida');
    });

    test('aparelho pendente bloqueia sem alterar a vigência', () async {
      LicenseService.clock = () => DateTime(2027, 2, 5);
      serverReturns({
        'ok': false,
        'licensed': false,
        'status': 'pending',
        'client': 'Empresa Demo Ltda',
        'code': 'DEMO-0001',
        'device_status': 'pending',
        'message': 'Aparelho aguardando aprovação.',
      });

      final result = await LicenseService.syncValidity();

      expect(result.changed, isFalse);
      expect(result.message, 'Aparelho aguardando aprovação.');
      expect(LicenseService.isLicenseValid(), isFalse);
      expect(LicenseService.statusLabel, 'Aparelho aguardando aprovação');
      expect(LicenseService.expirationDate, DateTime(2027, 2, 10));
    });
  });

  group('janela de 10 dias', () {
    test('fora da janela não consulta o servidor', () async {
      // Vence em 10/02/2027: faltam 11 dias.
      LicenseService.clock = () => DateTime(2027, 1, 30, 15);
      serverReturns(license());

      final result = await LicenseService.syncValidity();

      expect(requests, 0);
      expect(result.changed, isFalse);
      expect(LicenseService.expirationDate, DateTime(2027, 2, 10));
    });

    test('faltando 10 dias consulta e estende a vigência', () async {
      LicenseService.clock = () => DateTime(2027, 1, 31, 15);
      serverReturns(license(expiresAt: '2028-02-10'));

      final result = await LicenseService.syncValidity();

      expect(requests, 1);
      expect(lastBody['api_key'], 'IBYT-54D215E15699A14D463A96E4');
      expect(lastBody['code'], 'DEMO-0001');
      expect(lastBody['device_uid'], isNotEmpty);
      expect(result.changed, isTrue);
      expect(LicenseService.expirationDate, DateTime(2028, 2, 10));
      expect(LicenseService.validityPeriod, '10/02/2026 a 10/02/2028');
    });

    test('vigência estendida fica salva e encerra as consultas', () async {
      LicenseService.clock = () => DateTime(2027, 2, 5);
      serverReturns(license(expiresAt: '2028-02-10'));
      await LicenseService.syncValidity();

      // Simula nova abertura do app: memória limpa, preferências mantidas.
      final client = LicenseService.httpClient;
      LicenseService.resetForTesting();
      LicenseService.httpClient = client;
      LicenseService.clock = () => DateTime(2027, 2, 6);
      await LicenseService.syncValidity();

      expect(requests, 1);
      expect(LicenseService.isLicenseValid(), isTrue);
      expect(LicenseService.expirationDate, DateTime(2028, 2, 10));
      expect(LicenseService.isNearExpiration(), isFalse);
    });

    test('sem conexão na janela mantém a licença válida', () async {
      LicenseService.clock = () => DateTime(2027, 2, 5);
      LicenseService.httpClient = MockClient(
        (request) async => throw http.ClientException('sem rede'),
      );

      final result = await LicenseService.syncValidity();

      expect(result.ok, isFalse);
      expect(LicenseService.isLicenseValid(), isTrue);
      expect(LicenseService.expirationDate, DateTime(2027, 2, 10));
    });

    test('erro 500 do servidor não derruba a licença', () async {
      LicenseService.clock = () => DateTime(2027, 2, 5);
      serverReturns({
        'ok': false,
        'licensed': false,
        'error': 'db down',
      }, status: 500);

      final result = await LicenseService.syncValidity();

      expect(result.ok, isFalse);
      expect(LicenseService.isLicenseValid(), isTrue);
    });

    test('licença sem vencimento desliga aviso e consultas', () async {
      LicenseService.clock = () => DateTime(2027, 2, 5);
      serverReturns(license(status: 'no_expiry', expiresAt: null));

      final result = await LicenseService.syncValidity();

      expect(result.changed, isTrue);
      expect(LicenseService.isLicenseValid(), isTrue);
      expect(LicenseService.expirationDate, isNull);
      expect(LicenseService.isNearExpiration(), isFalse);
      expect(LicenseService.needsServerCheck, isFalse);
    });
  });

  group('ativação', () {
    test('ativar normaliza o código e libera o app', () async {
      SharedPreferences.setMockInitialValues({});
      LicenseService.clock = () => DateTime(2026, 6, 1);
      serverReturns(license(expiresAt: '2027-06-01'));

      final result = await LicenseService.activate(' demo0001 ');

      expect(requests, 1);
      expect(lastBody['code'], 'DEMO-0001');
      expect(result.ok, isTrue);
      expect(LicenseService.activationCode, 'DEMO-0001');
      expect(LicenseService.isLicenseValid(), isTrue);
      expect(LicenseService.expirationDate, DateTime(2027, 6, 1));
    });

    test('código errado não derruba a licença já salva', () async {
      LicenseService.clock = () => DateTime(2026, 6, 1);
      serverReturns({
        'ok': false,
        'licensed': false,
        'status': 'invalid_code',
        'app': 'Connect Acd',
        'code': 'XXXX-9999',
        'message': 'Código de ativação inválido.',
      }, status: 404);

      final result = await LicenseService.activate('XXXX-9999');

      expect(result.ok, isFalse);
      expect(result.message, 'Código de ativação inválido.');
      expect(LicenseService.activationCode, 'DEMO-0001');
      expect(LicenseService.isLicenseValid(), isTrue);
    });

    test('ativar licença vencida mantém o bloqueio', () async {
      SharedPreferences.setMockInitialValues({});
      LicenseService.clock = () => DateTime(2027, 3, 1);
      serverReturns(
        license(status: 'expired', licensed: false, expiresAt: '2027-02-10')
          ..['message'] = 'Licença expirada.',
      );

      final result = await LicenseService.activate('DEMO-0001');

      expect(result.message, 'Licença expirada.');
      expect(LicenseService.isLicenseValid(), isFalse);
      expect(LicenseService.statusLabel, 'Expirada');
    });
  });
}
