import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/connection_provider.dart';
import 'screens/splash_screen.dart';
import 'services/app_log.dart';
import 'services/connection_manager.dart';
import 'services/license_service.dart';

void main() async {
  // Executar app dentro de uma zona protegida
  runZonedGuarded(
    () async {
      // Garantir que os bindings do Flutter estejam inicializados
      WidgetsFlutterBinding.ensureInitialized();

      // Configurar tratamento global de erros ANTES de qualquer outra coisa
      _setupErrorHandling();

      // Logs remotos: fila persistida, log local e envio ao painel da IBYT
      LicenseService.onValidated = (licensed) =>
          AppLog.onLicenseValidated(licensed: licensed);
      await AppLog.init(
        credentials: LicenseService.logCredentials,
        revalidateLicense: LicenseService.revalidate,
      );
      AppLog.i(LogTag.boot, 'App iniciado');

      // Configurar ErrorWidget builder para evitar tela vermelha de erro
      ErrorWidget.builder = (FlutterErrorDetails details) {
        debugPrint('🔴 ErrorWidget triggered: ${details.exception}');

        // Em produção, mostrar uma tela amigável ao invés do erro vermelho
        if (kReleaseMode) {
          return Container(
            color: Colors.white,
            child: const Center(
              child: Icon(Icons.error_outline, color: Colors.grey, size: 40),
            ),
          );
        }

        // Em debug, mostrar o erro padrão
        return ErrorWidget(details.exception);
      };

      // Configurar orientações permitidas
      try {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);

        // Log do status da licença após configurações básicas
        if (kDebugMode) {
          try {
            LicenseService.logLicenseStatus();
          } catch (e) {
            debugPrint('⚠️ Erro ao verificar licença: $e');
          }
        }
      } catch (error) {
        // Capturar erros de configuração de orientação
        debugPrint('⚠️ Erro ao configurar orientações: $error');
      }

      runApp(const ConnectAcdApp());
    },
    (error, stackTrace) {
      AppLog.recordUncaught(error, stackTrace);
      debugPrint('🔴 Uncaught error in zone: $error');
      debugPrint('Stack trace: $stackTrace');
    },
  );
}

/// Configura o tratamento global de erros para evitar crashes

void _setupErrorHandling() {
  // Captura erros do Flutter framework
  FlutterError.onError = (FlutterErrorDetails details) {
    // Log do erro para debug
    debugPrint('🔴 Flutter Error: ${details.exception}');
    debugPrint('📍 Library: ${details.library}');
    debugPrint('📝 Context: ${details.context}');
    AppLog.recordFlutterError(details);

    // Log completo da stack trace em debug
    if (kDebugMode) {
      debugPrint('Stack trace:\n${details.stack}');
      FlutterError.presentError(details);
    } else {
      // Em release, apenas log silencioso (não crashar o app)
      debugPrint('⚠️ Error prevented from crashing app in release mode');
      // Aqui você pode integrar com serviços como Firebase Crashlytics
      // FirebaseCrashlytics.instance.recordFlutterError(details);
    }
  };

  // Captura erros assíncronos não tratados (Platform errors)
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.recordUncaught(error, stack);
    debugPrint('🔴 Platform Error: $error');
    debugPrint('Stack trace:\n$stack');

    if (kReleaseMode) {
      // Prevenir crash em produção
      debugPrint('⚠️ Platform error handled - app continues running');
    }

    // Retorna true para indicar que o erro foi tratado (não crashar)
    return true;
  };
}

class ConnectAcdApp extends StatefulWidget {
  const ConnectAcdApp({super.key});

  @override
  State<ConnectAcdApp> createState() => _ConnectAcdAppState();
}

class _ConnectAcdAppState extends State<ConnectAcdApp>
    with WidgetsBindingObserver {
  final ConnectionManager _connectionManager = ConnectionManager();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.paused:
        // App foi minimizado ou está em background
        _handleAppPaused();
        break;
      case AppLifecycleState.resumed:
        // App voltou para foreground
        _handleAppResumed();
        break;
      case AppLifecycleState.detached:
        // App está sendo fechado
        _handleAppDetached();
        break;
      case AppLifecycleState.inactive:
        // App está inativo (transição)
        break;
      case AppLifecycleState.hidden:
        // App está oculto
        break;
    }
  }

  void _handleAppPaused() {
    // As sessões Telnet continuam vivas em segundo plano: o serviço em
    // primeiro plano (KeepAliveService) segura Wi-Fi e CPU. O operador volta
    // exatamente de onde parou. A sessão termina ao sair da tela do terminal.
    debugPrint('App minimizado - sessões mantidas em segundo plano');
    AppLog.onBackground();
  }

  void _handleAppResumed() {
    debugPrint('App retomado');
  }

  void _handleAppDetached() {
    debugPrint('App sendo fechado');
  }

  /// Constrói o tema personalizado com cores da John Deere
  ThemeData _buildJohnDeereTheme() {
    // Cores oficiais da John Deere
    const Color johnDeereGreen = Color(
      0xFF367C2B,
    ); // Verde principal John Deere
    const Color johnDeereYellow = Color(0xFFFFDE00); // Amarelo John Deere
    const Color johnDeereDarkGreen = Color(0xFF1F4E1C); // Verde escuro
    const Color johnDeereLightGreen = Color(0xFF4A9B3E); // Verde claro

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: johnDeereGreen,
        primary: johnDeereGreen,
        secondary: johnDeereYellow,
        surface: Colors.white,
        onPrimary: Colors.white,
        onSecondary: johnDeereDarkGreen,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: johnDeereGreen,
        foregroundColor: Colors.white,
        elevation: 2,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: johnDeereGreen,
          foregroundColor: Colors.white,
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: johnDeereGreen,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: johnDeereGreen,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return johnDeereGreen;
          }
          return Colors.grey;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return johnDeereLightGreen;
          }
          return Colors.grey.shade300;
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: johnDeereLightGreen.withValues(alpha: 0.1),
        labelStyle: const TextStyle(color: johnDeereDarkGreen),
        side: BorderSide(color: johnDeereLightGreen),
      ),
      cardTheme: const CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ConnectionProvider()),
        ChangeNotifierProvider(create: (_) => _connectionManager),
      ],
      child: MaterialApp(
        title: 'Connect Acd',
        theme: _buildJohnDeereTheme(),
        home: const SplashScreen(),
        debugShowCheckedModeBanner: false,
        // Configurações para inicialização mais rápida
        builder: (context, child) {
          // Remove animações desnecessárias durante a inicialização
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              // Manter configurações de texto para acessibilidade
              textScaler: MediaQuery.of(context).textScaler,
            ),
            child: child!,
          );
        },
      ),
    );
  }
}
