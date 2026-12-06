import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:wisata_candi_joacquine/providers/auth_provider.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  String _errorText = '';
  bool _isSignedIn = false;
  bool _obscurePassword = true;

  Future> _retrieveAndDecryptDataFromPrefs(
    Future<SharedPreferences> prefs,
  ) async {
    final sharedPreferences = await prefs;
    final encryptedUsername = sharedPreferences.getString('username') ?? '';
    final encryptedPassword = sharedPreferences.getString('password') ?? '';
    final keyString = sharedPreferences.getString('key') ?? '';
    final ivString = sharedPreferences.getString('iv') ?? '';

    if (encryptedUsername.isEmpty ||
        encryptedPassword.isEmpty ||
        keyString.isEmpty ||
        ivString.isEmpty) {
      return {};
    }

    try {
      final encrypt.Key key = encrypt.Key.fromBase64(keyString);
      final encrypt.IV iv = encrypt.IV.fromBase64(ivString);
      final encrypter = encrypt.Encrypter(encrypt.AES(key));

      final decryptedUsername = encrypter.decrypt64(encryptedUsername, iv: iv);
      final decryptedPassword = encrypter.decrypt64(encryptedPassword, iv: iv);

      return {
        'username': decryptedUsername,
        'password': decryptedPassword,
      };
    } catch (e) {
      debugPrint('Error decrypting credentials: $e');
      return {};
    }
  }

  void _signIn() async {
    try {
      final Future<SharedPreferences> prefsFuture =
          SharedPreferences.getInstance();
      final String enteredUsername = _usernameController.text.trim();
      final String enteredPassword = _passwordController.text.trim();

      debugPrint('Sign in attempt');

      if (enteredUsername.isEmpty || enteredPassword.isEmpty) {
        debugPrint('Username and password cannot be empty');
        setState(() {
          _errorText = 'Nama pengguna dan kata sandi harus diisi.';
        });
        return;
      }

      final SharedPreferences prefs = await prefsFuture;
      final data = await _retrieveAndDecryptDataFromPrefs(prefsFuture);

      if (data.isNotEmpty) {
        final String decryptedUsername = data['username'] ?? '';
        final String decryptedPassword = data['password'] ?? '';

        if (enteredUsername == decryptedUsername &&
            enteredPassword == decryptedPassword) {
          debugPrint('Sign in succeeded');
          setState(() {
            _errorText = '';
            _isSignedIn = true;
          });
          await prefs.setBool('isSignedIn', true);

          if (mounted) {
            context.read<AuthProvider>().signIn(enteredUsername);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.of(context).popUntil((route) => route.isFirst);
              Navigator.pushReplacementNamed(context, '/');
            });
          }
        } else {
          debugPrint('Username or password is incorrect');
          setState(() {
            _errorText = 'Nama pengguna atau kata sandi salah.';
          });
        }
      } else {
        debugPrint('No stored credentials found');
        setState(() {
          _errorText =
              'Pengguna belum terdaftar. Silakan daftar terlebih dahulu.';
        });
      }
    } catch (e) {
      debugPrint('An error occurred: $e');
      setState(() {
        _errorText = 'Terjadi kesalahan saat masuk.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sign In'),
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Pengguna',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Kata Sandi',
                      errorText: _errorText.isNotEmpty ? _errorText : null,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                        icon: Icon(_obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _signIn,
                    child: const Text('Sign In'),
                  ),
                  const SizedBox(height: 10),
                  RichText(
                    text: TextSpan(
                      text: 'Belum punya akun? ',
                      style: const TextStyle(
                          fontSize: 16, color: Colors.deepPurple),
                      children: [
                        TextSpan(
                          text: 'Daftar di sini.',
                          style: const TextStyle(
                            color: Colors.blue,
                            decoration: TextDecoration.underline,
                          ),
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Navigator.pushNamed(context, '/signup');
                            },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
