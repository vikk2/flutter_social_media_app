import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/screens/auth/welcome_screen.dart';
import 'package:kaifinn_mobile/screens/home/home_screen.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import 'package:kaifinn_mobile/widgets/common/neu_form.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _loginKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!_loginKey.currentState!.validate()) return;

    // The form is on its way out — nothing left to type into, so the keyboard
    // shouldn't outlive it. Only once validation passes: a failed submit still
    // wants the keyboard up to fix what it flagged.
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      await AuthService().login(
        _usernameController.text,
        _passwordController.text,
      );

      // Whoever was signed in before must not linger in the avatar cache.
      UserAvatar.invalidate();

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      showNeuSnack(
        context,
        e.toString().replaceAll('Exception: ', ''),
        tone: NeuSnackTone.error,
        aboveNav: false,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // An expired session drops the user straight onto this screen with an empty
  // back stack, so popping would leave the navigator with nothing to show.
  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.black,
          ),
          onPressed: _goBack,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SvgPicture.asset('assets/images/login2.svg', width: 380),
              SizedBox(height: 10),

              Text(
                'Login with KaiFinn',
                style: GoogleFonts.poppins(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),
              SizedBox(height: 24),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Form(
                  key: _loginKey,
                  child: Column(
                    children: [
                      NeuField(
                        controller: _usernameController,
                        textInputAction: TextInputAction.next,
                        decoration: neuFieldDecoration('Username'),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Username required';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 16),

                      NeuField(
                        controller: _passwordController,
                        textInputAction: TextInputAction.done,
                        obscureText: _obscurePassword,
                        decoration: neuFieldDecoration(
                          'Password',
                          suffixIcon: GestureDetector(
                            onTap: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            child: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: Colors.blueGrey,
                              size: 22,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Password required';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 30),

                      NeuSubmitButton(
                        label: 'Login',
                        loading: _isLoading,
                        onTap: submit,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
