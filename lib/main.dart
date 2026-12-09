import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/config/brand.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
// import 'package:kaifinn_mobile/screens/auth/completeProfile_screen.dart';
// import 'package:kaifinn_mobile/screens/auth/login_screen.dart';
// import 'package:kaifinn_mobile/screens/auth/signup_screen.dart';
// import 'package:kaifinn_mobile/screens/auth/welcome_screen.dart';
// import 'package:kaifinn_mobile/screens/courses/courses_screen.dart';
// import 'package:kaifinn_mobile/screens/home/feed_screen.dart';
// import 'package:kaifinn_mobile/screens/home/home_screen.dart';
// import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/screens/splash_screen.dart';
import 'package:kaifinn_mobile/services/api_client.dart';
// import 'package:kaifinn_mobile/widgets/post/post_card.dart';

void main() {
  runApp(const KaiFinnApp());
}

class KaiFinnApp extends StatelessWidget {
  const KaiFinnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey:
          ApiClient.navigatorKey, // so a 401 can bounce to login from anywhere
      title: 'Kaifinn',
      // kNeuSurface is the app's page colour, set once here so screens don't
      // each carry their own override. surfaceTintColor is cleared because
      // Material 3 otherwise tints the app bar as content scrolls under it,
      // which would drift it away from the body.
      theme: ThemeData(
        // Was `primarySwatch: Colors.blue`, which is where Material's own
        // defaults — ripples, text selection handles, the cursor — got their
        // colour from. It was never the brand blue, just close enough to pass;
        // against a near-black brand it reads as a stray accent, so the swatch
        // is built from the brand itself.
        primarySwatch: kBrandSwatch,
        useMaterial3: true,
        scaffoldBackgroundColor: kNeuSurface,
        appBarTheme: const AppBarTheme(
          backgroundColor: kNeuSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
