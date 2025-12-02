import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Serviço para gerenciar permissões do aplicativo
class PermissionService {
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();

  /// Lista de permissões necessárias para o funcionamento do app
  /// Atualizado para Android 13+ (API 33+)
  final List<Permission> _requiredPermissions = [
    // Camera não é mais necessária se não for usar escaneamento por câmera
    // Permission.camera,
    
    // Storage substituído por permissões granulares no Android 13+
    // As permissões de armazenamento são gerenciadas automaticamente pelo sistema
    // para Android 10+ através do Scoped Storage
    
    // Location removida se não for essencial
    // Permission.location,
  ];

  /// Verifica se todas as permissões necessárias foram concedidas
  Future<bool> checkAllPermissions() async {
    // Se não há permissões requeridas, retorna true
    if (_requiredPermissions.isEmpty) {
      return true;
    }
    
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
    // Se não há permissões para solicitar, retorna true
    if (_requiredPermissions.isEmpty) {
      return true;
    }
    
    final allGranted = await checkAllPermissions();

    if (!allGranted && context.mounted) {
      // Mostra diálogo explicativo
      final shouldRequest =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Permissões Necessárias'),
              content: const Text(
                'Este aplicativo não requer permissões especiais.\n\n'
                'As conexões Telnet funcionam apenas com acesso à Internet.\n'
                'O DataWedge (scanner Zebra) é gerenciado automaticamente.',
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
