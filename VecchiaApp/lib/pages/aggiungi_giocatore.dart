// aggiungi_giocatore_page.dart
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Importa Firebase Authentication
import '../config/app_theme.dart'; // Importa per i colori e il tema
import '../services/player_service.dart';
import '../utils/app_routes.dart'; // Importa le rotte dell'app

class AggiungiGiocatorePage extends StatefulWidget {
  const AggiungiGiocatorePage({super.key});

  @override
  State<AggiungiGiocatorePage> createState() => _AggiungiGiocatorePageState();
}

class _AggiungiGiocatorePageState extends State<AggiungiGiocatorePage> {
  final _formKey = GlobalKey<FormState>();
  final _mailController = TextEditingController();
  final _nomeController = TextEditingController();
  final _cognomeController = TextEditingController();
  final _passwordController = TextEditingController();
  DateTime _dataNascita = DateTime.now();

  String _manoPreferita = 'Destra';
  String _colpoPreferitoPingPong = 'Dritto top spin';
  String _colpoPreferitoTennis = 'Dritto top spin';
  String _ruoloPreferitoCalcetto = 'Attaccante';
  String _piedePreferitoCalcetto = 'Destro';

  // Nuovo: Stato per il checkbox di accettazione termini
  bool _agreedToTerms = false;

  final List<String> _colpiRacchetta = const [
    'Dritto top spin', 'Rovescio top spin', 'Dritto back spin',
    'Rovescio back spin', 'Smash', 'Drop shot', 'Dritto inside in',
    'Dritto inside out', 'Rovescio inside in', 'Rovescio inside out',
    'Rovescio in salto', 'Rovescio a due mani', 'Dritto a due mani',
    'Servizio', 'Demi-volée', 'Tweener',
  ];

  final List<String> _ruoliCalcetto = const [
    'Attaccante', 'Difensore', 'Centrocampista', 'Portiere',
  ];

  final List<String> _piediCalcetto = const [
    'Destro', 'Sinistro', 'Ambidestro',
  ];

  final PlayerService _playerService = PlayerService();

  bool _isSubmitting = false;
  String? _errorMessage; // Per mostrare errori di autenticazione

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _mailController.dispose();
    _nomeController.dispose();
    _cognomeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submitForm() async {
    if (_isSubmitting) return;

    // Valida il form, inclusi i campi testuali e il checkbox
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isSubmitting = true;
        _errorMessage = null; // Resetta il messaggio di errore
      });

      try {
        // 1. Registrazione dell'utente con Firebase Authentication
        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _mailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        // Ottieni l'UID dell'utente appena registrato
        String uid = userCredential.user!.uid;

        // 2. Salva i dati aggiuntivi dell'utente su Firestore
        Map<String, dynamic> nuovoGiocatoreData = {
          'mail': _mailController.text.trim(),
          'nome': _nomeController.text.trim(),
          'cognome': _cognomeController.text.trim(),
          // NON salvare la password direttamente in Firestore per sicurezza
          'dataNascita': _dataNascita.toIso8601String().substring(0, 10),
          'manoPreferita': _manoPreferita,
          'piedePreferito': _piedePreferitoCalcetto,
          'lire': 1936,
          'colpoPreferitoTennis': _colpoPreferitoTennis,
          'colpoPreferitoPingPong': _colpoPreferitoPingPong,
          'ruoloPreferitoCalcetto': _ruoloPreferitoCalcetto,
        };

        // Usa il PlayerService per aggiungere i dati, passando l'UID
        await _playerService.addPlayer(uid, nuovoGiocatoreData);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Giocatore aggiunto e registrato con successo!')),
          );

          // Pulisci i campi del form dopo il successo
          _mailController.clear();
          _nomeController.clear();
          _cognomeController.clear();
          _passwordController.clear();

          setState(() {
            _dataNascita = DateTime.now();
            _manoPreferita = 'Destra';
            _colpoPreferitoPingPong = 'Dritto top spin';
            _colpoPreferitoTennis = 'Dritto top spin';
            _ruoloPreferitoCalcetto = 'Attaccante';
            _piedePreferitoCalcetto = 'Destro';
            _agreedToTerms = false; // Resetta il checkbox
          });

          Navigator.pushNamedAndRemoveUntil(
            context,
            '/',
            (Route<dynamic> route) => false,
          );
        }
      } on FirebaseAuthException catch (e) {
        // Gestione degli errori specifici di Firebase Authentication
        String message;
        if (e.code == 'weak-password') {
          message = 'La password fornita è troppo debole.';
        } else if (e.code == 'email-already-in-use') {
          message = 'Esiste già un account con questa email.';
        } else {
          message = 'Errore di autenticazione: ${e.message}';
        }
        setState(() {
          _errorMessage = message;
        });
      } catch (error) {
        // Gestione di altri errori (es. Firestore)
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    'Errore durante il salvataggio del giocatore: $error')),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
          });
        }
      }
    } else {
      // Mostra un messaggio se il form non è valido
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Per favore, correggi gli errori nel form.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aggiungi giocatore', style: TextStyle(color: AppColors.white)),
        backgroundColor: AppColors.darkBlue,
        toolbarHeight: 60,
        iconTheme: const IconThemeData(color: AppColors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Campo Nome
              _buildTextField(
                controller: _nomeController,
                labelText: 'Nome',
                icon: Icons.person,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Inserisci il nome';
                  }
                  if (value.length < 3) {
                    return 'Il nome deve contenere almeno 3 caratteri';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Campo Cognome
              _buildTextField(
                controller: _cognomeController,
                labelText: 'Cognome',
                icon: Icons.person,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Inserisci il cognome';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Campo Mail (usato per l'autenticazione)
              _buildTextField(
                controller: _mailController,
                labelText: 'Mail',
                icon: Icons.email,
                keyboardType: TextInputType.emailAddress, // Tastiera email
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

              // Campo Data di Nascita
              _buildDatePickerField(),
              const SizedBox(height: 20),

              // Campo Password
              _buildPasswordField(
                controller: _passwordController,
                labelText: 'Password',
                icon: Icons.lock,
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
              const SizedBox(height: 35),

              // Campo Mano Preferita
              _buildDropdownField<String>(
                value: _manoPreferita,
                labelText: 'Mano Preferita',
                icon: Icons.front_hand,
                items: const ['Destra', 'Sinistra'],
                onChanged: (newValue) {
                  setState(() {
                    _manoPreferita = newValue!;
                  });
                },
              ),
              const SizedBox(height: 20),

              // Campo Piede Preferito (Calcetto)
              _buildDropdownField<String>(
                value: _piedePreferitoCalcetto,
                labelText: 'Piede Preferito',
                icon: Icons.run_circle_outlined,
                items: _piediCalcetto,
                onChanged: (newValue) {
                  setState(() {
                    _piedePreferitoCalcetto = newValue!;
                  });
                },
              ),
              const SizedBox(height: 35),

              // Campo Colpo Preferito (Tennis)
              _buildDropdownField<String>(
                value: _colpoPreferitoTennis,
                labelText: 'Colpo Preferito (Tennis)',
                icon: Icons.sports_tennis,
                items: _colpiRacchetta,
                onChanged: (newValue) {
                  setState(() {
                    _colpoPreferitoTennis = newValue!;
                  });
                },
              ),
              const SizedBox(height: 20),

              // Campo Colpo Preferito (Ping-Pong)
              _buildDropdownField<String>(
                value: _colpoPreferitoPingPong,
                labelText: 'Colpo Preferito (Ping-Pong)',
                icon: Icons.sports_golf,
                items: _colpiRacchetta,
                onChanged: (newValue) {
                  setState(() {
                    _colpoPreferitoPingPong = newValue!;
                  });
                },
              ),
              const SizedBox(height: 20),

              // Campo Ruolo Preferito (Calcetto)
              _buildDropdownField<String>(
                value: _ruoloPreferitoCalcetto,
                labelText: 'Ruolo Preferito (Calcetto)',
                icon: Icons.sports_soccer,
                items: _ruoliCalcetto,
                onChanged: (newValue) {
                  setState(() {
                    _ruoloPreferitoCalcetto = newValue!;
                  });
                },
              ),
              const SizedBox(height: 35),

              // Nuovo: Checkbox per accettazione termini
              FormField<bool>(
                initialValue: _agreedToTerms,
                validator: (value) {
                  if (value == null || !value) {
                    return 'Devi accettare i termini per continuare.';
                  }
                  return null;
                },
                builder: (FormFieldState<bool> state) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            value: _agreedToTerms,
                            onChanged: (bool? newValue) {
                              setState(() {
                                _agreedToTerms = newValue ?? false;
                                state.didChange(newValue); // Aggiorna lo stato del FormField
                              });
                            },
                            activeColor: AppColors.azure,
                            checkColor: AppColors.white,
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () async {
                                // Naviga alla pagina Disclaimer
                                await Navigator.pushNamed(context, AppRoutes.disclaimer);
                              },
                              child: RichText(
                                text: TextSpan(
                                  style: const TextStyle(
                                    color: AppColors.lightBlue,
                                    fontSize: 14,
                                  ),
                                  children: [
                                    const TextSpan(
                                      text: 'Accetto i ',
                                    ),
                                    TextSpan(
                                      text: 'Diritti, Responsabilità e Privacy',
                                      style: TextStyle(
                                        color: AppColors.azure, // Colore per il link
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: '.',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (state.hasError)
                        Padding(
                          padding: const EdgeInsets.only(left: 12.0, top: 4.0),
                          child: Text(
                            state.errorText!,
                            style: const TextStyle(color: AppColors.red, fontSize: 12),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),

              // Messaggio di errore (se presente)
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),

              // Pulsante Aggiungi Giocatore
              Padding(
                padding: const EdgeInsets.only(bottom: 20.0),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.azure,
                    padding: const EdgeInsets.symmetric(vertical: 15.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30.0),
                    ),
                  ),
                  onPressed: _isSubmitting ? null : _submitForm,
                  child: _isSubmitting
                      ? const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(AppColors.white),
                        )
                      : const Text(
                          'Aggiungi Giocatore',
                          style: TextStyle(color: AppColors.black, fontSize: 18),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: labelText,
        labelStyle: const TextStyle(color: AppColors.lightBlue),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.lightBlue),
          borderRadius: BorderRadius.circular(10.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.azure),
          borderRadius: BorderRadius.circular(10.0),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.red),
          borderRadius: BorderRadius.circular(10.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.red),
          borderRadius: BorderRadius.circular(10.0),
        ),
        filled: true,
        fillColor: AppColors.black.withOpacity(0.7),
        prefixIcon: Icon(icon, color: AppColors.azure),
      ),
      style: const TextStyle(color: AppColors.lightBlue),
      validator: validator,
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: true,
      decoration: InputDecoration(
        labelText: labelText,
        labelStyle: const TextStyle(color: AppColors.lightBlue),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.lightBlue),
          borderRadius: BorderRadius.circular(10.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.azure),
          borderRadius: BorderRadius.circular(10.0),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.red),
          borderRadius: BorderRadius.circular(10.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.red),
          borderRadius: BorderRadius.circular(10.0),
        ),
        filled: true,
        fillColor: AppColors.black.withOpacity(0.7),
        prefixIcon: Icon(icon, color: AppColors.azure),
      ),
      style: const TextStyle(color: AppColors.lightBlue),
      validator: validator,
    );
  }

  Widget _buildDatePickerField() {
    return InkWell(
      onTap: () async {
        DateTime? pickedDate = await showDatePicker(
          context: context,
          initialDate: _dataNascita,
          firstDate: DateTime(1900),
          lastDate: DateTime.now(),
          builder: (BuildContext context, Widget? child) {
            return Theme(
              data: ThemeData.dark().copyWith(
                colorScheme: const ColorScheme.dark(
                  primary: AppColors.azure,
                  onPrimary: AppColors.black,
                  surface: AppColors.darkGrey,
                  onSurface: AppColors.lightBlue,
                ),
              ),
              child: child ?? const SizedBox(),
            );
          },
        );
        if (pickedDate != null && pickedDate != _dataNascita) {
          setState(() {
            _dataNascita = pickedDate;
          });
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Data di Nascita',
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
          prefixIcon: const Icon(Icons.calendar_today, color: AppColors.azure),
        ),
        child: Text(
          '${_dataNascita.day}/${_dataNascita.month}/${_dataNascita.year}',
          style: const TextStyle(color: AppColors.lightBlue, fontSize: 16),
        ),
      ),
    );
  }

  Widget _buildDropdownField<T>({
    required T value,
    required String labelText,
    required IconData icon,
    required List<T> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: labelText,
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
        prefixIcon: Icon(icon, color: AppColors.azure),
      ),
      dropdownColor: AppColors.black,
      style: const TextStyle(color: AppColors.lightBlue),
      items: items.map<DropdownMenuItem<T>>((T itemValue) {
        return DropdownMenuItem<T>(
          value: itemValue,
          child: Text(itemValue.toString()),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }
}
