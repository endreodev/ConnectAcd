import 'package:connectacd/screens/terminal_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/connection_provider.dart';
import '../services/battery_optimization_service.dart';
import '../services/connection_manager.dart';
import '../services/license_service.dart';
import '../widgets/download_log.dart';
import '../utils/action_guard.dart';
import '../models/telnet_connection.dart';
import '../widgets/active_connections_dialog.dart';
import 'add_connection_screen.dart';
import 'about_screen.dart';
import 'license_activation_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Evita empilhar telas com toques repetidos (issue #8).
  final ActionGuard _navigationGuard = ActionGuard();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ConnectionProvider>().loadConnections();
      _showRenewalWarningIfNeeded();
      BatteryOptimizationService.askIfNeeded();
    });
  }

  /// Aviso discreto de renovação da licença, exibido uma única vez por
  /// abertura do app quando faltam [LicenseService.renewalWarningDays] dias
  /// ou menos para o vencimento. Não bloqueia o uso do app.
  void _showRenewalWarningIfNeeded() {
    if (!mounted || !LicenseService.isNearExpiration()) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.schedule, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                LicenseService.renewalWarningMessage,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.orange.shade800,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Detalhes',
          textColor: Colors.white,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const AboutScreen()),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conexões Configuradas'),
        actions: [
          Consumer<ConnectionManager>(
            builder: (context, connectionManager, child) {
              final hasActiveConnections =
                  connectionManager.hasActiveConnections;
              final activeCount = connectionManager.activeConnections.length;

              return Stack(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.wifi,
                      color: hasActiveConnections
                          ? const Color(
                              0xFFFFDE00,
                            ) // Amarelo John Deere para conexões ativas
                          : Colors.white70,
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const ActiveConnectionsDialog(),
                      );
                    },
                    tooltip: hasActiveConnections
                        ? 'Conexões Ativas ($activeCount)'
                        : 'Nenhuma conexão ativa',
                  ),
                  if (hasActiveConnections)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '$activeCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (value) {
              if (value == 'about') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AboutScreen()),
                );
              } else if (value == 'log') {
                downloadDeviceLog(context);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'about',
                child: Row(
                  children: [
                    Icon(Icons.info_outline),
                    SizedBox(width: 8),
                    Text('Sobre o App'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'log',
                child: Row(
                  children: [
                    Icon(Icons.download),
                    SizedBox(width: 8),
                    Text('Baixar log do aparelho'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Consumer<ConnectionProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.connections.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cloud_off, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'No Telnet connections yet',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Tap the + button to add a connection',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            itemCount: provider.connections.length,
            itemBuilder: (context, index) {
              final connection = provider.connections[index];
              return ConnectionCard(
                connection: connection,
                onTap: () => _connectToServer(connection),
                onEdit: () => _editConnection(connection),
                onDelete: () => _deleteConnection(connection),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addConnection,
        tooltip: 'Adicionar Conexão',
        splashColor: Colors.transparent,
        highlightElevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        disabledElevation: 0,
        child: Icon(Icons.add),
      ),
    );
  }

  void _addConnection() {
    _navigationGuard.run(() async {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AddConnectionScreen()),
      );
    });
  }

  void _editConnection(TelnetConnection connection) {
    _navigationGuard.run(() async {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AddConnectionScreen(connection: connection),
        ),
      );
    });
  }

  /// Confere a licença antes de conectar. Se o aparelho não tiver licença
  /// válida, tenta atualizar pelo servidor e, não conseguindo, abre a tela
  /// de ativação. Retorna true quando a conexão pode seguir.
  Future<bool> _ensureLicensed() async {
    if (LicenseService.isLicenseValid()) return true;

    // Só há o que consultar se já existe um código salvo.
    if (LicenseService.activationCode.isNotEmpty) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
      await LicenseService.syncValidity();
      if (!mounted) return false;
      Navigator.of(context).pop();
      if (LicenseService.isLicenseValid()) return true;
    }

    final activated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const LicenseActivationScreen()),
    );
    return activated == true && LicenseService.isLicenseValid();
  }

  Future<void> _connectToServer(TelnetConnection connection) {
    return _navigationGuard.run(() async {
      if (!await _ensureLicensed() || !mounted) return;

      context.read<ConnectionProvider>().updateLastConnected(connection.id);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TerminalScreen(connection: connection),
        ),
      );
    });
  }

  void _deleteConnection(TelnetConnection connection) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Connection'),
        content: Text('Are you sure you want to delete "${connection.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
            ),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<ConnectionProvider>().deleteConnection(
                connection.id,
              );
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class ConnectionCard extends StatelessWidget {
  final TelnetConnection connection;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const ConnectionCard({
    super.key,
    required this.connection,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(8.0),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green,
          child: Icon(Icons.terminal, color: Colors.white),
        ),
        title: Text(
          connection.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'TELNET',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    connection.username != null &&
                            connection.username!.isNotEmpty
                        ? '${connection.username}@${connection.host}:${connection.port}'
                        : '${connection.host}:${connection.port}',
                  ),
                ),
              ],
            ),
            if (connection.lastConnected != null)
              Text(
                'Last connected: ${_formatDate(connection.lastConnected!)}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
          ],
        ),
        trailing: PopupMenuButton(
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [Icon(Icons.edit), SizedBox(width: 8), Text('Edit')],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete),
                  SizedBox(width: 8),
                  Text('Delete'),
                ],
              ),
            ),
          ],
          onSelected: (value) {
            switch (value) {
              case 'edit':
                onEdit();
                break;
              case 'delete':
                onDelete();
                break;
            }
          },
        ),
        onTap: onTap,
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
    } else {
      return 'Just now';
    }
  }
}
