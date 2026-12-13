import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/telnet_connection.dart';
import 'socket_config.dart';

/// Separa os comandos de controle do Telnet (IAC, RFC 854) do texto recebido,
/// responde às negociações de opções e decodifica o texto.
///
/// Mantém estado entre pacotes: um comando pode chegar partido em dois
/// pacotes TCP.
class TelnetProtocol {
  TelnetProtocol(this._send);

  /// Envia bytes de resposta ao servidor (negociação de opções)
  final void Function(List<int> bytes) _send;

  static const int iac = 255;
  static const int dont = 254;
  static const int doCmd = 253;
  static const int wont = 252;
  static const int will = 251;
  static const int sb = 250;
  static const int se = 240;

  static const int optEcho = 1;
  static const int optSuppressGoAhead = 3;
  static const int optTerminalType = 24;

  static const int _ttypeIs = 0;
  static const int _ttypeSend = 1;

  /// Tipo de terminal informado ao servidor quando ele pergunta
  static const String terminalType = 'VT100';

  static const int _stData = 0;
  static const int _stIac = 1;
  static const int _stOption = 2;
  static const int _stSb = 3;
  static const int _stSbIac = 4;

  int _state = _stData;
  int _command = 0;
  bool _lastWasCr = false;
  final List<int> _sbBuffer = [];

  /// Última resposta enviada por opção, para não repetir e não entrar em
  /// laço de negociação com o servidor.
  final Map<int, int> _remoteReplies = {}; // DO / DONT
  final Map<int, int> _localReplies = {}; // WILL / WONT

  /// Processa um pacote recebido e devolve o texto a exibir (pode ser vazio).
  String process(List<int> chunk) {
    final data = <int>[];
    for (final b in chunk) {
      switch (_state) {
        case _stData:
          if (b == iac) {
            _state = _stIac;
          } else if (_lastWasCr && b == 0) {
            // CR NUL significa só CR no Telnet
            _lastWasCr = false;
          } else {
            data.add(b);
            _lastWasCr = b == 13;
          }
        case _stIac:
          if (b == iac) {
            // IAC IAC é o byte 255 literal
            data.add(iac);
            _lastWasCr = false;
            _state = _stData;
          } else if (b == will || b == wont || b == doCmd || b == dont) {
            _command = b;
            _state = _stOption;
          } else if (b == sb) {
            _sbBuffer.clear();
            _state = _stSb;
          } else {
            // NOP, GA e outros comandos de um byte: ignorados
            _state = _stData;
          }
        case _stOption:
          _negotiate(_command, b);
          _state = _stData;
        case _stSb:
          if (b == iac) {
            _state = _stSbIac;
          } else {
            _sbBuffer.add(b);
          }
        case _stSbIac:
          if (b == se) {
            _subnegotiation(_sbBuffer);
            _state = _stData;
          } else {
            if (b == iac) _sbBuffer.add(iac);
            _state = _stSb;
          }
      }
    }
    return _decode(data);
  }

  /// Opções que aceitamos que o servidor ative do lado dele
  bool _acceptRemote(int option) =>
      option == optEcho || option == optSuppressGoAhead;

  /// Opções que aceitamos ativar do nosso lado
  bool _acceptLocal(int option) =>
      option == optSuppressGoAhead || option == optTerminalType;

  void _negotiate(int command, int option) {
    switch (command) {
      case will:
        _reply(_remoteReplies, option, _acceptRemote(option) ? doCmd : dont);
      case doCmd:
        _reply(_localReplies, option, _acceptLocal(option) ? will : wont);
      case wont:
        // Só responde se a opção estava ativa; desativada é o padrão.
        if (_remoteReplies[option] == doCmd) {
          _reply(_remoteReplies, option, dont);
        }
      case dont:
        if (_localReplies[option] == will) {
          _reply(_localReplies, option, wont);
        }
    }
  }

  void _reply(Map<int, int> sent, int option, int answer) {
    if (sent[option] == answer) return;
    sent[option] = answer;
    _send([iac, answer, option]);
  }

  void _subnegotiation(List<int> data) {
    if (data.length >= 2 &&
        data[0] == optTerminalType &&
        data[1] == _ttypeSend) {
      _send([
        iac,
        sb,
        optTerminalType,
        _ttypeIs,
        ...ascii.encode(terminalType),
        iac,
        se,
      ]);
    }
  }

  /// Converte os bytes recebidos em texto. O servidor Telnet do Protheus
  /// (ADVPL) usa Windows-1252 por padrão. Nunca descarta texto.
  String _decode(List<int> bytes) {
    if (bytes.isEmpty) return '';
    return String.fromCharCodes(bytes.map(_cp1252ToUnicode));
  }

  /// Converte texto para Windows-1252 para enviar ao servidor. Caracteres sem
  /// representação viram '?'. O byte 255 ('ÿ') é dobrado (IAC IAC).
  static List<int> encode(String text) {
    final out = <int>[];
    for (final rune in text.runes) {
      final b = _unicodeToCp1252(rune);
      out.add(b);
      if (b == iac) out.add(iac);
    }
    return out;
  }

  /// Faixa 0x80–0x9F do Windows-1252 (o resto coincide com Latin-1).
  /// Posições não definidas (0x81, 0x8D, 0x8F, 0x90, 0x9D) ficam como estão.
  static const List<int> _cp1252High = [
    0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
    0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
    0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178,
  ];

  static int _cp1252ToUnicode(int b) =>
      b >= 0x80 && b <= 0x9F ? _cp1252High[b - 0x80] : b;

  static int _unicodeToCp1252(int rune) {
    if (rune < 0x80 || (rune >= 0xA0 && rune <= 0xFF)) return rune;
    final i = _cp1252High.indexOf(rune);
    return i >= 0 ? 0x80 + i : 0x3F; // '?'
  }
}

class TelnetService {
  Socket? _socket;
  bool _isConnected = false;
  StreamSubscription? _socketSubscription;
  TelnetProtocol? _protocol;

  bool get isConnected => _isConnected;

  Future<bool> connect(TelnetConnection connection) async {
    try {
      // Validar parâmetros de entrada
      if (connection.host.isEmpty) {
        throw Exception('Host não pode estar vazio');
      }
      if (connection.port <= 0 || connection.port > 65535) {
        throw Exception('Porta deve estar entre 1 e 65535');
      }

      debugPrint('🔗 Conectando a ${connection.host}:${connection.port}...');

      _socket = await Socket.connect(
        connection.host,
        connection.port,
      ).timeout(const Duration(seconds: 10));

      if (_socket == null) {
        throw Exception('Socket é nulo após conexão');
      }

      debugPrint('✅ Socket conectado');

      // Configure socket with TCP keep-alive and optimizations
      SocketConfig.configureBasicSocketOptions(_socket!);

      _protocol = TelnetProtocol((bytes) => _socket?.add(bytes));
      _isConnected = true;
      debugPrint('✅ Configuração TCP completa');

      // Send username if provided
      if (connection.username != null && connection.username!.isNotEmpty) {
        debugPrint('📤 Enviando username: ${connection.username}');
        _socket!.add(TelnetProtocol.encode('${connection.username}\r\n'));
      }

      // Send password if provided
      if (connection.password != null && connection.password!.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 500));
        debugPrint('📤 Enviando password');
        _socket!.add(TelnetProtocol.encode('${connection.password}\r\n'));
      }

      debugPrint('✅ Credenciais enviadas - conexão estabelecida');
      return true;
    } on SocketException catch (e) {
      debugPrint('🔴 Socket error: $e');
      _isConnected = false;
      _socket = null;
      throw Exception('Erro de conexão de rede: ${e.message}');
    } on TimeoutException catch (e) {
      debugPrint('🔴 Connection timeout: $e');
      _isConnected = false;
      _socket = null;
      throw Exception('Tempo limite de conexão excedido (30s) - Host indisponível?');
    } catch (e) {
      debugPrint('🔴 General connection error: $e');
      _isConnected = false;
      _socket = null;
      throw Exception('Falha na conexão Telnet: $e');
    }
  }

  Stream<String> get outputStream {
    if (_socket == null) {
      debugPrint('🔴 Socket é nulo ao obter outputStream');
      return const Stream.empty();
    }
    
    // Separar comandos Telnet do texto, decodificar e tratar erros
    final protocol = _protocol ??= TelnetProtocol((bytes) => _socket?.add(bytes));
    return _socket!.map((data) {
      try {
        return protocol.process(data);
      } catch (e) {
        debugPrint('⚠️ Erro ao processar dados Telnet: $e');
        return '';
      }
    }).where((text) => text.isNotEmpty).handleError((error) {
      debugPrint('🔴 Erro no stream de output: $error');
      _isConnected = false;
    });
  }

  void write(String data) {
    if (_socket == null) {
      debugPrint('🔴 Socket é nulo - não é possível enviar: "$data"');
      _isConnected = false;
      throw Exception('Socket não conectado');
    }
    
    if (!_isConnected) {
      debugPrint('🔴 Conexão encerrada - não é possível enviar: "$data"');
      throw Exception('Conexão Telnet encerrada');
    }

    try {
      _socket!.add(TelnetProtocol.encode(data));
      debugPrint('✅ Dados enviados: "${data.replaceAll('\r\n', '\\r\\n')}"');
    } catch (e) {
      debugPrint('🔴 Erro ao enviar dados: $e');
      _isConnected = false;
      throw Exception('Erro ao enviar dados: $e');
    }
  }

  Future<void> disconnect() async {
    try {
      debugPrint('🔌 Desconectando...');
      await _socketSubscription?.cancel();
      await _socket?.close();
      debugPrint('✅ Desconectado');
    } catch (e) {
      debugPrint('⚠️ Erro ao desconectar: $e');
    } finally {
      _socket = null;
      _protocol = null;
      _isConnected = false;
    }
  }
}
