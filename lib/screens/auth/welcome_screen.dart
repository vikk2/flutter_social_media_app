import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/screens/auth/login_screen.dart';
import 'package:kaifinn_mobile/screens/auth/signup_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: 10),
              Image.asset(
                'assets/images/kaifinn_logo_new.png',
                width: 55,
                height: 55,
                // Same reason coffeeman below is capped: the source is 1024px
                // square, and decoding it whole for a 55pt mark is 8MB.
                cacheWidth: 165,
              ),
              SizedBox(height: 20),
              // Sized off the screen rather than fixed: at a hardcoded 500 the
              // artwork was wider than any phone and spilled out both sides.
              // The cap keeps it from swallowing a tablet's whole column.
              Image.asset(
                'assets/images/coffeeman.png',
                width: (MediaQuery.sizeOf(context).width * 1.15).clamp(
                  0.0,
                  520.0,
                ),
                // The source is 6250px wide. Decoding it whole to paint ~500
                // would cost well over a hundred megabytes of bitmap.
                cacheWidth: 1560,
              ),
              Text.rich(
                TextSpan(
                  text: 'Welcome to KaiFinn ',
                  style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                  children: [
                    TextSpan(
                      text: 'Lite',
                      style: GoogleFonts.poppins(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF00003C),
                      ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 5),
              Text(
                'Where your world comes together.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.blueGrey,
                ),
              ),
              SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(
                        context,
                      ).push(_slideUpRoute(const LoginScreen()));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00003C),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: Text(
                      'Login',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(
                        context,
                      ).push(_slideUpRoute(const SignupScreen()));
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF00003C),
                      side: const BorderSide(
                        color: Color(0xFF00003C),
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: Text(
                      'I\'m new to Kaifinn, Sign me up',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'By signing up, you agree to KaiFinn\'s Term of Use and Privacy Policy',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.blueGrey,
                  ),
                ),
              ),
              SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pushes [page] with a bottom-to-top slide, like an iOS modal.
Route _slideUpRoute(Widget page) {
  return PageRouteBuilder(
    opaque:
        false, // keep the screen below painted, avoids SVG re-raster flash on pop
    transitionDuration: const Duration(milliseconds: 500),
    reverseTransitionDuration: const Duration(milliseconds: 500),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1), // start off-screen at the bottom
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}
