import 'package:flutter/foundation.dart';

class LicenseService {
  /// Verifica se a licença está válida
  /// Sempre retorna true (sem validação de expiração)
  static bool isLicenseValid() {
    return true;
  }

  /// Retorna a data de expiração da licença
  /// Retorna uma data muito distante no futuro
  static DateTime get expirationDate => DateTime(2099, 12, 31);

  /// Retorna quantos dias restam até a expiração
  /// Sempre retorna um valor alto
  static int getDaysUntilExpiration() {
    final now = DateTime.now();
    final difference = expirationDate.difference(now);
    return difference.inDays;
  }

  /// Verifica se está próximo da expiração (7 dias)
  /// Sempre retorna false (nunca próximo da expiração)
  static bool isNearExpiration() {
    return false;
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
