import 'package:flutter/material.dart';
import '../services/app_log.dart';

/// Grava o log do aparelho em Downloads e apaga o log local em seguida,
/// para não acumular arquivos. Mostra o resultado numa mensagem.
Future<void> downloadDeviceLog(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    const SnackBar(content: Text('Gerando o log do aparelho...')),
  );
  final saved = await AppLog.downloadLocalLog();
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 6),
      content: Text(
        saved == null
            ? 'Não foi possível salvar o log. Tente novamente.'
            : 'Log salvo em $saved. O log do aparelho foi limpo.',
      ),
    ),
  );
}
