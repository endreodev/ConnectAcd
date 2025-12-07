import 'dart:async';
import 'package:flutter/material.dart';
import '../models/telnet_connection.dart';
import '../services/datawedge_test_service.dart';
import 'terminal_screen.dart';

/// Tela de validação do DataWedge antes de abrir o terminal
class DataWedgeValidationScreen extends StatefulWidget {
  final TelnetConnection connection;
  
  const DataWedgeValidationScreen({
    super.key,
    required this.connection,
  });

  @override
  State<DataWedgeValidationScreen> createState() => _DataWedgeValidationScreenState();
}

class _DataWedgeValidationScreenState extends State<DataWedgeValidationScreen> {
  final DataWedgeTestService _testService = DataWedgeTestService();
  
  bool _isChecking = true;
  bool _dataWedgeAvailable = false;
  String? _lastScannedCode;
  String? _errorMessage;
  Timer? _timeoutTimer;
  
  @override
  void initState() {
    super.initState();
    _checkDataWedge();
  }
  
  @override
  void dispose() {
    _testService.removeTestListener();
    _timeoutTimer?.cancel();
    super.dispose();
  }
  
  Future<void> _checkDataWedge() async {
    setState(() {
      _isChecking = true;
      _errorMessage = null;
    });
    
    // Verificar se DataWedge está disponível
    final available = await _testService.isDataWedgeAvailable();
    
    if (!mounted) return;
    
    setState(() {
      _dataWedgeAvailable = available;
      _isChecking = false;
      
      if (!available) {
        _errorMessage = 'DataWedge não detectado neste dispositivo.\n'
            'O app funcionará com teclado físico.';
      }
    });
    
    if (available) {
      // Configurar listener de teste
      _testService.setupTestListener((barcode) {
        if (mounted) {
          setState(() {
            _lastScannedCode = barcode;
          });
          
          // Auto-avançar para o terminal após scan bem-sucedido
          _timeoutTimer?.cancel();
          _timeoutTimer = Timer(const Duration(seconds: 2), () {
            if (mounted) {
              _goToTerminal();
            }
          });
        }
      });
      
      // Habilitar DataWedge
      await _testService.enableDataWedge();
    }
  }
  
  void _goToTerminal() {
    _testService.removeTestListener();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => TerminalScreen(connection: widget.connection),
      ),
    );
  }
  
  void _skipValidation() {
    _testService.removeTestListener();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => TerminalScreen(connection: widget.connection),
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Validação do Scanner'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // Ícone de status
            Icon(
              _isChecking
                  ? Icons.sync
                  : _dataWedgeAvailable
                      ? Icons.check_circle
                      : Icons.warning,
              size: 80,
              color: _isChecking
                  ? Colors.blue
                  : _dataWedgeAvailable
                      ? Colors.green
                      : Colors.orange,
            ),
            const SizedBox(height: 24),
            
            // Título
            Text(
              _isChecking
                  ? 'Verificando DataWedge...'
                  : _dataWedgeAvailable
                      ? 'DataWedge Detectado!'
                      : 'DataWedge Não Disponível',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            
            // Mensagem
            if (!_isChecking) ...[
              if (_dataWedgeAvailable) ...[
                const Text(
                  'Escaneie um código de barras para testar o scanner.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 24),
                
                // Indicador de teste
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        _lastScannedCode != null
                            ? Icons.qr_code_scanner
                            : Icons.qr_code_2,
                        size: 48,
                        color: _lastScannedCode != null
                            ? Colors.green
                            : Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _lastScannedCode ?? 'Aguardando leitura...',
                        style: TextStyle(
                          fontSize: _lastScannedCode != null ? 20 : 16,
                          fontWeight: _lastScannedCode != null
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: _lastScannedCode != null
                              ? Colors.green
                              : Colors.grey,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                
                if (_lastScannedCode != null) ...[
                  const SizedBox(height: 16),
                  const Text(
                    '✅ Scanner funcionando!\nAbrindo terminal...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ] else ...[
                Text(
                  _errorMessage ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ],
            
            const SizedBox(height: 32),
            
            // Botões
            if (!_isChecking) ...[
              ElevatedButton.icon(
                onPressed: _skipValidation,
                icon: const Icon(Icons.arrow_forward),
                label: Text(
                  _lastScannedCode != null
                      ? 'Ir para Terminal'
                      : 'Pular Validação',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: _lastScannedCode != null
                      ? Colors.green
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              
              if (!_dataWedgeAvailable)
                OutlinedButton.icon(
                  onPressed: _checkDataWedge,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar Novamente'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
            ] else
              const Center(child: CircularProgressIndicator()),
            
            const SizedBox(height: 24),
            
            // Informações adicionais
            if (!_isChecking) ...[
              const Divider(),
              const SizedBox(height: 12),
              Text(
                _dataWedgeAvailable
                    ? 'ℹ️ O scanner está configurado e pronto para uso.\n'
                      'Você pode pular esta validação se preferir.'
                    : 'ℹ️ Este dispositivo não possui DataWedge.\n'
                      'Você pode usar o teclado físico ou virtual.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    );
  }
}
