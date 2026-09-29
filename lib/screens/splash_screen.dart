import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'home_screen.dart';
import '../services/license_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    // Configurar animações de forma mais leve
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500), // Reduzido de 2 segundos
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
      // Reduzido o scale inicial
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );

    // Iniciar animação imediatamente após o primeiro frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _animationController.forward();
    });

    // Carrega a licença salva e, só se for preciso, consulta o servidor.
    // Roda em paralelo com a animação e não segura a abertura do app.
    final licenseSync = LicenseService.syncValidity();

    // Navegar para a tela principal após 2.5 segundos (reduzido de 3)
    Future.delayed(const Duration(milliseconds: 2500), () async {
      await Future.any([
        licenseSync,
        Future.delayed(const Duration(seconds: 1)),
      ]);
      if (mounted) {
        _navigateToNextScreen();
      }
    });
  }

  void _navigateToNextScreen() async {
    try {
      // Verificar se o widget ainda está montado
      if (!mounted) return;

      // Log do status da licença para debug
      LicenseService.logLicenseStatus();

      // A licença é cobrada só ao conectar em um servidor, não na abertura.
      const Widget nextScreen = HomeScreen();

      // Verificar novamente se ainda está montado antes de navegar
      if (!mounted) return;

      await Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            var begin = const Offset(1.0, 0.0);
            var end = Offset.zero;
            var curve = Curves.ease;

            var tween = Tween(
              begin: begin,
              end: end,
            ).chain(CurveTween(curve: curve));

            return SlideTransition(
              position: animation.drive(tween),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 800),
        ),
      );
    } catch (e) {
      debugPrint('⚠️ Erro ao navegar para próxima tela: $e');
      // Em caso de erro, navegar diretamente sem animação
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final logoSize = isLandscape ? size.height * 0.25 : size.width * 0.4;

    return Scaffold(
      backgroundColor: const Color(
        0xFF367C2B,
      ), // Verde John Deere como cor de fundo sólida
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1F4E1C), // Verde escuro John Deere no topo
              Color(0xFF367C2B), // Verde principal John Deere no meio
              Color(0xFF4A9B3E), // Verde claro John Deere na base
            ],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: isLandscape
              ? _buildLandscapeLayout(context, size, logoSize)
              : _buildPortraitLayout(context, size, logoSize),
        ),
      ),
    );
  }

  Widget _buildPortraitLayout(
    BuildContext context,
    Size size,
    double logoSize,
  ) {
    return Column(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLogo(logoSize),
              const SizedBox(height: 40),
              _buildTitle(),
              const SizedBox(height: 60),
              _buildLoadingIndicator(),
              const SizedBox(height: 80),
              _buildFeatureInfo(),
            ],
          ),
        ),
        _buildFooter(),
      ],
    );
  }

  Widget _buildLandscapeLayout(
    BuildContext context,
    Size size,
    double logoSize,
  ) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 1,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildLogo(logoSize),
                    const SizedBox(height: 20),
                    _buildTitle(),
                  ],
                ),
              ),
              Expanded(
                flex: 1,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildLoadingIndicator(),
                    const SizedBox(height: 40),
                    _buildFeatureInfo(),
                  ],
                ),
              ),
            ],
          ),
        ),
        _buildFooter(),
      ],
    );
  }

  Widget _buildLogo(double logoSize) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Container(
              width: logoSize,
              height: logoSize,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: _buildImage(
                kIsWeb
                    ? 'assets/logos/logo-app.png'
                    : 'assets/logos/logo-app.png',
                isMainLogo: true,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildImage(String imagePath, {bool isMainLogo = false}) {
    if (kIsWeb) {
      return Image.network(
        imagePath,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          debugPrint('Erro ao carregar $imagePath: $error');
          return _buildFallback(isMainLogo);
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        },
      );
    } else {
      return Image.asset(
        imagePath,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          debugPrint('Erro ao carregar $imagePath: $error');
          return _buildFallback(isMainLogo);
        },
      );
    }
  }

  Widget _buildFallback(bool isMainLogo) {
    if (isMainLogo) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.blue.shade700,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Center(
          child: Text(
            'CB',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      );
    } else {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Colors.grey.shade600,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Center(
          child: Text(
            'IB',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      );
    }
  }

  Widget _buildTitle() {
    return AnimatedBuilder(
      animation: _fadeAnimation,
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              const Text(
                'Connect Acd',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Terminal Manager',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white.withValues(alpha: 0.9),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoadingIndicator() {
    return AnimatedBuilder(
      animation: _fadeAnimation,
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Colors.white.withValues(alpha: 0.8),
                  ),
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Carregando...',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeatureInfo() {
    return AnimatedBuilder(
      animation: _fadeAnimation,
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              Wrap(
                spacing: 20,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.terminal,
                        color: Colors.white.withValues(alpha: 0.7),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Telnet Terminal',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.security,
                        color: Colors.white.withValues(alpha: 0.7),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Conexões Seguras',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Text(
                'Versão 1.2.0',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Opacity(
            opacity: 0.5,
            child: SizedBox(
              width: 60,
              height: 60,
              child: _buildImage(
                kIsWeb
                    ? 'assets/logos/ibyt_logo.png'
                    : 'assets/logos/ibyt_logo.png',
                isMainLogo: false,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Desenvolvido por IBYT',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}
