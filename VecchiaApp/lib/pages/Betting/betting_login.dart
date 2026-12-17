// login_page_scommesse.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Importa Firebase Authentication
import '../../config/app_theme.dart';
import '../../services/player_service.dart'; // Il tuo PlayerService aggiornato
import './betting_page.dart'; // Assicurati di creare questa pagina in seguito

class LoginPageScommesse extends StatefulWidget {
  const LoginPageScommesse({super.key});

  @override
  State<LoginPageScommesse> createState() => _LoginPageScommesseState();
}

class _LoginPageScommesseState extends State<LoginPageScommesse> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final PlayerService _playerService = PlayerService();

  bool _isLoading = false;
  String? _errorMessage; // Per mostrare messaggi di errore di autenticazione

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
        _errorMessage = null; // Resetta il messaggio di errore
      });

      try {
        // 1. Autenticazione con Firebase Authentication
        UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        final User? firebaseUser = userCredential.user;

        if (firebaseUser != null) {
          // 2. Recupera i dati completi del giocatore da Firestore usando l'UID
          final Map<String, dynamic>? loggedInPlayer = await _playerService.getPlayerStream(firebaseUser.uid).first;

          if (mounted) {
            setState(() {
              _isLoading = false;
            });

            if (loggedInPlayer != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Accesso effettuato con successo!')),
              );
              // 3. Naviga alla pagina delle scommesse, passando i dati completi del giocatore
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => BettingPage(loggedInPlayer: loggedInPlayer),
                ),
              );
            } else {
              // Se l'autenticazione ha successo ma i dati del giocatore non sono trovati in Firestore
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Errore: Dati giocatore non trovati. Contatta il supporto.')),
              );
              // Potresti voler disconnettere l'utente da Firebase Auth qui
              await FirebaseAuth.instance.signOut();
            }
          }
        } else {
          // Questo caso dovrebbe essere raro se signInWithEmailAndPassword non lancia eccezioni
          if (mounted) {
            setState(() {
              _isLoading = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Errore sconosciuto durante il login.')),
            );
          }
        }
      } on FirebaseAuthException catch (e) {
        // Gestione degli errori specifici di Firebase Authentication
        String message;
        if (e.code == 'user-not-found') {
          message = 'Nessun utente trovato per questa email.';
        } else if (e.code == 'wrong-password') {
          message = 'Password errata per questa email.';
        } else if (e.code == 'invalid-email') {
          message = 'Formato email non valido.';
        } else {
          message = 'Errore di accesso: ${e.message}';
        }
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = message;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          );
        }
      } catch (e) {
        // Gestione di altri errori generici (es. Firestore)
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Errore durante il login: $e';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Errore durante il login: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Accedi alle Scommesse', // Titolo più specifico
          style: TextStyle(color: AppColors.white),
        ),
        iconTheme: const IconThemeData(color: AppColors.white),
        backgroundColor: AppColors.darkBlue,
        toolbarHeight: 60,
      ),
      body: Container(
        decoration: const BoxDecoration(
          color: AppColors.darkGrey,
        ),
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  // Campo Email
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      labelStyle: const TextStyle(color: AppColors.lightBlue),
                      enabledBorder: OutlineInputBorder(
                        borderSide: const BorderSide(color: AppColors.lightBlue),
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: const BorderSide(color: AppColors.azure),
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      filled: true,
                      fillColor: AppColors.black.withOpacity(0.7),
                      prefixIcon: const Icon(Icons.email, color: AppColors.azure),
                    ),
                    style: const TextStyle(color: AppColors.lightBlue),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Inserisci l\'email';
                      }
                      if (!value.contains('@') || !value.contains('.')) {
                        return 'Inserisci un\'email valida';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  // Campo Password
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      labelStyle: const TextStyle(color: AppColors.lightBlue),
                      enabledBorder: OutlineInputBorder(
                        borderSide: const BorderSide(color: AppColors.lightBlue),
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: const BorderSide(color: AppColors.azure),
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      filled: true,
                      fillColor: AppColors.black.withOpacity(0.7),
                      prefixIcon: const Icon(Icons.lock, color: AppColors.azure),
                    ),
                    style: const TextStyle(color: AppColors.lightBlue),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Inserisci la password';
                      }
                      if (value.length < 6) {
                        return 'La password deve contenere almeno 6 caratteri';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 30),
                  // Messaggio di errore
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 16),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  // Pulsante di login
                  _isLoading
                      ? const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(AppColors.azure),
                        )
                      : ElevatedButton(
                          onPressed: _login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.azure,
                            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30.0),
                            ),
                          ),
                          child: const Text(
                            'Accedi',
                            style: TextStyle(fontSize: 18, color: AppColors.black),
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
