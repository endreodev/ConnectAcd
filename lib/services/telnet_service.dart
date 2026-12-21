import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/telnet_connection.dart';
import 'app_log.dart';
import 'socket_config.dart';
import 'traffic_trace.dart';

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
  static const int nop = 241;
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
  /// [inactivityTimeout]: tempo sem receber NENHUM byte do servidor para
  /// considerar a conexão morta. O Protheus manda IAC AYT várias vezes por
  /// segundo, então silêncio prolongado indica conexão meio-aberta (ex.: queda
  /// de Wi-Fi), que o TCP sozinho demora minutos para notar.
  TelnetService({
    this.inactivityTimeout = const Duration(seconds: 15),
    this.keepAliveInterval = defaultKeepAliveInterval,
  });

  /// Tempo sem enviar nada ao servidor para mandar um sinal de vida
  /// (`IAC NOP`). Segura NAT/firewall e a conexão em aparelhos que economizam
  /// rede. Use [Duration.zero] para desligar.
  static const Duration defaultKeepAliveInterval = Duration(seconds: 25);

  final Duration inactivityTimeout;
  final Duration keepAliveInterval;

  Socket? _socket;
  bool _isConnected = false;
  StreamSubscription<List<int>>? _socketSubscription;
  TelnetProtocol? _protocol;
  Timer? _watchdog;
  TrafficTrace _trace = TrafficTrace();
  String _host = '';
  int _port = 0;
  Timer? _keepAliveTimer;
  StreamController<String>? _output;
  bool _lostNotified = false;
  final StreamController<void> _lostController =
      StreamController<void>.broadcast();

  bool get isConnected => _isConnected;

  /// Emite uma única vez quando a conexão cai sem o usuário ter pedido
  /// (servidor fechou, erro de rede ou silêncio além de [inactivityTimeout]).
  /// Não emite em [disconnect] manual.
  Stream<void> get onConnectionLost => _lostController.stream;

  Future<bool> connect(TelnetConnection connection) async {
    try {
      // Validar parâmetros de entrada
      if (connection.host.isEmpty) {
        throw Exception('Host não pode estar vazio');
      }
      if (connection.port <= 0 || connection.port > 65535) {
        throw Exception('Porta deve estar entre 1 e 65535');
      }

      _host = connection.host;
      _port = connection.port;
      debugPrint('🔗 Conectando a ${connection.host}:${connection.port}...');

      final socket = await Socket.connect(
        connection.host,
        connection.port,
      ).timeout(const Duration(seconds: 10));
      _socket = socket;

      debugPrint('✅ Socket conectado');

      // Configure socket with TCP keep-alive and optimizations
      SocketConfig.configureBasicSocketOptions(socket);

      _protocol = TelnetProtocol((bytes) => _socket?.add(bytes));
      _output = StreamController<String>();
      _lostNotified = false;
      _isConnected = true;
      _trace = TrafficTrace();

      // Única escuta do socket: alimenta o protocolo, o watchdog e a saída.
      _socketSubscription = socket.listen(
        _onData,
        onError: (Object error) {
          debugPrint('🔴 Erro no socket: $error');
          _handleLost('erro de socket');
        },
        onDone: () {
          debugPrint('🔌 Servidor encerrou a conexão');
          _handleLost('servidor encerrou');
        },
        cancelOnError: true,
      );
      // Escrever numa conexão derrubada não lança na hora: o erro sai
      // assíncrono por `socket.done`. Sem esta escuta ele vira erro não
      // tratado (fatal falso nos logs).
      unawaited(
        socket.done.then<void>(
          (_) {},
          onError: (Object error) {
            if (identical(_socket, socket)) _handleLost('erro de escrita');
          },
        ),
      );
      _resetWatchdog();
      _resetKeepAlive();
      debugPrint('✅ Configuração TCP completa');

      // Send username if provided
      if (connection.username != null && connection.username!.isNotEmpty) {
        debugPrint('📤 Enviando username: ${connection.username}');
        socket.add(TelnetProtocol.encode('${connection.username}\r\n'));
      }

      // Send password if provided
      if (connection.password != null && connection.password!.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (!_isConnected) {
          throw Exception('Conexão encerrada durante o login');
        }
        debugPrint('📤 Enviando password');
        socket.add(TelnetProtocol.encode('${connection.password}\r\n'));
      }

      debugPrint('✅ Credenciais enviadas - conexão estabelecida');
      AppLog.i(
        LogTag.telnet,
        'Conexão estabelecida',
        context: {'host': _host, 'porta': _port},
      );
      return true;
    } on SocketException catch (e) {
      debugPrint('🔴 Socket error: $e');
      AppLog.e(LogTag.telnet, 'Falha ao conectar (rede)', context: {'host': _host, 'porta': _port}, error: e);
      _abort();
      throw Exception('Erro de conexão de rede: ${e.message}');
    } on TimeoutException catch (e) {
      debugPrint('🔴 Connection timeout: $e');
      AppLog.e(LogTag.telnet, 'Tempo esgotado ao conectar', context: {'host': _host, 'porta': _port});
      _abort();
      throw Exception('Tempo limite de conexão excedido (10s) - Host indisponível?');
    } catch (e) {
      debugPrint('🔴 General connection error: $e');
      _abort();
      throw Exception('Falha na conexão Telnet: $e');
    }
  }

  /// Texto recebido do servidor, já sem comandos Telnet e decodificado.
  /// Quem escuta recebe também o que chegou antes de começar a escutar.
  Stream<String> get outputStream {
    final output = _output;
    if (output == null) {
      debugPrint('🔴 Conexão inexistente ao obter outputStream');
      return const Stream.empty();
    }
    return output.stream;
  }

  void _onData(List<int> data) {
    // Qualquer byte (inclusive só IAC AYT, que não gera texto) prova que a
    // conexão está viva.
    _resetWatchdog();
    try {
      final text = _protocol?.process(data) ?? '';
      _trace.rx(data, text);
      if (AppLog.diagnosticActive) {
        AppLog.d(
          LogTag.telnet,
          'rx ${data.length}B',
          context: {'trecho': TrafficTrace.describeReceived(text)},
        );
      }
      if (text.isNotEmpty) _output?.add(text);
    } catch (e) {
      debugPrint('⚠️ Erro ao processar dados Telnet: $e');
    }
  }

  void _resetWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(inactivityTimeout, () {
      debugPrint('⏱️ Sem dados do servidor há ${inactivityTimeout.inSeconds}s');
      _handleLost('sem dados há ${inactivityTimeout.inSeconds}s');
    });
  }

  /// Reinicia o relógio do sinal de vida. Chamado a cada envio ao servidor;
  /// se nada for enviado por [keepAliveInterval], manda `IAC NOP`.
  void _resetKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    if (keepAliveInterval == Duration.zero || _socket == null) return;
    _keepAliveTimer = Timer(keepAliveInterval, () {
      final socket = _socket;
      if (socket == null || !_isConnected) return;
      try {
        socket.add(const [TelnetProtocol.iac, TelnetProtocol.nop]);
        _trace.tx(const [TelnetProtocol.iac, TelnetProtocol.nop], kind: 'NOP');
      } catch (e) {
        debugPrint('🔴 Erro ao enviar sinal de vida: $e');
        _handleLost('falha no sinal de vida');
        return;
      }
      _resetKeepAlive();
    });
  }

  /// Queda sem pedido do usuário: limpa tudo e avisa uma única vez.
  void _handleLost([String reason = 'desconhecido']) {
    if (_lostNotified) return;
    _lostNotified = true;
    AppLog.w(
      LogTag.telnet,
      'Conexão perdida',
      context: {
        'motivo': reason,
        'host': _host,
        'porta': _port,
        ..._trace.snapshot(),
      },
    );
    _teardown();
    if (!_lostController.isClosed) _lostController.add(null);
  }

  /// Falha ao conectar: limpa sem notificar queda.
  void _abort() {
    _lostNotified = true;
    _teardown();
  }

  void _teardown() {
    _watchdog?.cancel();
    _watchdog = null;
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    _socketSubscription?.cancel();
    _socketSubscription = null;
    _socket?.destroy();
    _socket = null;
    _protocol = null;
    _isConnected = false;
    final output = _output;
    _output = null;
    if (output != null && !output.isClosed) output.close();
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
      final sent = TelnetProtocol.encode(data);
      _trace.tx(sent, kind: TrafficTrace.describeSent(data));
      if (AppLog.diagnosticActive) {
        AppLog.d(
          LogTag.telnet,
          'tx ${sent.length}B',
          context: {'teclas': TrafficTrace.describeSent(data)},
        );
      }
      _resetKeepAlive();
      debugPrint('✅ Dados enviados: "${data.replaceAll('\r\n', '\r\n')}"');
    } catch (e) {
      debugPrint('🔴 Erro ao enviar dados: $e');
      _handleLost('falha ao enviar');
      throw Exception('Erro ao enviar dados: $e');
    }
  }

  /// Encerra a conexão a pedido do usuário (não notifica [onConnectionLost]).
  Future<void> disconnect() async {
    debugPrint('🔌 Desconectando...');
    _lostNotified = true;
    _teardown();
    debugPrint('✅ Desconectado');
  }
}
