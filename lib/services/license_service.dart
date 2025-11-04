import 'package:flutter/foundation.dart';

class LicenseService {
  static final DateTime _expirationDate = DateTime(2025, 12, 31);

  /// Verifica se a licença está válida
  /// Retorna true se a data atual for anterior à data de expiração
  static bool isLicenseValid() {
    final now = DateTime.now();
    return now.isBefore(_expirationDate);
  }

  /// Retorna a data de expiração da licença
  static DateTime get expirationDate => _expirationDate;

  /// Retorna quantos dias restam até a expiração
  /// Valor negativo indica que já expirou
  static int getDaysUntilExpiration() {
    final now = DateTime.now();
    final difference = _expirationDate.difference(now);
    return difference.inDays;
  }

  /// Verifica se está próximo da expiração (7 dias)
  static bool isNearExpiration() {
    final daysUntilExpiration = getDaysUntilExpiration();
    return daysUntilExpiration <= 7 && daysUntilExpiration > 0;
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
      print('Expiration Date: $_expirationDate');
      print('Is Valid: ${isLicenseValid()}');
      print('Days Until Expiration: ${getDaysUntilExpiration()}');
      print('Is Near Expiration: ${isNearExpiration()}');
      print('======================');
    }
  }
}
