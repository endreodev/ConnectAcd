import 'package:flutter/foundation.dart';

class LicenseService {
  /// Verifica se a licença está válida
  /// Sempre retorna true (sem validação de expiração)
  static bool isLicenseValid() {
    return true;
  }

  /// Data de início da vigência da licença
  static DateTime get startDate => DateTime(2026, 2, 10);

  /// Data de término da vigência da licença
  static DateTime get expirationDate => DateTime(2027, 2, 10);

  /// Vigência formatada para exibição (ex: "10/02/2026 a 10/02/2027")
  static String get validityPeriod =>
      '${formatDate(startDate)} a ${formatDate(expirationDate)}';

  /// Formata uma data no padrão dd/MM/yyyy
  static String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  /// Antecedência (em dias) com que o aviso de renovação começa a aparecer
  static const int renewalWarningDays = 30;

  /// Retorna quantos dias restam até a expiração.
  /// Compara apenas as datas (ignora o horário), então no último dia
  /// de vigência o resultado é 0 e não -1.
  static int getDaysUntilExpiration() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiration = DateTime(
      expirationDate.year,
      expirationDate.month,
      expirationDate.day,
    );
    // Arredondamento para não errar por 1 dia em mudanças de fuso/horário.
    return (expiration.difference(today).inHours / 24).round();
  }

  /// Indica se a licença entra nos últimos [renewalWarningDays] dias de vigência.
  /// Retorna false depois de vencida — o aviso é de renovação, não de bloqueio.
  static bool isNearExpiration() {
    final days = getDaysUntilExpiration();
    return days >= 0 && days <= renewalWarningDays;
  }

  /// Texto do aviso de renovação exibido ao abrir o app
  static String get renewalWarningMessage {
    final days = getDaysUntilExpiration();
    if (days == 0) return 'Sua licença vence hoje. Contate a IBYT para renovar.';
    if (days == 1) return 'Sua licença vence amanhã. Contate a IBYT para renovar.';
    return 'Sua licença vence em $days dias (${formatDate(expirationDate)}). '
        'Contate a IBYT para renovar.';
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
      print('Expiration Date: $expirationDate');
      print('Is Valid: ${isLicenseValid()}');
      print('Days Until Expiration: ${getDaysUntilExpiration()}');
      print('Is Near Expiration: ${isNearExpiration()}');
      print('======================');
    }
  }
}
