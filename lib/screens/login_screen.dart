import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  String _generateToken() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    return String.fromCharCodes(Iterable.generate(
      6,
      (_) => chars.codeUnitAt(rnd.nextInt(chars.length)),
    ));
  }

  Future<void> _handleAuth({required bool isSignUp}) async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _showError('Email and Password cannot be empty.');
      return;
    }

    setState(() => _isLoading = true);
    
    try {
      AuthResponse response;
      if (isSignUp) {
        response = await supabase.auth.signUp(
          email: email, 
          password: password,
        );
      } else {
        response = await supabase.auth.signInWithPassword(
          email: email, 
          password: password,
        );
      }

      final session = response.session;
      final user = response.user;

      if (user != null) {
        if (session == null && isSignUp) {
          // If session is null after signup, email confirmation is likely required
          _showError('Signup successful! Please confirm your email address if required by your Supabase settings, then sign in.');
          return;
        }

        await _ensureUserInDatabase(user);
        
        if (mounted) {
          Navigator.of(context).pushReplacement(
            CupertinoPageRoute(builder: (_) => const HomeScreen()),
          );
        }
      }
    } on AuthException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _ensureUserInDatabase(User user) async {
    final response = await supabase
        .from('users')
        .select()
        .eq('id', user.id)
        .maybeSingle();
        
    if (response == null) {
      // User doesn't exist, create one
      await supabase.from('users').insert({
        'id': user.id,
        'email': user.email ?? 'no-email',
        'username': 'User${Random().nextInt(1000)}',
        'token': _generateToken(), // 6 char random token
      });
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Attention'),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            child: const Text('OK'),
            onPressed: () => Navigator.pop(context),
          )
        ],
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Welcome to Hide Chat'),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.lock_shield_fill,
                  size: 100,
                  color: CupertinoColors.activeBlue,
                ),
                const SizedBox(height: 32),
                const Text(
                  'Private & Secure',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: CupertinoColors.white,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Create an account or sign in to start chatting securely.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: CupertinoColors.systemGrey,
                  ),
                ),
                const SizedBox(height: 32),
                CupertinoTextField(
                  controller: _emailController,
                  placeholder: 'Email Address',
                  keyboardType: TextInputType.emailAddress,
                  padding: const EdgeInsets.all(16),
                  prefix: const Padding(
                    padding: EdgeInsets.only(left: 16),
                    child: Icon(CupertinoIcons.mail, color: CupertinoColors.systemGrey),
                  ),
                  decoration: BoxDecoration(
                    color: CupertinoColors.darkBackgroundGray,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(height: 16),
                CupertinoTextField(
                  controller: _passwordController,
                  placeholder: 'Password',
                  obscureText: true,
                  padding: const EdgeInsets.all(16),
                  prefix: const Padding(
                    padding: EdgeInsets.only(left: 16),
                    child: Icon(CupertinoIcons.padlock, color: CupertinoColors.systemGrey),
                  ),
                  decoration: BoxDecoration(
                    color: CupertinoColors.darkBackgroundGray,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(height: 32),
                if (_isLoading)
                  const CupertinoActivityIndicator()
                else
                  Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton.filled(
                          onPressed: () => _handleAuth(isSignUp: false),
                          child: const Text('Sign In'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          color: CupertinoColors.darkBackgroundGray,
                          onPressed: () => _handleAuth(isSignUp: true),
                          child: const Text('Create Account'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
