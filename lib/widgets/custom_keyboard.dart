import 'package:flutter/material.dart';

enum KeyboardType { alphabetic, numeric, symbols }

class CustomKeyboard extends StatefulWidget {
  final Function(String) onKeyPressed;
  final VoidCallback? onBackspace;
  final VoidCallback? onEnter;
  final VoidCallback? onSpace;
  final VoidCallback? onArrowUp;
  final VoidCallback? onArrowDown;
  final VoidCallback? onArrowLeft;
  final VoidCallback? onArrowRight;
  final VoidCallback? onEscape;

  const CustomKeyboard({
    super.key,
    required this.onKeyPressed,
    this.onBackspace,
    this.onEnter,
    this.onSpace,
    this.onArrowUp,
    this.onArrowDown,
    this.onArrowLeft,
    this.onArrowRight,
    this.onEscape,
  });

  @override
  State<CustomKeyboard> createState() => _CustomKeyboardState();
}

class _CustomKeyboardState extends State<CustomKeyboard>
    with SingleTickerProviderStateMixin {
  KeyboardType _currentKeyboard = KeyboardType.alphabetic;
  bool _isShiftPressed = false;
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;

  // Proteção contra múltiplos cliques
  bool _isProcessingKey = false;
  DateTime? _lastKeyPress;

  // Layout do teclado alfabético
  final List<List<String>> _alphabeticKeys = [
    [
      'esc',
      '',
      '',
      '',
      '',
      '',
      '',
      'arrow_left',
      'arrow_up',
      'arrow_right',
      'arrow_down',
    ],
    ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
    ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', 'ç'],
    ['shift', 'z', 'x', 'c', 'v', 'b', 'n', 'm', 'backspace'],
    ['123', 'space', 'enter'],
  ];

  // Layout do teclado numérico
  final List<List<String>> _numericKeys = [
    ['esc', '', '@', '/', '7', '8', '9', '+'],
    ['', 'arrow_up', '', '#', '%', '4', '5', '6', '-'],
    ['arrow_left', '', 'arrow_right', '&', '\$', '1', '2', '3', '*'],
    ['', 'arrow_down', '', '!', ':', '0', '.', ',', 'backspace'],
    ['#+=', 'space', 'enter'],
  ];

  // Layout de símbolos
  final List<List<String>> _symbolKeys = [
    ['[', ']', '{', '}', '(', ')', '_', '-', '+', '='],
    ['@', '#', '\$', '%', '^', '&', '*', '`', '~', '|'],
    ['.', ',', '?', '!', "'", '"', ':', ';', '\\', '/'],
    ['123', 'ABC', 'space', 'backspace', 'enter'],
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _slideAnimation =
        Tween<Offset>(begin: Offset.zero, end: const Offset(1.0, 0.0)).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeInOut,
          ),
        );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _switchKeyboard(KeyboardType newType) {
    if (_currentKeyboard != newType) {
      _animationController.forward().then((_) {
        setState(() {
          _currentKeyboard = newType;
        });
        _animationController.reverse();
      });
    }
  }

  List<List<String>> get _currentKeys {
    switch (_currentKeyboard) {
      case KeyboardType.alphabetic:
        return _alphabeticKeys;
      case KeyboardType.numeric:
        return _numericKeys;
      case KeyboardType.symbols:
        return _symbolKeys;
    }
  }

  String _getDisplayText(String key) {
    if (key == 'shift') return '⇧';
    if (key == 'backspace') return '⌫';
    if (key == 'space') return 'espaço';
    if (key == 'enter') return '↵';
    if (key == '123') return '123';
    if (key == 'ABC') return 'ABC';
    if (key == '#+=') return '#+=';
    if (key == 'esc') return 'ESC';
    if (key == 'arrow_up') return '↑';
    if (key == 'arrow_down') return '↓';
    if (key == 'arrow_left') return '←';
    if (key == 'arrow_right') return '→';
    if (key == 'ç') return 'ç';
    if (key == '') return '';

    // Aplicar shift para letras
    if (_currentKeyboard == KeyboardType.alphabetic &&
        _isShiftPressed &&
        key.length == 1 &&
        key.toLowerCase() != key.toUpperCase()) {
      return key.toUpperCase();
    }

    return key;
  }

  void _handleKeyPress(String key) {
    // Proteção contra múltiplos cliques
    final now = DateTime.now();
    if (_isProcessingKey ||
        (_lastKeyPress != null &&
            now.difference(_lastKeyPress!).inMilliseconds < 100)) {
      // print('DEBUG: Clique múltiplo bloqueado para tecla: $key');
      return;
    }

    _isProcessingKey = true;
    _lastKeyPress = now;

    try {
      switch (key) {
        case 'shift':
          setState(() {
            _isShiftPressed = !_isShiftPressed;
          });
          break;
        case 'backspace':
          widget.onBackspace?.call();
          break;
        case 'enter':
          widget.onEnter?.call();
          break;
        case 'space':
          widget.onSpace?.call();
          break;
        case 'esc':
          widget.onEscape?.call();
          break;
        case 'arrow_up':
          widget.onArrowUp?.call();
          break;
        case 'arrow_down':
          widget.onArrowDown?.call();
          break;
        case 'arrow_left':
          widget.onArrowLeft?.call();
          break;
        case 'arrow_right':
          widget.onArrowRight?.call();
          break;
        case '123':
          _switchKeyboard(KeyboardType.numeric);
          break;
        case 'ABC':
          _switchKeyboard(KeyboardType.alphabetic);
          break;
        case '#+=':
          _switchKeyboard(KeyboardType.symbols);
          break;
        default:
          String output = _getDisplayText(key);
          // print('DEBUG: Enviando tecla processada: $output');
          widget.onKeyPressed(output);

          // Auto desativar shift após pressionar uma tecla
          if (_isShiftPressed && _currentKeyboard == KeyboardType.alphabetic) {
            setState(() {
              _isShiftPressed = false;
            });
          }
          break;
      }
    } finally {
      // Liberar proteção após pequeno delay
      Future.delayed(const Duration(milliseconds: 50), () {
        _isProcessingKey = false;
      });
    }
  }

  Widget _buildKey(String key, {double flex = 1.0, Color? backgroundColor}) {
    // Se for célula vazia, retornar espaço invisível
    if (key == '') {
      return Expanded(
        flex: flex.round(),
        child: Container(), // Espaço vazio
      );
    }

    bool isSpecialKey = [
      'shift',
      'backspace',
      'space',
      'enter',
      '123',
      'ABC',
      '#+=',
      'esc',
      'arrow_up',
      'arrow_down',
      'arrow_left',
      'arrow_right',
    ].contains(key);
    bool isShiftActive = key == 'shift' && _isShiftPressed;

    // Cores personalizadas para ESC, setas, shift, backspace, 123 e enter no teclado alfabético
    Color? keyColor = backgroundColor;
    final johnDeereGreen = const Color(0xFF279B37);
    final johnDeereGreenLight = const Color(0xFF43A047);
    if (_currentKeyboard == KeyboardType.alphabetic) {
      if (key == 'esc') {
        keyColor = johnDeereGreenLight;
      } else if (key.startsWith('arrow_')) {
        keyColor = johnDeereGreen;
      } else if (key == 'shift') {
        keyColor = johnDeereGreen;
      } else if (key == 'backspace') {
        keyColor = johnDeereGreen;
      } else if (key == '123' || key == '#+=') {
        keyColor = johnDeereGreen;
      } else if (key == 'enter') {
        keyColor = johnDeereGreen;
      }
    } else if (_currentKeyboard == KeyboardType.numeric) {
      // Cores para teclado numérico
      if (key == 'esc') {
        keyColor = johnDeereGreenLight;
      } else if (key.startsWith('arrow_')) {
        keyColor = johnDeereGreen;
      } else if (key == 'backspace') {
        keyColor = johnDeereGreen;
      } else if (key == 'ABC' || key == '#+=') {
        keyColor = johnDeereGreen;
      } else if (key == 'enter') {
        keyColor = johnDeereGreen;
      }
    } else if (_currentKeyboard == KeyboardType.symbols) {
      if (key == '123' ||
          key == 'ABC' ||
          key == 'backspace' ||
          key == 'enter') {
        keyColor = johnDeereGreen;
      }
    }

    return Expanded(
      flex: flex.round(),
      child: Container(
        margin: const EdgeInsets.all(2),
        child: Material(
          color:
              keyColor ??
              (isShiftActive
                  ? Colors.blue.shade200
                  : isSpecialKey
                  ? Colors.grey.shade300
                  : Colors.white),
          borderRadius: BorderRadius.circular(8),
          elevation: 2,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _handleKeyPress(key),
            child: Container(
              height: 45, // Reduzido para um layout mais compacto
              alignment: Alignment.center,
              child: Text(
                _getDisplayText(key),
                style: TextStyle(
                  fontSize: key == 'space' ? 14 : 16,
                  fontWeight: isSpecialKey
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color: isShiftActive
                      ? Colors.greenAccent.shade700
                      : Colors.black87,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeyboardRow(List<String> keys) {
    return Row(
      children: keys.map((key) {
        double flex = 1.0;

        // Ajustes especiais para a primeira linha do teclado alfabético
        if (_currentKeyboard == KeyboardType.alphabetic &&
            keys.contains('esc') &&
            keys.contains('arrow_left')) {
          // Primeira linha: ESC isolado à esquerda, setas agrupadas à direita
          if (key == 'esc') {
            flex = 1.5;
          } else if (key == '') {
            flex = 1.0; // Espaços vazios
          } else if (key.startsWith('arrow_')) {
            flex = 1.0; // Setas
          }
        }
        // Ajustes especiais para teclado numérico
        else if (_currentKeyboard == KeyboardType.numeric) {
          if (key == 'space') {
            flex = 3.0;
          } else if (key == 'ABC' || key == 'enter' || key == '#+=') {
            flex = 2.0;
          } else if (key == 'esc') {
            flex = 2.0;
          } else {
            flex = 1.0;
          }
        } else if (_currentKeyboard == KeyboardType.symbols) {
          if (key == 'space') {
            flex = 4.0;
          } else if (key == '123' ||
              key == 'ABC' ||
              key == 'backspace' ||
              key == 'enter') {
            flex = 1.5;
          }
        }
        // Outras linhas: layout normal
        else {
          if (key == 'space') flex = 4.0;
          if (key == 'shift' || key == 'backspace') flex = 1.5;
          if (key.startsWith('arrow_')) flex = 1.0;
          if (key == 'esc') flex = 1.0;
        }

        return _buildKey(key, flex: flex);
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanEnd: (details) {
        // Detectar gesto de deslizar
        if (details.velocity.pixelsPerSecond.dx > 300) {
          // Deslizar para a direita
          if (_currentKeyboard == KeyboardType.alphabetic) {
            _switchKeyboard(KeyboardType.numeric);
          } else if (_currentKeyboard == KeyboardType.numeric) {
            _switchKeyboard(KeyboardType.symbols);
          }
        } else if (details.velocity.pixelsPerSecond.dx < -300) {
          // Deslizar para a esquerda
          if (_currentKeyboard == KeyboardType.symbols) {
            _switchKeyboard(KeyboardType.numeric);
          } else if (_currentKeyboard == KeyboardType.numeric) {
            _switchKeyboard(KeyboardType.alphabetic);
          }
        }
      },
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).orientation == Orientation.landscape
              ? 150 // Altura máxima reduzida para landscape
              : 300, // Altura máxima normal para portrait
        ),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          children: [
            // Indicador de teclado atual
            SizedBox(
              height: 32,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    _currentKeyboard == KeyboardType.alphabetic
                        ? 'ABC'
                        : _currentKeyboard == KeyboardType.numeric
                        ? '123'
                        : '#+=',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
            // Teclado com animação
            Expanded(
              child: SlideTransition(
                position: _slideAnimation,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: _currentKeys.map((row) {
                      return Expanded(child: _buildKeyboardRow(row));
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
