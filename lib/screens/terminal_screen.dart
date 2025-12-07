import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:xterm/xterm.dart';
import '../models/telnet_connection.dart';
import '../services/telnet_service.dart';
import '../services/connection_manager.dart';
import '../widgets/custom_keyboard.dart';

/// Tela de terminal para conexões Telnet
class TerminalScreen extends StatefulWidget {
  final TelnetConnection connection;
  const TerminalScreen({super.key, required this.connection});

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen>
    with WidgetsBindingObserver {
  late Terminal _terminal;
  TelnetService? _telnetService;
  bool _isConnecting = true;
  bool _isConnected = false;
  String? _error;
  late ConnectionManager _connectionManager;
  late FocusNode _focusNode;
  bool _showCustomKeyboard = true;
  Timer? _keyboardHideTimer;
  
  // Flag para controlar se a entrada vem do KeyboardListener
  bool _isProcessingKeyboardInput = false;

  // Flag para controlar se deve limpar o terminal ao retornar
  bool _shouldClearOnResume = false;

  // Configurações para detecção de códigos de barras
  static const int _barcodeTimeoutMs =
      300; // Aumentado para 300ms para melhor detecção
  static const int _quickInputThresholdMs =
      80; // Threshold mais sensível para detectar entrada rápida
  static const int _minBarcodeLength =
      3; // Comprimento mínimo para considerar como código de barras

  // Variáveis para captura do código de barras
  final StringBuffer _barcodeBuffer = StringBuffer();
  DateTime? _lastKeyPress;
  Timer? _barcodeTimer;

  static const MethodChannel _datawedgeChannel = MethodChannel(
    'com.symbol.datawedge.api',
  );

  @override
  void initState() {
    super.initState();

    // Adicionar observer para lifecycle
    WidgetsBinding.instance.addObserver(this);

    _terminal = Terminal(maxLines: 10000);
    _focusNode = FocusNode();

    // Adicionar listener para garantir foco
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && mounted) {
        // Tentar recuperar o foco se perdido
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_focusNode.hasFocus) {
            _focusNode.requestFocus();
            // debugPrint('[BARCODE] 🔄 Foco recuperado automaticamente');
          }
        });
      }
    });

    // Garantir que o teclado nativo nunca apareça
    _hideKeyboardForever();

    _telnetService = TelnetService();

    // Inicializar flutter_datawedge
    _initDatawedge();

    _connect();

    // Solicitar foco inicial após a primeira renderização com um pequeno atraso
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _focusNode.requestFocus();
          // debugPrint('[Terminal] Foco inicial solicitado com atraso.');
        }
      });
    });
  }

  void _initDatawedge() async {
    try {
      debugPrint('[DATAWEDGE] 🚀 Iniciando configuração...');
      
      // Try to send a simple command to DataWedge to test if it's available
      await _datawedgeChannel.invokeMethod('com.symbol.datawedge.api.ACTION', {
        'com.symbol.datawedge.api.GET_VERSION_INFO': '',
      });

      debugPrint('[DATAWEDGE] ✅ DataWedge disponível');

      // Set up method call handler for scan results
      _datawedgeChannel.setMethodCallHandler((call) async {
        debugPrint('[DATAWEDGE] 📞 Callback recebido: ${call.method}');
        debugPrint('[DATAWEDGE] 📦 Args: ${call.arguments}');
        
        if (call.method == 'onScanResult') {
          final String barcode = call.arguments['data'] ?? '';
          debugPrint('[DATAWEDGE] 🔍 Código: "$barcode"');
          _processScannedBarcode(barcode);
        } else {
          debugPrint('[DATAWEDGE] ⚠️ Método desconhecido: ${call.method}');
        }
      });

      // Try to enable DataWedge for this app
      await _enableDatawedgeForApp();
      
      debugPrint('[DATAWEDGE] ✅ Configuração completa');
    } catch (e) {
      debugPrint('[DATAWEDGE] ❌ Erro: $e');
    }
  }

  Future<void> _enableDatawedgeForApp() async {
    try {
      // Send command to enable DataWedge for this app
      await _datawedgeChannel.invokeMethod('com.symbol.datawedge.api.ACTION', {
        'com.symbol.datawedge.api.ENABLE_DATAWEDGE': 'true',
      });

      // Wait a bit then recreate the profile to ensure it's properly configured
      await Future.delayed(const Duration(milliseconds: 1000));

      await _datawedgeChannel.invokeMethod('com.symbol.datawedge.api.ACTION', {
        'RECREATE_PROFILE': true,
      });

      // Wait for profile creation
      await Future.delayed(const Duration(milliseconds: 2000));
    } catch (e) {
      // Error enabling DataWedge
    }
  }

  void _processScannedBarcode(String barcode) {
    debugPrint('[DATAWEDGE] 📥 Processando: "$barcode"');
    
    if (barcode.isNotEmpty) {
      // _terminal.write('\r\n[SCANNER] $barcode\r\n');
      _sendDirect(barcode);
      _sendDirect('\r');
      debugPrint('[DATAWEDGE] ✅ Enviado');
    } else {
      debugPrint('[DATAWEDGE] ⚠️ Código vazio');
      _terminal.write('\r\n[CÓDIGO VAZIO - VERIFICAR SCANNER]\r\n');
    }
  }

  void _hideKeyboardForever() {
    SystemChannels.textInput.invokeMethod('TextInput.hide');

    _keyboardHideTimer = Timer.periodic(const Duration(milliseconds: 100), (
      timer,
    ) {
      if (mounted) {
        SystemChannels.textInput.invokeMethod('TextInput.hide');
      }
    });
  }

  Future<void> _connect() async {
    setState(() {
      _isConnecting = true;
      _error = null;
    });

    try {
      _connectionManager = Provider.of<ConnectionManager>(
        context,
        listen: false,
      );

      await _connectTelnet();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isConnecting = false;
        _isConnected = false;
      });
      _terminal.write('\r\nErro ao conectar: $e\r\n');
    }
  }

  Future<void> _connectTelnet() async {
    if (_telnetService == null) {
      throw Exception('TelnetService não inicializado');
    }

    final isConnected = await _telnetService!.connect(widget.connection);
    if (!isConnected) {
      throw Exception('Falha na conexão Telnet');
    }

    _connectionManager.addActiveConnection(
      widget.connection.id,
      _telnetService!,
      widget.connection,
    );

    _telnetService!.outputStream.listen(
      (data) {
        _terminal.write(data);
      },
      onDone: () {
        if (mounted) {
          _terminal.write('\r\nSessão finalizada.\r\n');
          setState(() => _isConnected = false);
          _connectionManager.removeActiveConnection(widget.connection.id);
        }
      },
      onError: (err) {
        _terminal.write('\r\nErro: $err\r\n');
      },
    );

    // Configurar onOutput do terminal para ignorar entrada do KeyboardListener
    _terminal.onOutput = (data) {
      // Ignorar se a entrada está vindo do KeyboardListener para evitar duplicação
      if (_isProcessingKeyboardInput) {
        return;
      }
      
      // Processar normalmente para outras fontes (DataWedge, CustomKeyboard, etc)
      try {
        _telnetService!.write(data);
      } catch (e) {
        _terminal.write('\r\nFalha envio: $e\r\n');
      }
    };

    setState(() {
      _isConnected = true;
      _isConnecting = false;
    });
    _terminal.write('Telnet conectado.\r\n');
    _terminal.write('[BARCODE] 🔍 Sistema pronto para leitura de códigos\r\n');

    // Garantir foco após conexão
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  void _sendDirect(String text) {
    if (!_isConnected || _telnetService == null) {
      debugPrint('❌ Não conectado - não é possível enviar: "$text"');
      _terminal.write('\r\n[ERRO]: Não conectado ao servidor\r\n');
      return;
    }

    try {
      _telnetService!.write(text);
      debugPrint('✅ Telnet: Dados enviados com sucesso');
    } catch (e) {
      debugPrint('❌ Telnet: Erro ao enviar dados: $e');
      _terminal.write('\r\n[ERRO Telnet]: $e\r\n');
    }
  }

  @override
  void dispose() {
    try {
      // Remover observer
      WidgetsBinding.instance.removeObserver(this);

      _keyboardHideTimer?.cancel();
      _barcodeTimer?.cancel();
      _focusNode.dispose();

      // Usar addPostFrameCallback de forma mais segura
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          _connectionManager.removeActiveConnection(widget.connection.id);
          _telnetService?.disconnect();
        } catch (e) {
          debugPrint('🔴 Error disposing terminal: $e');
        }
      });
    } catch (e) {
      debugPrint('🔴 Error in terminal dispose: $e');
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.paused:
        // App foi minimizado/colocado em background
        // debugPrint('[Terminal] App minimizado - encerrando conexões ativas...');
        _shouldClearOnResume = true;
        break;

      case AppLifecycleState.resumed:
        // App foi retomado
        // debugPrint('[Terminal] App retomado');
        if (_shouldClearOnResume) {
          _clearTerminalScreen();
          _shouldClearOnResume = false;
        }
        break;

      case AppLifecycleState.detached:
        // App foi fechado
        // debugPrint('[Terminal] App fechado');
        break;

      case AppLifecycleState.inactive:
        // App ficou inativo (ex: durante mudança de orientação)
        break;

      case AppLifecycleState.hidden:
        // App foi escondido (disponível apenas no Flutter 3.13+)
        break;
    }
  }

  void _clearTerminalScreen() {
    if (mounted) {
      setState(() {
        _terminal.buffer.clear();
        _barcodeBuffer.clear();
        _lastKeyPress = null;
        _barcodeTimer?.cancel();
      });

      // Mostrar mensagem de limpeza
      // _terminal.write('\r\n[Terminal limpo - Sessão restaurada]\r\n');
      // debugPrint('[Terminal] Tela do terminal limpa após retorno do app');
    }
  }

  void _toggleKeyboard() {
    setState(() {
      _showCustomKeyboard = !_showCustomKeyboard;
      // _terminal.write(
      // '\r\n[Terminal] ${_showCustomKeyboard ? 'Mostrando' : 'Ocultando'} teclado virtual\r\n',
      // );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: TextButton(
    onPressed: () => Navigator.pop(context),
    child: const Text(
      'Sair',
      style: TextStyle(color: Colors.white, fontSize: 16),
    ),
  ),
        title: Text(widget.connection.name),
        actions: [
          IconButton(
            icon: Icon(
              _showCustomKeyboard ? Icons.keyboard_hide : Icons.keyboard,
            ),
            onPressed: _toggleKeyboard,
            tooltip: 'Alternar teclado',
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              Navigator.pop(context);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isConnecting) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Container(
              width: double.infinity,
              color: Colors.red.shade100,
              padding: const EdgeInsets.all(8),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          Expanded(
            child: Container(color: Colors.black, child: _buildTerminalView()),
          ),
          if (_showCustomKeyboard && _isConnected)
            CustomKeyboard(
              onKeyPressed: (key) {
                _sendDirect(key);
              },
              onBackspace: () {
                _sendDirect('\u0008');
              },
              onEnter: () {
                _sendDirect('\r\n');
              },
              onSpace: () {
                _sendDirect(' ');
              },
              onArrowUp: () {
                _sendDirect('\x1B[A');
              },
              onArrowDown: () {
                _sendDirect('\x1B[B');
              },
              onArrowLeft: () {
                _sendDirect('\x1B[D');
              },
              onArrowRight: () {
                _sendDirect('\x1B[C');
              },
              onEscape: () {
                _sendDirect('\x1B');
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTerminalView() {
    Widget terminalWidget = GestureDetector(
      onTap: () {
        // Focar no terminal mas garantir que teclado nativo fique escondido
        SystemChannels.textInput.invokeMethod('TextInput.hide');
        _focusNode.requestFocus();
        // debugPrint('[BARCODE] 👆 Foco solicitado por toque na tela');
      },
      child: TerminalView(
        _terminal,
        theme: const TerminalTheme(
          cursor: Color(0XAAAEAFAD),
          selection: Color(0XFFFFFF40),
          foreground: Color(0XFFAEAFAD),
          background: Color(0XFF000000),
          black: Color(0XFF000000),
          red: Color(0XFFCD3131),
          green: Color(0XFF0DBC79),
          yellow: Color(0XFFE5E510),
          blue: Color(0XFF2472C8),
          magenta: Color(0XFFBC3FBC),
          cyan: Color(0XFF11A8CD),
          white: Color(0XFFe5E5E5),
          brightBlack: Color(0XFF666666),
          brightRed: Color(0XFFF14C4C),
          brightGreen: Color(0XFF23D18B),
          brightYellow: Color(0XFFF5F543),
          brightBlue: Color(0XFF3B8EEA),
          brightMagenta: Color(0XFFD670D6),
          brightCyan: Color(0XFF29B8DB),
          brightWhite: Color(0XFFFFFFFF),
          searchHitBackground: Color(0XFFFFFF2B),
          searchHitBackgroundCurrent: Color(0XFF31FF26),
          searchHitForeground: Color(0XFF000000),
        ),
      ),
    );

    // Retorna o widget do terminal diretamente
    return _buildKeyboardListener(terminalWidget);
  }

  void _processBarcode() {
    if (_barcodeBuffer.isEmpty) {
      return;
    }

    final barcode = _barcodeBuffer.toString().trim();

    if (barcode.isNotEmpty && barcode.length >= _minBarcodeLength) {
      _sendDirect(barcode);
      _sendDirect('\r');
    } else {
      _terminal.write('\r\n[Código muito curto: $barcode]\r\n');
    }

    _barcodeBuffer.clear();
    _lastKeyPress = null;
  }

  Widget _buildKeyboardListener(Widget child) {
    return FocusScope(
      autofocus: true,
      child: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (KeyEvent event) {
          if (event is KeyDownEvent) {
            // Marcar que estamos processando entrada do teclado físico
            _isProcessingKeyboardInput = true;
            
            final now = DateTime.now();

            // Enter processa o código acumulado
            if (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter) {
              if (_barcodeBuffer.isNotEmpty) {
                _processBarcode();
              } else {
                _sendDirect('\r');
              }
              _isProcessingKeyboardInput = false;
              return;
            }

            // Backspace
            if (event.logicalKey == LogicalKeyboardKey.backspace) {
              if (_barcodeBuffer.isNotEmpty) {
                // Remove último caractere do buffer
                final str = _barcodeBuffer.toString();
                _barcodeBuffer.clear();
                _barcodeBuffer.write(str.substring(0, str.length - 1));
              }
              _sendDirect('\u0008');
              _isProcessingKeyboardInput = false;
              return;
            }

            // Outros caracteres
            String char = (event.character ?? event.logicalKey.keyLabel).trim();
            if (char.isNotEmpty) {
              // _totalCharsReceived++;

              // Filtrar apenas caracteres válidos para código de barras
              final printable = RegExp(r'^[\x20-\x7E]+$');
              final isValidChar = printable.hasMatch(char) && char.length == 1;

              // Lista de caracteres a ignorar - mais agressiva
              final invalidPatterns = [
                'Game',
                'Button',
                'Arrow',
                'Shift',
                'Control',
                'Alt',
                'Meta',
                'Escape',
                'Tab',
                'Caps',
                'Num',
                'Scroll',
                'Pause',
                'Insert',
                'Home',
                'End',
                'Page',
                'Print',
                'F1',
                'F2',
                'F3',
                'F4',
                'F5',
                'F6',
                'F7',
                'F8',
                'F9',
                'F10',
                'F11',
                'F12',
                'Go Back',
                'Right 1',
                'Right',
                'Left',
                'Up',
                'Down',
              ];

              final exactInvalidInputs = ['Game Button Right 1', 'Go Back'];

              bool shouldIgnore =
                  !isValidChar ||
                  invalidPatterns.any((pattern) => char.contains(pattern)) ||
                  exactInvalidInputs.contains(char) ||
                  char.length > 1 ||
                  char == '\t' || // Tab
                  char == '\n' || // Line feed
                  char == '\r' || // Carriage return
                  char.contains(' ') &&
                      !RegExp(r'^[A-Za-z0-9 ]+$').hasMatch(char);

              if (shouldIgnore) {
                return;
              }

              if (printable.hasMatch(char)) {
                bool isQuickInput = false;
                int timeDiff = 0;
                bool isLikelyBarcode = false;

                if (_lastKeyPress != null) {
                  timeDiff = now.difference(_lastKeyPress!).inMilliseconds;
                  isQuickInput = timeDiff < _quickInputThresholdMs;
                  if (isQuickInput && RegExp(r'^[A-Za-z0-9]$').hasMatch(char)) {
                    isLikelyBarcode = true;
                  }
                }

                debugPrint('[Terminal] isLikelyBarcode: $isLikelyBarcode');

                if (isQuickInput || _barcodeBuffer.isNotEmpty) {
                  _barcodeBuffer.write(char);
                  _barcodeTimer?.cancel();
                  _barcodeTimer = Timer(
                    const Duration(milliseconds: _barcodeTimeoutMs),
                    () {
                      if (_barcodeBuffer.isNotEmpty) {
                        _processBarcode();
                      }
                    },
                  );
                } else {
                  _barcodeBuffer.write(char);
                  _barcodeTimer?.cancel();
                  _barcodeTimer = Timer(const Duration(milliseconds: 100), () {
                    if (_barcodeBuffer.length == 1) {
                      final singleChar = _barcodeBuffer.toString();
                      _barcodeBuffer.clear();
                      _sendDirect(singleChar);
                    }
                  });
                }
              }
            }
            _lastKeyPress = now;
            _isProcessingKeyboardInput = false;
          }
        },
        child: child,
      ),
    );
  }
}
