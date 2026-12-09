import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import 'package:kaifinn_mobile/screens/auth/welcome_screen.dart';
import 'package:kaifinn_mobile/screens/home/home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthAndNavigate();
  }

  Future<void> _checkAuthAndNavigate() async {
    final results = await Future.wait([
      AuthService().getToken(),
      Future.delayed(const Duration(milliseconds: 800)),
    ]);

    final token = results[0] as String?;
    if (!mounted) return;

    final Widget next = (token != null && token.isNotEmpty)
        ? const HomeScreen()
        : const WelcomeScreen();

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondaryAnimation) => next,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Image.asset(
          'assets/images/kaifinn_logo_new.png',
          width: 100,
          height: 100,
          // The source is 1024px square at 16-bit RGBA — 8MB of bitmap if it is
          // decoded whole to paint a 100pt square. 300 covers a 3x screen.
          cacheWidth: 300,
        ),
      ),
    );
  }
}
