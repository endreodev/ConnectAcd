import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/connection_manager.dart';

class ActiveConnectionsDialog extends StatelessWidget {
  const ActiveConnectionsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectionManager>(
      builder: (context, connectionManager, child) {
        final activeConnections = connectionManager.getActiveConnectionsInfo();

        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.wifi, color: Colors.green),
              const SizedBox(width: 8),
              const Text('Conexões Ativas'),
              const Spacer(),
              if (activeConnections.isNotEmpty)
                Chip(
                  label: Text('${activeConnections.length}'),
                  backgroundColor: Colors.green.shade100,
                ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: activeConnections.isEmpty
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.wifi_off, size: 48, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'Nenhuma conexão ativa',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'As conexões serão listadas aqui quando estiverem abertas.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: activeConnections.length,
                    itemBuilder: (context, index) {
                      final connection = activeConnections[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: connection['type'] == 'ssh'
                                ? Colors.blue.shade100
                                : Colors.orange.shade100,
                            child: Icon(
                              connection['type'] == 'ssh'
                                  ? Icons.terminal
                                  : Icons.router,
                              color: connection['type'] == 'ssh'
                                  ? Colors.blue
                                  : Colors.orange,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            connection['name'],
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${connection['host']}:${connection['port']}',
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: Colors.green,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${connection['type'].toString().toUpperCase()} Conectado',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.green,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () {
                              _disconnectConnection(
                                context,
                                connectionManager,
                                connection['id'],
                                connection['name'],
                              );
                            },
                            tooltip: 'Desconectar',
                          ),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            if (activeConnections.isNotEmpty)
              TextButton.icon(
                onPressed: () {
                  _disconnectAllConnections(context, connectionManager);
                },
                icon: const Icon(Icons.close_fullscreen, color: Colors.red),
                label: const Text(
                  'Desconectar Todas',
                  style: TextStyle(color: Colors.red),
                ),
                style: TextButton.styleFrom(
                  overlayColor: Colors.transparent,
                  foregroundColor: Colors.red,
                  splashFactory: NoSplash.splashFactory,
                ),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                overlayColor: Colors.transparent,
                splashFactory: NoSplash.splashFactory,
              ),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    );
  }

  void _disconnectConnection(
    BuildContext context,
    ConnectionManager connectionManager,
    String connectionId,
    String connectionName,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Desconexão'),
        content: Text('Desconectar "$connectionName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
            ),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              connectionManager.disconnectConnection(connectionId);
              Navigator.of(context).pop();
            },
            style: TextButton.styleFrom(
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
            ),
            child: const Text('Desconectar'),
          ),
        ],
      ),
    );
  }

  void _disconnectAllConnections(
    BuildContext context,
    ConnectionManager connectionManager,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Desconexão'),
        content: const Text(
          'Desconectar todas as conexões ativas?\n\nEsta ação encerrará todos os terminais abertos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),

            style: TextButton.styleFrom(
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
            ),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              connectionManager.disconnectAllConnections();
              Navigator.of(context).pop();
              Navigator.of(context).pop(); // Fechar o diálogo principal também
            },

            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
            ),
            child: const Text(
              'Desconectar Todas',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}
