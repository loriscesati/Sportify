import 'package:flutter/material.dart';
import '../../services/player_service.dart';
import '../../config/app_theme.dart';
import '../../utils/enum.dart'; // Importa il file enum.dart

class ClassificaPage extends StatefulWidget {
  final String selectedSport; // Parametro per lo sport selezionato (es. 'tennis', 'carte')

  const ClassificaPage({super.key, required this.selectedSport});

  @override
  State<ClassificaPage> createState() => _ClassificaPageState();
}

class _ClassificaPageState extends State<ClassificaPage> {
  final PlayerService _playerService = PlayerService();

  // Lista dei giochi di carte disponibili (derivata dall'enum CardGame)
  late final List<CardGame> _cardGames;
  
  // Gioco di carte selezionato quando widget.selectedSport è 'carte'
  CardGame? _selectedCardGameSport;

  @override
  void initState() {
    super.initState();

    // Inizializza la lista dei giochi di carte dall'enum CardGame
    _cardGames = CardGame.values;
    
    // Se lo sport selezionato è 'carte', imposta il gioco di carte predefinito
    if (widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _cardGames.isNotEmpty) {
      _selectedCardGameSport = _cardGames.first;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determina la chiave dello sport da usare per il ranking
    // Se lo sport passato è 'carte' e un gioco di carte è selezionato, usa la chiave del gioco di carte.
    // Altrimenti, usa la chiave dello sport selezionato.
    final String sportKeyForRanking = widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _selectedCardGameSport != null
        ? getCardGameFirestoreKey(_selectedCardGameSport!)
        : widget.selectedSport.toLowerCase();

    // Determina il nome da visualizzare nell'AppBar
    final String appBarTitle = widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _selectedCardGameSport != null
        ? getCardGameDisplayName(_selectedCardGameSport!)
        : getSportDisplayString(widget.selectedSport);

    return Scaffold(
      // Aggiunge uno sfondo con gradiente per un aspetto più moderno
      body: Container(
        decoration: const BoxDecoration(
          color: AppColors.darkGrey
        ),
        child: Column(
          children: [
            AppBar(
              // Aggiornato il titolo per includere lo sport selezionato
              title: Text(
                'Classifica $appBarTitle', 
                style: const TextStyle(color: AppColors.white),
              ),
              backgroundColor: AppColors.darkBlue,
              toolbarHeight: 60,
              iconTheme: const IconThemeData(color: AppColors.white),
            ),
            // Dropdown per la selezione del gioco di carte se lo sport è 'carte'
            if (widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte))
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Seleziona il gioco di carte:',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.lightBlue),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<CardGame>(
                      value: _selectedCardGameSport,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.black.withOpacity(0.7),
                        enabledBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: AppColors.lightBlue),
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: AppColors.azure),
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                      ),
                      dropdownColor: AppColors.black,
                      style: const TextStyle(color: AppColors.white, fontSize: 16),
                      items: _cardGames.map((CardGame game) {
                        return DropdownMenuItem<CardGame>(
                          value: game,
                          child: Text(getCardGameDisplayName(game), style: const TextStyle(color: AppColors.white)),
                        );
                      }).toList(),
                      onChanged: (CardGame? newValue) {
                        setState(() {
                          _selectedCardGameSport = newValue;
                        });
                      },
                    ),
                  ],
                ),
              ),
            Expanded(
              // Ora ascolta lo stream di TUTTI i giocatori
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _playerService.getAllPlayersStream(), // Usa getAllPlayersStream
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: AppColors.azure));
                  } else if (snapshot.hasError) {
                    debugPrint('Errore nello StreamBuilder per la classifica: ${snapshot.error}');
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Errore nel caricamento della classifica: ${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.red, fontSize: 16),
                        ),
                      ),
                    );
                  } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Nessun giocatore disponibile. Aggiungine alcuni!',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.white, fontSize: 18),
                        ),
                      ),
                    );
                  } else {
                    // Ottiene la lista di tutti i giocatori
                    List<Map<String, dynamic>> allPlayers = snapshot.data!;

                    // Filtra i giocatori che hanno un punteggio per lo sport/gioco di carte selezionato
                    List<Map<String, dynamic>> playersWithScore = allPlayers.where((player) {
                      return player['sport_details'] != null &&
                             player['sport_details'][sportKeyForRanking] != null &&
                             player['sport_details'][sportKeyForRanking]['punteggio'] != null;
                    }).toList();

                    // Se non ci sono giocatori con punteggi per lo sport selezionato, mostra un messaggio specifico
                    if (playersWithScore.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            'Nessun giocatore disponibile per la classifica di ${getSportDisplayString(sportKeyForRanking)}.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.white, fontSize: 18),
                          ),
                        ),
                      );
                    }

                    // Ordina la lista filtrata in base al punteggio dello sport selezionato
                    playersWithScore.sort((a, b) {
                      final scoreA = (a['sport_details']?[sportKeyForRanking]?['punteggio'] ?? 0) as int;
                      final scoreB = (b['sport_details']?[sportKeyForRanking]?['punteggio'] ?? 0) as int;
                      return scoreB.compareTo(scoreA); // Ordine decrescente (dal più alto al più basso)
                    });

                    return ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: playersWithScore.length, // Mostra solo i giocatori con punteggio per lo sport selezionato
                      itemBuilder: (context, index) {
                        final player = playersWithScore[index];
                        final String playerName = '${player['nome'] ?? 'N/A'} ${player['cognome'] ?? ''}';
                        final String playerScore = (player['sport_details']?[sportKeyForRanking]?['punteggio'] ?? 0).toString();

                        // Colori di default per tutte le card
                        Color defaultCardColor = AppColors.darkGrey.withOpacity(0.8);
                        Color defaultTextColor = AppColors.white;
                        
                        // Inizializza i colori del CircleAvatar
                        Color circleAvatarBgColor;
                        Color circleAvatarTextColor;

                        List<BoxShadow>? rankShadows;
                        IconData? rankIcon;

                        switch (index) {
                          case 0:
                            rankShadows = [
                              BoxShadow(
                                color: AppColors.gold.withOpacity(0.5),
                                blurRadius: 4.0,
                                spreadRadius: 1.0,
                              )
                            ];
                            rankIcon = Icons.emoji_events;
                            circleAvatarBgColor = AppColors.gold;
                            circleAvatarTextColor = AppColors.darkGrey;
                            break;
                          case 1:
                            rankShadows = [
                              BoxShadow(
                                color: AppColors.silver.withOpacity(0.5),
                                blurRadius: 4.0,
                                spreadRadius: 1.0,
                              )
                            ];
                            rankIcon = Icons.military_tech;
                            circleAvatarBgColor = AppColors.silver;
                            circleAvatarTextColor = AppColors.darkGrey;
                            break;
                          case 2:
                            rankShadows = [
                              BoxShadow(
                                color: AppColors.bronze.withOpacity(0.5),
                                blurRadius: 4.0,
                                spreadRadius: 1.0,
                              )
                            ];
                            rankIcon = Icons.star;
                            circleAvatarBgColor = AppColors.bronze;
                            circleAvatarTextColor = AppColors.darkGrey;
                            break;
                          default:
                            rankIcon = Icons.person;
                            circleAvatarBgColor = AppColors.white; // Bianco per non podio
                            circleAvatarTextColor = AppColors.darkGrey; // Testo scuro su bianco
                        }

                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 8.0),
                          decoration: BoxDecoration(
                            color: defaultCardColor, // Colore di sfondo della card
                            borderRadius: BorderRadius.circular(15.0),
                            boxShadow: rankShadows, // Applica l'ombra condizionale
                          ),
                          child: Card(
                            color: AppColors.darkBlueVariant, // Rendi la card trasparente per mostrare il colore del container
                            elevation: 0, // Nessuna elevazione di default dalla Card
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 15.0),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: circleAvatarBgColor,
                                    child: Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        color: circleAvatarTextColor,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          playerName,
                                          style: TextStyle(
                                            color: defaultTextColor,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          'Punteggio: $playerScore',
                                          style: TextStyle(color: defaultTextColor.withOpacity(0.8), fontSize: 15),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    rankIcon,
                                    color: defaultTextColor,
                                    size: 25,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Per eseguire questo esempio, puoi usarlo come corpo di un MaterialApp
void main() {
  // Assicurati di aver inizializzato Firebase nella tua app prima di eseguire questo.
  // Esempio:
  // WidgetsFlutterBinding.ensureInitialized();
  // await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Classifica Giocatori',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        fontFamily: 'Inter',
        useMaterial3: true,
      ),
      home: const ClassificaPage(selectedSport: 'carte'), // Esempio di sport 'carte'
    );
  }
}
