import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/license_service.dart';
import '../widgets/download_log.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  /// Política de privacidade publicada no site (mesma URL do Google Play
  /// Console). Usada também para os Termos de Uso.
  static const String privacyPolicyUrl =
      'https://ibyt.com.br/connectacd/privacy_policy.html';

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  static const String _ibytWebsite = 'https://ibyt.com.br/';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sobre o App')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Logo e nome do app
            Center(
              child: Column(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: const Color(0xFF367C2B), // Verde John Deere
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.terminal,
                      size: 60,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Connect Acd',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Cliente Telnet moderno para conexões de terminal',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Informações da versão
            _buildInfoCard(
              title: 'Informações do App',
              children: [
                _buildInfoRow('Versão', '1.5.0 (Build 4)'),
                _buildInfoRow('Desenvolvedor', LicenseService.companyName),
                _buildInfoRow('Data de Lançamento', 'Outubro 2024'),
                _buildInfoRow('Plataforma', 'Android'),
              ],
            ),
            const SizedBox(height: 16),

            // Diagnóstico
            _buildInfoCard(
              title: 'Diagnóstico',
              children: [
                const Text(
                  'Salva o log do aparelho na pasta Downloads para enviar ao '
                  'suporte. Depois de salvar, o log do aparelho é apagado.',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => downloadDeviceLog(context),
                    icon: const Icon(Icons.download),
                    label: const Text('Baixar log do aparelho'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Informações de licença
            _buildInfoCard(
              title: 'Licença',
              children: [
                _buildInfoRow(
                  'Status',
                  LicenseService.statusLabel,
                  valueColor: LicenseService.isLicenseValid()
                      ? Colors.green
                      : Colors.red,
                ),
                _buildInfoRow('Validade', LicenseService.validityPeriod),
                _buildContactRow(
                  icon: Icons.vpn_key,
                  label: 'Código de ativação',
                  value: LicenseService.activationCode.isEmpty
                      ? 'Informar código'
                      : LicenseService.activationCode,
                  onTap: _showActivationCodeDialog,
                ),
                if (LicenseService.isNearExpiration())
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      border: Border.all(color: Colors.orange.shade200),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning, color: Colors.orange.shade600),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Licença expira em ${LicenseService.getDaysUntilExpiration()} dias',
                            style: TextStyle(color: Colors.orange.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Contato
            _buildInfoCard(
              title: 'Contato',
              children: [
                _buildContactRow(
                  icon: Icons.email,
                  label: 'Email',
                  value: LicenseService.developerContact,
                  onTap: () => _showContactDialog(
                    'Email de Contato',
                    LicenseService.developerContact,
                    'mailto:${LicenseService.developerContact}',
                  ),
                ),
                _buildContactRow(
                  icon: Icons.phone,
                  label: 'Telefone',
                  value: LicenseService.developerPhone,
                  onTap: () => _showContactDialog(
                    'Telefone de Contato',
                    LicenseService.developerPhone,
                    'tel:${LicenseService.developerPhone}',
                  ),
                ),
                _buildContactRow(
                  icon: Icons.web,
                  label: 'Website',
                  value: _ibytWebsite,
                  onTap: () => _openWebsite(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Políticas
            _buildInfoCard(
              title: 'Políticas e Termos',
              children: [
                _buildContactRow(
                  icon: Icons.privacy_tip,
                  label: 'Política de Privacidade',
                  value: 'Ver política completa',
                  onTap: () => _showContactDialog(
                    'Política de Privacidade',
                    AboutScreen.privacyPolicyUrl,
                    AboutScreen.privacyPolicyUrl,
                  ),
                ),
                _buildContactRow(
                  icon: Icons.description,
                  label: 'Termos de Uso',
                  value: 'Ver termos completos',
                  onTap: () => _showContactDialog(
                    'Termos de Uso',
                    AboutScreen.privacyPolicyUrl,
                    AboutScreen.privacyPolicyUrl,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Recursos do app
            _buildInfoCard(
              title: 'Recursos',
              children: [
                _buildFeatureRow('Terminal Telnet moderno'),
                _buildFeatureRow('Conexões múltiplas simultâneas'),
                _buildFeatureRow('Teclado virtual customizado'),
                _buildFeatureRow('Suporte a códigos de barras'),
                _buildFeatureRow('Gestão de conexões'),
                _buildFeatureRow('Interface intuitiva'),
              ],
            ),
            const SizedBox(height: 24),

            // Copyright
            Center(
              child: Column(
                children: [
                  Text(
                    '© 2024 ${LicenseService.companyName}',
                    style: const TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Todos os direitos reservados',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontWeight: valueColor != null ? FontWeight.w500 : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: const Color(0xFF367C2B),
            ), // Verde John Deere
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      color: Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Color(0xFF367C2B), // Verde John Deere
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureRow(String feature) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            Icons.check_circle,
            size: 16,
            color: const Color(0xFF367C2B),
          ), // Verde John Deere
          const SizedBox(width: 8),
          Expanded(
            child: Text(feature, style: const TextStyle(color: Colors.black87)),
          ),
        ],
      ),
    );
  }

  /// Abre o site da IBYT no navegador do dispositivo.
  /// Se nenhum navegador estiver disponível (comum em coletores),
  /// cai no diálogo de cópia para o usuário anotar o endereço.
  Future<void> _openWebsite() async {
    try {
      final opened = await launchUrl(
        Uri.parse(_ibytWebsite),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (_) {
      // Ignorado: tratado pelo fallback abaixo.
    }

    if (mounted) {
      _showContactDialog('Website', _ibytWebsite, _ibytWebsite);
    }
  }

  /// Pede o código de ativação e valida no servidor de licenças.
  /// Ao validar, a vigência exibida nesta tela é atualizada.
  Future<void> _showActivationCodeDialog() async {
    final result = await showDialog<LicenseSyncResult>(
      context: context,
      builder: (context) => const _ActivationCodeDialog(),
    );
    if (result == null || !mounted) return;

    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: Theme.of(context).primaryColor,
      ),
    );
  }

  void _showContactDialog(String title, String content, String copyValue) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(content, style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 16),
              const Text(
                'Toque em "Copiar" para copiar a informação para área de transferência.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fechar'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: copyValue));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '$title copiado para área de transferência!',
                      ),
                      backgroundColor: Theme.of(context).primaryColor,
                    ),
                  );
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copiar'),
            ),
          ],
        );
      },
    );
  }
}

/// Diálogo que recebe o código de ativação e consulta o servidor de licenças
class _ActivationCodeDialog extends StatefulWidget {
  const _ActivationCodeDialog();

  @override
  State<_ActivationCodeDialog> createState() => _ActivationCodeDialogState();
}

class _ActivationCodeDialogState extends State<_ActivationCodeDialog> {
  final TextEditingController _controller = TextEditingController(
    text: LicenseService.activationCode,
  );
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _validate() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final result = await LicenseService.activate(_controller.text);
    if (!mounted) return;

    if (result.ok) {
      Navigator.of(context).pop(result);
    } else {
      setState(() {
        _loading = false;
        _error = result.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Código de ativação'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Informe o código fornecido pela IBYT para atualizar a vigência da licença.',
            style: TextStyle(fontSize: 14, color: Colors.black54),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            enabled: !_loading,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: 'XXXX-XXXX',
              border: const OutlineInputBorder(),
              errorText: _error,
              errorMaxLines: 3,
            ),
            onSubmitted: (_) => _validate(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _loading ? null : _validate,
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Validar'),
        ),
      ],
    );
  }
}
