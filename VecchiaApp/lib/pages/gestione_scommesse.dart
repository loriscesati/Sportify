import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart'; // Per FilteringTextInputFormatter
import '../../config/app_theme.dart'; // Assicurati che il percorso sia corretto
import '../../services/player_service.dart'; // Importa PlayerService

class GestioneScommessePage extends StatefulWidget {
  const GestioneScommessePage({super.key});

  @override
  State<GestioneScommessePage> createState() => _GestioneScommessePageState();
}

class _GestioneScommessePageState extends State<GestioneScommessePage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final PlayerService _playerService = PlayerService();

  // Controller per i campi modificabili delle quote
  final TextEditingController _houseEdgePercentageController = TextEditingController();
  final TextEditingController _historicalEloAdjustmentController = TextEditingController();
  final TextEditingController _recencyDecayFactorController = TextEditingController();

  // Mappa per i controller delle lire di tutti i giocatori
  final Map<String, TextEditingController> _playerLireControllers = {};

  // Chiave per il form per la validazione dei parametri delle quote
  final _configFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _houseEdgePercentageController.dispose();
    _historicalEloAdjustmentController.dispose();
    _recencyDecayFactorController.dispose();
    // Dispone tutti i controller delle lire dei giocatori
    _playerLireControllers.forEach((key, controller) => controller.dispose());
    super.dispose();
  }

  void _showSnackBar(String message, {Color color = AppColors.azure}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
        ),
      );
    }
  }

  Future<void> _saveConfig() async {
    if (!_configFormKey.currentState!.validate()) {
      _showSnackBar('Correggi gli errori nei campi della configurazione quote prima di salvare.', color: AppColors.red);
      return;
    }

    try {
      final double houseEdge = double.parse(_houseEdgePercentageController.text);
      final double historicalAdj = double.parse(_historicalEloAdjustmentController.text);
      final double recencyFactor = double.parse(_recencyDecayFactorController.text);

      await _firestore.collection('banco').doc('stats').set({
        'houseEdgePercentage': houseEdge,
        'historicalEloAdjustment': historicalAdj,
        'recencyDecayFactor': recencyFactor,
      }, SetOptions(merge: true)); // Usa merge per non sovrascrivere altri campi

      _showSnackBar('Configurazione quote salvata con successo!');
    } catch (e) {
      _showSnackBar('Errore durante il salvataggio della configurazione: $e', color: AppColors.red);
      debugPrint('Errore salvataggio config: $e');
    }
  }

  Future<void> _updatePlayerLire(String playerId) async {
    final TextEditingController? controller = _playerLireControllers[playerId];
    if (controller == null) {
      _showSnackBar('Controller lire non trovato per il giocatore.', color: AppColors.red);
      return;
    }

    final int? newLire = int.tryParse(controller.text);
    if (newLire == null || newLire < 0) {
      _showSnackBar('Inserisci un valore valido per le lire (numero intero non negativo).', color: AppColors.red);
      return;
    }

    try {
      await _playerService.updatePlayerLire(playerId, newLire);
      _showSnackBar('Lire del giocatore $playerId aggiornate con successo!');
    } catch (e) {
      _showSnackBar('Errore durante l\'aggiornamento delle lire per $playerId: $e', color: AppColors.red);
      debugPrint('Errore aggiornamento lire per $playerId: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestione Scommesse', style: TextStyle(color: AppColors.white)),
        backgroundColor: AppColors.azure,
        toolbarHeight: 60,
        iconTheme: const IconThemeData(color: AppColors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Sezione Parametri di Calibrazione Quote e Statistiche del Banco ---
            StreamBuilder<DocumentSnapshot>(
              stream: _firestore.collection('banco').doc('stats').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(child: Text('Errore nel caricamento dei dati del banco: ${snapshot.error}', style: const TextStyle(color: AppColors.red)));
                } else if (!snapshot.hasData || !snapshot.data!.exists) {
                  // Se il documento non esiste, inizializza i controller con i valori di default
                  _houseEdgePercentageController.text = '0.05';
                  _historicalEloAdjustmentController.text = '50.0';
                  _recencyDecayFactorController.text = '0.05';
                  return _buildBancoStatsAndConfig(null); // Passa null per indicare che non ci sono dati
                } else {
                  final data = snapshot.data!.data() as Map<String, dynamic>;
                  
                  // Inizializza i controller con i dati di Firebase solo se non sono già stati modificati
                  if (!_houseEdgePercentageController.text.contains('.')) {
                    _houseEdgePercentageController.text = (data['houseEdgePercentage'] as num?)?.toStringAsFixed(2) ?? '0.05';
                  }
                  if (!_historicalEloAdjustmentController.text.contains('.')) {
                    _historicalEloAdjustmentController.text = (data['historicalEloAdjustment'] as num?)?.toStringAsFixed(1) ?? '50.0';
                  }
                  if (!_recencyDecayFactorController.text.contains('.')) {
                    _recencyDecayFactorController.text = (data['recencyDecayFactor'] as num?)?.toStringAsFixed(2) ?? '0.05';
                  }
                  
                  return _buildBancoStatsAndConfig(data);
                }
              },
            ),
            
            const SizedBox(height: 40),
            const Divider(color: AppColors.lightBlue, thickness: 1.0),
            const SizedBox(height: 20),

            // --- Sezione Tutti gli Utenti Registrati ---
            const Text(
              'Tutti gli Utenti Registrati:',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.azure),
            ),
            const SizedBox(height: 15),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: _playerService.getAllPlayersStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(child: Text('Errore nel caricamento degli utenti: ${snapshot.error}', style: const TextStyle(color: AppColors.red)));
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('Nessun utente registrato.', style: TextStyle(color: AppColors.white)));
                } else {
                  final List<Map<String, dynamic>> players = snapshot.data!;
                  return Column(
                    children: players.map((player) {
                      final String playerId = player['id'];
                      final String playerName = '${player['nome'] ?? 'N/A'} ${player['cognome'] ?? 'N/A'}';
                      final int playerLire = (player['lire'] as int?) ?? 0;

                      // Inizializza il controller se non esiste già
                      if (!_playerLireControllers.containsKey(playerId)) {
                        _playerLireControllers[playerId] = TextEditingController(text: playerLire.toString());
                      } else {
                        // Aggiorna il testo del controller solo se il valore è cambiato e l'utente non sta digitando
                        if (int.tryParse(_playerLireControllers[playerId]!.text) != playerLire) {
                           _playerLireControllers[playerId]!.text = playerLire.toString();
                        }
                      }

                      return Card(
                        color: AppColors.darkBlueVariant,
                        margin: const EdgeInsets.symmetric(vertical: 8.0),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                playerName,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.gold),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildEditableTextField(
                                      controller: _playerLireControllers[playerId]!,
                                      labelText: 'Lire',
                                      hintText: 'Quantità di Lire',
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                      validator: (value) {
                                        if (value == null || value.isEmpty) return 'Campo richiesto';
                                        final int? val = int.tryParse(value);
                                        if (val == null || val < 0) return 'Inserisci un valore numerico non negativo';
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.azure,
                                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20.0),
                                      ),
                                    ),
                                    onPressed: () => _updatePlayerLire(playerId),
                                    child: const Text('Aggiorna', style: TextStyle(color: AppColors.black)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBancoStatsAndConfig(Map<String, dynamic>? data) {
    final double guadagno = (data?['Guadagno'] as num?)?.toDouble() ?? 0.0;
    final int importoTotaleScommesso = (data?['ImportoTotaleScommesso'] as int?) ?? 0;
    final double mediaGuadagno = (data?['MediaGuadagno'] as num?)?.toDouble() ?? 0.0;
    final int totalScommesseRisolte = (data?['TotalScommesseRisolte'] as int?) ?? 0;

    return Form(
      key: _configFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // --- Statistiche non modificabili del Banco ---
          const Text(
            'Statistiche del Banco:',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.azure),
          ),
          const SizedBox(height: 15),
          _buildInfoTile('Guadagno Totale del Banco', '${guadagno.toStringAsFixed(2)} Lire'),
          _buildInfoTile('Importo Totale Scommesso', '$importoTotaleScommesso Lire'),
          _buildInfoTile('Media Guadagno per Scommessa', '${mediaGuadagno.toStringAsFixed(2)} Lire'),
          _buildInfoTile('Totale Scommesse Risolte', '$totalScommesseRisolte'),
          const SizedBox(height: 30),

          const Text(
            'Parametri di Calibrazione Quote:',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.lightBlue),
          ),
          const SizedBox(height: 15),

          // --- Parametri modificabili delle Quote ---
          _buildEditableTextField(
            controller: _houseEdgePercentageController,
            labelText: 'Margine della Casa',
            hintText: 'Es. 0.05 per 5%',
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')), // Permette numeri decimali
            ],
            validator: (value) {
              if (value == null || value.isEmpty) return 'Campo richiesto';
              final double? val = double.tryParse(value);
              if (val == null || val < 0 || val > 1) return 'Inserisci un valore tra 0.00 e 1.00';
              return null;
            },
          ),
          const SizedBox(height: 15),
          _buildEditableTextField(
            controller: _historicalEloAdjustmentController,
            labelText: 'Peso % tra elo e storico',
            hintText: 'Es. 50.0',
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')), // Permette numeri decimali
            ],
            validator: (value) {
              if (value == null || value.isEmpty) return 'Campo richiesto';
              final double? val = double.tryParse(value);
              if (val == null || val < 0) return 'Inserisci un valore numerico non negativo';
              return null;
            },
          ),
          const SizedBox(height: 15),
          _buildEditableTextField(
            controller: _recencyDecayFactorController,
            labelText: 'Fattore di decadimento per storico',
            hintText: 'Es. 0.05',
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$')), // Permette numeri decimali
            ],
            validator: (value) {
              if (value == null || value.isEmpty) return 'Campo richiesto';
              final double? val = double.tryParse(value);
              if (val == null || val < 0 || val > 1) return 'Inserisci un valore tra 0.00 e 1.00';
              return null;
            },
          ),
          const SizedBox(height: 30),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.azure,
              padding: const EdgeInsets.symmetric(vertical: 15.0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30.0),
              ),
            ),
            onPressed: _saveConfig,
            child: const Text(
              'Salva Modifiche Configurazione Quote',
              style: TextStyle(color: AppColors.black, fontSize: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.white),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 18, color: AppColors.lightBlue),
          ),
          const Divider(color: AppColors.lightBlue, thickness: 0.5),
        ],
      ),
    );
  }

  Widget _buildEditableTextField({
    required TextEditingController controller,
    required String labelText,
    String? hintText,
    TextInputType keyboardType = TextInputType.text, // Default a text
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        labelStyle: const TextStyle(color: AppColors.lightBlue),
        hintStyle: TextStyle(color: AppColors.white.withOpacity(0.6)),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.lightBlue),
          borderRadius: BorderRadius.circular(10.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.azure, width: 2.0),
          borderRadius: BorderRadius.circular(10.0),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.red, width: 2.0),
          borderRadius: BorderRadius.circular(10.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: AppColors.red, width: 2.0),
          borderRadius: BorderRadius.circular(10.0),
        ),
        filled: true,
        fillColor: AppColors.black.withOpacity(0.7),
      ),
      style: const TextStyle(color: AppColors.white),
      validator: validator,
    );
  }
}
