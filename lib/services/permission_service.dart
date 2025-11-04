import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Serviço para gerenciar permissões do aplicativo
class PermissionService {
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();

  /// Lista de permissões necessárias para o funcionamento do app
  final List<Permission> _requiredPermissions = [
    Permission.camera,
    Permission.storage,
    Permission.location,
  ];

  /// Verifica se todas as permissões necessárias foram concedidas
  Future<bool> checkAllPermissions() async {
    for (var permission in _requiredPermissions) {
      final status = await permission.status;
      if (!status.isGranted) {
        return false;
      }
    }
    return true;
  }

  /// Solicita todas as permissões necessárias
  Future<Map<Permission, PermissionStatus>> requestAllPermissions() async {
    final Map<Permission, PermissionStatus> results = {};

    for (var permission in _requiredPermissions) {
      final status = await permission.request();
      results[permission] = status;
    }

    return results;
  }

  /// Verifica e solicita permissões se necessário
  Future<bool> ensurePermissions(BuildContext context) async {
    final allGranted = await checkAllPermissions();

    if (!allGranted && context.mounted) {
      // Mostra diálogo explicativo
      final shouldRequest =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Permissões Necessárias'),
              content: const Text(
                'Este aplicativo precisa das seguintes permissões para funcionar corretamente:\n\n'
                '• Câmera: Para leitura de códigos de barras\n'
                '• Armazenamento: Para salvar configurações e logs\n'
                '• Localização: Para funcionalidades avançadas\n\n'
                'Deseja conceder essas permissões?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Depois'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Conceder'),
                ),
              ],
            ),
          ) ??
          false;

      if (shouldRequest) {
        final results = await requestAllPermissions();
        final allGrantedNow = results.values.every(
          (status) => status.isGranted,
        );

        if (!allGrantedNow) {
          // Mostra diálogo com resultado
          if (context.mounted) {
            await showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Permissões Parciais'),
                content: Text(
                  'Algumas permissões não foram concedidas. '
                  'O aplicativo pode ter funcionalidades limitadas.\n\n'
                  'Permissões negadas: ${results.entries.where((e) => !e.value.isGranted).map((e) => _getPermissionName(e.key)).join(', ')}',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('OK'),
                  ),
                  TextButton(
                    onPressed: () async {
                      await openAppSettings();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    child: const Text('Configurações'),
                  ),
                ],
              ),
            );
          }
        }

        return allGrantedNow;
      }
    }

    return allGranted;
  }

  /// Abre as configurações do aplicativo
  Future<void> openAppSettings() async {
    await openAppSettings();
  }

  /// Retorna o nome legível de uma permissão
  String _getPermissionName(Permission permission) {
    switch (permission) {
      case Permission.camera:
        return 'Câmera';
      case Permission.storage:
        return 'Armazenamento';
      case Permission.location:
        return 'Localização';
      default:
        return permission.toString();
    }
  }

  /// Verifica status de uma permissão específica
  Future<PermissionStatus> checkPermission(Permission permission) async {
    return await permission.status;
  }

  /// Solicita uma permissão específica
  Future<PermissionStatus> requestPermission(Permission permission) async {
    return await permission.request();
  }
}
