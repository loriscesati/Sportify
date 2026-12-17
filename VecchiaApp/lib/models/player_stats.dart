class PlayerStats {
  final String playerId;
  final String playerName;
  int currentElo; // Questo verrà letto direttamente dal punteggio del giocatore

  // Campi che verranno calcolati e salvati in Firestore
  int rank;
  int gamesPlayed;
  int wins;
  int decisiveWins; // Vittorie con distacco > 4
  int totalPointsScored;
  int totalPointsConceded;
  // Campi intermedi per il calcolo dei rating di attacco/difesa
  int totalWinningScoreDifference; // Somma degli scarti positivi nelle vittorie
  int totalLosingScoreDifference; // Somma degli scarti negativi nelle sconfitte

  // Campi derivati (calcolati dal PlayerService e salvati)
  double winRate; // Forza
  double decisiveWinRate; // Decisività
  double attackRating; // Attacco (media punti di scarto nelle vittorie)
  double defenseRating; // Difesa (media punti di scarto nelle sconfitte)

  PlayerStats({
    required this.playerId,
    required this.playerName,
    required this.currentElo,
    this.rank = 0,
    this.gamesPlayed = 0,
    this.wins = 0,
    this.decisiveWins = 0,
    this.totalPointsScored = 0,
    this.totalPointsConceded = 0,
    this.totalWinningScoreDifference = 0,
    this.totalLosingScoreDifference = 0,
    this.winRate = 0.0,
    this.decisiveWinRate = 0.0,
    this.attackRating = 0.0,
    this.defenseRating = 0.0,
  });

  // Factory constructor per creare PlayerStats da dati Firestore.
  // Legge tutti i campi pre-calcolati dal database.
  factory PlayerStats.fromFirestore(String playerId, String playerName, Map<String, dynamic> data) {
    return PlayerStats(
      playerId: playerId,
      playerName: playerName,
      currentElo: (data['punteggio'] ?? 500) as int,
      rank: (data['rank'] ?? 0) as int,
      gamesPlayed: (data['games_played'] ?? 0) as int,
      wins: (data['wins'] ?? 0) as int,
      decisiveWins: (data['decisive_wins'] ?? 0) as int,
      totalPointsScored: (data['total_points_scored'] ?? 0) as int,
      totalPointsConceded: (data['total_points_conceded'] ?? 0) as int,
      totalWinningScoreDifference: (data['total_winning_score_difference'] ?? 0) as int,
      totalLosingScoreDifference: (data['total_losing_score_difference'] ?? 0) as int,
      winRate: (data['win_rate'] is int) ? (data['win_rate'] as int).toDouble() : (data['win_rate'] ?? 0.0) as double,
      decisiveWinRate: (data['decisive_win_rate'] is int) ? (data['decisive_win_rate'] as int).toDouble() : (data['decisive_win_rate'] ?? 0.0) as double,
      attackRating: (data['attack_rating'] is int) ? (data['attack_rating'] as int).toDouble() : (data['attack_rating'] ?? 0.0) as double,
      defenseRating: (data['defense_rating'] is int) ? (data['defense_rating'] as int).toDouble() : (data['defense_rating'] ?? 0.0) as double,
    );
  }

  // Metodo per convertire PlayerStats in una mappa per Firestore.
  // Usato dal PlayerService per salvare i dati calcolati.
  Map<String, dynamic> toFirestore() {
    return {
      'punteggio': currentElo,
      'rank': rank,
      'games_played': gamesPlayed,
      'wins': wins,
      'decisive_wins': decisiveWins,
      'total_points_scored': totalPointsScored,
      'total_points_conceded': totalPointsConceded,
      'total_winning_score_difference': totalWinningScoreDifference,
      'total_losing_score_difference': totalLosingScoreDifference,
      'win_rate': winRate,
      'decisive_win_rate': decisiveWinRate,
      'attack_rating': attackRating,
      'defense_rating': defenseRating,
    };
  }
}
