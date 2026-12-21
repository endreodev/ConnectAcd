import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'app_log.dart';
import 'log_masker.dart';
import 'log_uploader.dart';

/// Resultado de uma consulta ao servidor de licenças
class LicenseSyncResult {
  /// O servidor respondeu e reconheceu a licença
  final bool ok;

  /// A vigência salva no aparelho foi alterada por esta consulta
  final bool changed;

  /// Texto pronto para exibir ao usuário
  final String message;

  const LicenseSyncResult({
    required this.ok,
    required this.changed,
    required this.message,
  });
}

class LicenseService {
  /// API Key deste app no servidor de licenças (Admin → Licenças → Apps).
  /// Fixa na build: não é configurável nem muda entre versões.
  static const String _apiKey = 'IBYT-54D215E15699A14D463A96E4';

  /// Código de ativação embutido na build (opcional). O código informado
  /// pelo usuário tem prioridade sobre este.
  static const String _builtInCode = String.fromEnvironment(
    'IBYT_LICENSE_CODE',
    defaultValue: '',
  );

  static final Uri _licenseUrl = Uri.parse(
    'https://ibyt.com.br/api/license.php',
  );
  static const Duration _requestTimeout = Duration(seconds: 6);

  /// Antecedência (em dias) com que o app passa a consultar o servidor para
  /// saber se a vigência foi renovada. Fora dessa janela não há consulta.
  static const int serverCheckDays = 10;

  static const String _keyCode = 'license_code';
  static const String _keyStartDate = 'license_start_date';
  static const String _keyExpirationDate = 'license_expiration_date';
  static const String _keyNoExpiry = 'license_no_expiry';
  static const String _keyLicensed = 'license_server_licensed';
  static const String _keyStatus = 'license_server_status';
  static const String _keyDeviceUid = 'license_device_uid';

  static DateTime? _startDate;
  static DateTime? _expirationDate;
  static bool _noExpiry = false;
  static String? _code;

  /// Última resposta do servidor para esta licença
  static bool _serverLicensed = false;
  static String _serverStatus = '';

  /// Chamado depois de cada validação com o servidor (usado pelo envio de
  /// logs para liberar ou travar o envio).
  static void Function(bool licensed)? onValidated;

  @visibleForTesting
  static http.Client? httpClient;

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @visibleForTesting
  static void resetForTesting() {
    _startDate = null;
    _expirationDate = null;
    _noExpiry = false;
    _code = null;
    _serverLicensed = false;
    _serverStatus = '';
    httpClient = null;
    clock = DateTime.now;
  }

  /// Código de ativação em uso (vazio se nenhum foi informado)
  static String get activationCode {
    final saved = _code ?? '';
    return saved.isNotEmpty ? saved : formatCode(_builtInCode);
  }

  /// Indica se o servidor já informou a vigência desta licença
  static bool get isActivated =>
      activationCode.isNotEmpty && (_noExpiry || _expirationDate != null);

  /// Verifica se a licença está válida: ativada, liberada pelo servidor na
  /// última consulta e dentro da vigência. Usa só os dados salvos no aparelho.
  static bool isLicenseValid() {
    if (!isActivated || !_serverLicensed) return false;
    final days = getDaysUntilExpiration();
    return days == null || days >= 0;
  }

  /// Data de início da vigência da licença (null se não informada)
  static DateTime? get startDate => _startDate;

  /// Data de término da vigência (null se não ativada ou sem vencimento)
  static DateTime? get expirationDate => _noExpiry ? null : _expirationDate;

  /// Situação da licença para exibição
  static String get statusLabel {
    if (activationCode.isEmpty) return 'Não ativada';
    if (!_serverLicensed) {
      switch (_serverStatus) {
        case 'suspended':
          return 'Suspensa';
        case 'expired':
          return 'Expirada';
        case 'pending':
          return 'Aparelho aguardando aprovação';
        case 'blocked':
          return 'Aparelho bloqueado';
        case 'device_limit':
          return 'Limite de aparelhos atingido';
        case '':
          return 'Não ativada';
        default:
          return 'Inválida';
      }
    }
    if (!isActivated) return 'Não ativada';
    return isLicenseValid() ? 'Válida' : 'Expirada';
  }

  /// Vigência formatada para exibição (ex: "10/02/2026 a 10/02/2027")
  static String get validityPeriod {
    if (!isActivated) return 'Não ativada';
    final start = startDate;
    final expiration = expirationDate;
    if (expiration == null) {
      return start == null
          ? 'Sem vencimento'
          : '${formatDate(start)} (sem vencimento)';
    }
    return start == null
        ? 'até ${formatDate(expiration)}'
        : '${formatDate(start)} a ${formatDate(expiration)}';
  }

  /// Formata uma data no padrão dd/MM/yyyy
  static String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  /// Normaliza o código digitado: maiúsculas, sem espaços, hífen a cada 4
  static String formatCode(String code) {
    final raw = code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final parts = <String>[];
    for (var i = 0; i < raw.length; i += 4) {
      parts.add(raw.substring(i, i + 4 > raw.length ? raw.length : i + 4));
    }
    return parts.join('-');
  }

  /// Antecedência (em dias) com que o aviso de renovação começa a aparecer
  static const int renewalWarningDays = 30;

  /// Retorna quantos dias restam até a expiração (null se não há vencimento).
  /// Compara apenas as datas (ignora o horário), então no último dia
  /// de vigência o resultado é 0 e não -1.
  static int? getDaysUntilExpiration() {
    final expiration = expirationDate;
    if (expiration == null) return null;
    final now = clock();
    final today = DateTime(now.year, now.month, now.day);
    // Arredondamento para não errar por 1 dia em mudanças de fuso/horário.
    return (expiration.difference(today).inHours / 24).round();
  }

  /// Indica se a licença entra nos últimos [renewalWarningDays] dias de vigência.
  /// Retorna false depois de vencida — nesse caso o app já está bloqueado.
  static bool isNearExpiration() {
    if (!isLicenseValid()) return false;
    final days = getDaysUntilExpiration();
    return days != null && days >= 0 && days <= renewalWarningDays;
  }

  /// Indica se está na hora de consultar o servidor: a licença não está
  /// válida no aparelho, ou faltam [serverCheckDays] dias ou menos para vencer.
  static bool get needsServerCheck {
    if (!isLicenseValid()) return true;
    final days = getDaysUntilExpiration();
    return days != null && days <= serverCheckDays;
  }

  /// Texto do aviso de renovação exibido ao abrir o app
  static String get renewalWarningMessage {
    final days = getDaysUntilExpiration();
    final expiration = expirationDate;
    if (days == null || expiration == null) return '';
    if (days == 0) {
      return 'Sua licença vence hoje. Contate a IBYT para renovar.';
    }
    if (days == 1) {
      return 'Sua licença vence amanhã. Contate a IBYT para renovar.';
    }
    return 'Sua licença vence em $days dias (${formatDate(expiration)}). '
        'Contate a IBYT para renovar.';
  }

  /// Carrega do aparelho o código e a vigência salvos. Nunca lança.
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _code = prefs.getString(_keyCode);
      _startDate = _parseDate(prefs.getString(_keyStartDate));
      _expirationDate = _parseDate(prefs.getString(_keyExpirationDate));
      _noExpiry = prefs.getBool(_keyNoExpiry) ?? false;
      _serverLicensed = prefs.getBool(_keyLicensed) ?? false;
      _serverStatus = prefs.getString(_keyStatus) ?? '';
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar licença salva: $e');
    }
  }

  /// Carrega a licença salva e consulta o servidor somente se ela não estiver
  /// válida ou se estiver na janela de [serverCheckDays] dias antes do
  /// vencimento. Nunca lança.
  static Future<LicenseSyncResult> syncValidity() async {
    await load();
    if (!needsServerCheck) {
      onValidated?.call(isLicenseValid());
      return const LicenseSyncResult(
        ok: true,
        changed: false,
        message: 'Vigência em dia.',
      );
    }
    return _checkServer(activationCode, activating: false);
  }

  /// Dados do aparelho para a API de logs. Só existem depois que o servidor
  /// reconheceu o código de ativação ao menos uma vez e o device_uid foi
  /// gerado; antes disso devolve null (nada é enviado). Nunca lança.
  static Future<LogCredentials?> logCredentials() async {
    try {
      await load();
      final code = _code ?? '';
      if (code.isEmpty) return null;
      final prefs = await SharedPreferences.getInstance();
      final uid = prefs.getString(_keyDeviceUid) ?? '';
      if (uid.isEmpty) return null;
      LogMasker.addSecret(code);
      return LogCredentials(apiKey: _apiKey, code: code, deviceUid: uid);
    } catch (_) {
      return null;
    }
  }

  /// Consulta o servidor agora, mesmo com a vigência em dia. Isso também
  /// cadastra o aparelho no painel. Nunca lança.
  static Future<LicenseSyncResult> revalidate() async {
    await load();
    return _checkServer(activationCode, activating: false);
  }

  /// Valida no servidor o código informado pelo usuário e, se a licença for
  /// encontrada, salva o código e a vigência. Nunca lança.
  static Future<LicenseSyncResult> activate(String code) async {
    await load();
    return _checkServer(formatCode(code), activating: true);
  }

  static Future<LicenseSyncResult> _checkServer(
    String code, {
    required bool activating,
  }) async {
    if (code.isEmpty) {
      return const LicenseSyncResult(
        ok: false,
        changed: false,
        message: 'Informe o código de ativação.',
      );
    }

    final client = httpClient ?? http.Client();
    final timer = Stopwatch()..start();
    try {
      final prefs = await SharedPreferences.getInstance();
      final response = await client
          .post(
            _licenseUrl,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'api_key': _apiKey,
              'code': code,
              'device_uid': await _deviceUid(prefs),
              'platform': kIsWeb ? 'Web' : defaultTargetPlatform.name,
            }),
          )
          .timeout(_requestTimeout);

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      // Falha do servidor não é "sem licença": mantém o que está salvo.
      if (response.statusCode >= 500 ||
          data is! Map<String, dynamic> ||
          data['licensed'] is! bool) {
        return const LicenseSyncResult(
          ok: false,
          changed: false,
          message: 'Resposta inválida do servidor de licenças.',
        );
      }

      final message = (data['message'] ?? '').toString();
      final status = (data['status'] ?? '').toString();
      AppLog.i(
        LogTag.licenca,
        'Consulta de licença',
        context: {
          'rota': 'license.php',
          'http': response.statusCode,
          'status': status,
          'licenciado': data['licensed'],
          'duracao_ms': timer.elapsedMilliseconds,
        },
      );
      // "client" só vem quando o servidor encontrou a licença deste código.
      if (data['client'] == null) {
        // Código digitado errado não derruba a licença que já está salva.
        if (!activating) await _saveServerAnswer(prefs, false, status);
        onValidated?.call(isLicenseValid());
        return LicenseSyncResult(ok: false, changed: false, message: message);
      }

      _code = code;
      LogMasker.addSecret(code);
      await prefs.setString(_keyCode, code);
      await _saveServerAnswer(prefs, data['licensed'] == true, status);
      final changed = await _applyServerValidity(prefs, data);
      onValidated?.call(isLicenseValid());
      return LicenseSyncResult(
        ok: true,
        changed: changed,
        message: changed && isLicenseValid()
            ? 'Vigência atualizada: $validityPeriod'
            : message,
      );
    } catch (e) {
      debugPrint('⚠️ Erro ao consultar servidor de licenças: $e');
      AppLog.w(
        LogTag.licenca,
        'Falha ao consultar o servidor de licenças',
        context: {
          'rota': 'license.php',
          'duracao_ms': timer.elapsedMilliseconds,
        },
        error: e,
      );
      return const LicenseSyncResult(
        ok: false,
        changed: false,
        message: 'Sem conexão com o servidor de licenças.',
      );
    } finally {
      if (httpClient == null) client.close();
    }
  }

  static Future<void> _saveServerAnswer(
    SharedPreferences prefs,
    bool licensed,
    String status,
  ) async {
    _serverLicensed = licensed;
    _serverStatus = status;
    await prefs.setBool(_keyLicensed, licensed);
    await prefs.setString(_keyStatus, status);
  }

  /// Grava a vigência informada pelo servidor. Retorna true se ela mudou.
  static Future<bool> _applyServerValidity(
    SharedPreferences prefs,
    Map<String, dynamic> data,
  ) async {
    final newStart = _parseDate(data['contracted_at']?.toString());
    final newExpiration = _parseDate(data['expires_at']?.toString());
    final noExpiry = data['status'] == 'no_expiry';
    // Respostas sem datas (ex.: aparelho pendente) não alteram a vigência.
    if (!noExpiry && newExpiration == null) return false;

    final oldStart = startDate;
    final oldExpiration = expirationDate;

    _noExpiry = noExpiry;
    await prefs.setBool(_keyNoExpiry, noExpiry);
    if (newStart != null) {
      _startDate = newStart;
      await prefs.setString(_keyStartDate, _toIsoDate(newStart));
    }
    if (newExpiration != null) {
      _expirationDate = newExpiration;
      await prefs.setString(_keyExpirationDate, _toIsoDate(newExpiration));
    }

    return oldStart != startDate || oldExpiration != expirationDate;
  }

  /// ID estável do aparelho, gerado uma vez e salvo localmente
  static Future<String> _deviceUid(SharedPreferences prefs) async {
    var uid = prefs.getString(_keyDeviceUid);
    if (uid == null || uid.isEmpty) {
      uid = const Uuid().v4();
      await prefs.setString(_keyDeviceUid, uid);
    }
    return uid;
  }

  static DateTime? _parseDate(String? value) {
    if (value == null || value.isEmpty) return null;
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static String _toIsoDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  /// Informações de contato do desenvolvedor
  static const String developerContact = 'endreo.dev@gmail.com';
  static const String developerPhone = '+55 (65) 98171-9837';
  static const String companyName = 'IBYT Software';

  /// Logs para debug
  static void logLicenseStatus() {
    if (kDebugMode) {
      print('=== LICENSE STATUS ===');
      print('Current Date: ${DateTime.now()}');
      print('Status: $statusLabel');
      print('Validity: $validityPeriod');
      print('Is Valid: ${isLicenseValid()}');
      print('Days Until Expiration: ${getDaysUntilExpiration()}');
      print('Is Near Expiration: ${isNearExpiration()}');
      print('Needs Server Check: $needsServerCheck');
      print('======================');
    }
  }
}
