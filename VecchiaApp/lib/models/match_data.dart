/// Rappresenta la struttura dei dati di una partita da salvare su Firestore.
class MatchData {
  final String sport; // Il gioco di carte specifico (es. 'Scopa', 'Briscola')
  final String type;  // Il tipo di partita: 'ffa' (tutti contro tutti) o 'team' (doppio)
  
  // Per il tipo 'team' (doppio): contiene gli ID dei 2 giocatori del Team 1.
  // Per il tipo 'ffa' (tutti contro tutti): contiene l'ID del singolo giocatore vincitore.
  final List<String> team1; 
  
  // Per il tipo 'team' (doppio): contiene gli ID dei 2 giocatori del Team 2.
  // Per il tipo 'ffa' (tutti contro tutti): contiene gli ID di tutti i giocatori perdenti individualmente.
  final List<String> team2; 
  
  final String finalScore; // I punteggi finali di tutti i giocatori (es. "player1Id:score1,player2Id:score2,...")
  final String date;       // Data della partita (formato YYYY-MM-DD)
  final String winner;     // Identificatore del vincitore: 'Team1', 'Team2' o l'ID del giocatore vincitore (per FFA)
  final int eloDelta;      // La variazione di Elo calcolata per il vincitore

  MatchData({
    required this.sport,
    required this.type,
    required this.team1,
    required this.team2,
    required this.finalScore,
    required this.date,
    required this.winner,
    required this.eloDelta,
  });

  /// Getter per accedere ai giocatori perdenti individualmente in modalità FFA.
  /// Restituisce la lista di ID dei giocatori perdenti se il tipo è 'ffa',
  /// altrimenti restituisce una lista vuota.
  List<String> get individualLosers {
    if (type == 'ffa') {
      return team2; // In FFA, team2 contiene tutti i giocatori perdenti individualmente
    }
    return []; // Non applicabile per il tipo 'team'
  }

  /// Converte l'istanza di MatchData in una mappa JSON.
  Map<String, dynamic> toJson() {
    return {
      'sport': sport,
      'type': type,
      'team1': team1,
      'team2': team2,
      'final_score': finalScore, // Mantenuta la chiave 'final_score'
      'date': date,
      'winner': winner,
      'eloDelta': eloDelta,
    };
  }

  /// Crea un'istanza di MatchData da una mappa JSON.
  factory MatchData.fromJson(Map<String, dynamic> json) {
    return MatchData(
      sport: json['sport'] as String,
      type: json['type'] as String,
      team1: List<String>.from(json['team1'] as List),
      team2: List<String>.from(json['team2'] as List),
      finalScore: json['final_score'] as String, // Mantenuta la chiave 'final_score'
      date: json['date'] as String,
      winner: json['winner'] as String,
      eloDelta: json['eloDelta'] as int, // Cast come int non-nullable
    );
  }
}
