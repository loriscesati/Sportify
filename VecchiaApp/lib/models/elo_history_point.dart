/// Rappresenta un punto nella cronologia Elo di un giocatore.
class EloHistoryPoint {
  final DateTime date;
  final int eloValue;

  EloHistoryPoint({
    required this.date,
    required this.eloValue,
  });
}

class MatchEntry {
  final String id;
  final DateTime date; // Data della partita (es: "2025-07-30")
  final String winner; // ID del team vincitore ("Team1" o "Team2")
  final List<String> team1; // Lista degli ID dei giocatori nel Team 1
  final List<String> team2; // Lista degli ID dei giocatori nel Team 2
  final int eloDelta; // Magnitudine positiva del cambiamento Elo per la partita
  final String type; // Tipo opzionale della partita
  final String sport; // Sport opzionale
  final String finalScore; // Punteggio finale opzionale

  MatchEntry({
    required this.id,
    required this.date,
    required this.winner,
    required this.team1,
    required this.team2,
    required this.eloDelta,
    this.type = '',
    this.sport = '',
    this.finalScore = '',
  });

  factory MatchEntry.fromJson(Map<String, dynamic> json) {
    return MatchEntry(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      winner: json[
          'winner'] as String, // Assicurati che 'winner' sia una stringa
      team1: List<String>.from(json['team1'] ?? const []),
      team2: List<String>.from(json['team2'] ?? const []),
      eloDelta: json['eloDelta'] as int,
      type: (json['type'] ?? '') as String,
      sport: (json['sport'] ?? '') as String,
      finalScore: (json['final_score'] ?? '') as String,
    );
  }
}

/// Rappresenta un giocatore con il suo ID, nome e dettagli sportivi.
/// La variabile "punteggio" per ogni sport è contenuta in `sportsDetails`.
class Player {
  final String id;
  final String name;
  final Map<String, Map<String, dynamic>> sportsDetails; // Es: {'ping-pong': {'punteggio': 1000, 'rank': 'Gold'}}

  Player({
    required this.id,
    required this.name,
    required this.sportsDetails,
  });

  /// Restituisce il punteggio Elo del giocatore per uno sport specifico.
  /// Ritorna 0 se lo sport o il punteggio non sono trovati.
  int getScoreForSport(String sport) {
    return sportsDetails[sport]?['punteggio'] as int? ?? 0;
  }
}

/// Costruisce la serie di Elo nel tempo per un dato `player`, calcolando a ritroso
/// dalle partite passate fino al punteggio attuale.
///
/// Questa funzione si aspetta che `player.punteggio` contenga
/// già il punteggio Elo attuale *per lo sport specifico* che si sta analizzando.
///
/// Restituisce un vettore (List) di `EloHistoryPoint`, dove ogni punto
/// rappresenta il punteggio Elo del giocatore in una specifica data.
List<EloHistoryPoint> buildEloHistoryForPlayerBackward({
  required List<MatchEntry> matches,
  required Player player, // Il player qui ha il punteggio finale per lo sport
  bool includeMatchesWherePlayerDidNotPlay = false,
}) {
  // Ordina le partite dalla più recente alla meno recente per il calcolo a ritroso.
  final sortedMatchesDesc = [...matches]..sort((a, b) => b.date.compareTo(a.date));

  final List<EloHistoryPoint> tempHistory = [];
  // Inizia dal punteggio finale dello sport specifico
  int currentCalculatedElo = player.sportsDetails.values.first['punteggio'] as int? ?? 0; 

  // Determina la data del punto finale della cronologia (solitamente la data dell'ultima partita giocata).
  DateTime lastMatchDate = DateTime.now();
  if (sortedMatchesDesc.isNotEmpty) {
    final lastPlayedMatch = sortedMatchesDesc.firstWhere(
      (m) => m.team1.contains(player.id) || m.team2.contains(player.id),
      orElse: () => sortedMatchesDesc.first, // Fallback se il giocatore non ha mai giocato
    );
    lastMatchDate = lastPlayedMatch.date;
  }
  
  // Aggiungi il punteggio attuale del giocatore come ultimo punto della cronologia.
  tempHistory.add(EloHistoryPoint(date: lastMatchDate, eloValue: currentCalculatedElo));

  // Itera attraverso le partite a ritroso per ricostruire la cronologia.
  for (final m in sortedMatchesDesc) {
    final inTeam1 = m.team1.contains(player.id);
    final inTeam2 = m.team2.contains(player.id);
    final didPlay = inTeam1 || inTeam2;

    // Se il giocatore non ha partecipato a questa partita, il suo Elo non è cambiato.
    if (!didPlay) {
      if (includeMatchesWherePlayerDidNotPlay) {
        tempHistory.add(EloHistoryPoint(date: m.date, eloValue: currentCalculatedElo));
      }
      continue; // Salta al prossimo match se il giocatore non ha giocato.
    }

    // Determina se il giocatore ha vinto o perso la partita.
    final didWin = (m.winner == 'Team1' && inTeam1) || (m.winner == 'Team2' && inTeam2);
    final int magnitudeDelta = m.eloDelta.abs(); // Assicurati che il delta sia sempre positivo.

    // Applica l'operazione inversa per calcolare il punteggio precedente.
    if (didWin) {
      // Se il giocatore ha vinto questa partita, il suo Elo prima di questa partita era inferiore.
      currentCalculatedElo -= magnitudeDelta;
    } else {
      // Se il giocatore ha perso questa partita, il suo Elo prima di questa partita era superiore.
      currentCalculatedElo += magnitudeDelta;
    }
    // Aggiungi il punteggio calcolato a ritroso alla cronologia temporanea.
    tempHistory.add(EloHistoryPoint(date: m.date, eloValue: currentCalculatedElo));
  }

  // Inverti la cronologia per ottenere l'ordine cronologico (dal più vecchio al più recente).
  return tempHistory.reversed.toList();
}

/// Gestisce la ricostruzione dello storico Elo per un giocatore e uno sport specifici.
class EloHistoryManager {
  /// Recupera lo storico Elo per un dato giocatore e sport, calcolando a ritroso.
  ///
  /// `player`: L'oggetto Player che include il punteggio attuale per vari sport.
  /// `sport`: Lo sport per cui recuperare lo storico Elo (es. "ping-pong").
  /// `allMatches`: Tutte le partite disponibili.
  /// `includeMatchesWherePlayerDidNotPlay`: Se includere o meno le date delle partite
  ///   in cui il giocatore non ha partecipato (mantenendo l'Elo invariato).
  static List<EloHistoryPoint> getPlayerSportEloHistory({
    required Player player,
    required String sport,
    required List<MatchEntry> allMatches,
    bool includeMatchesWherePlayerDidNotPlay = false,
  }) {
    // Ottieni il punteggio Elo attuale del giocatore per lo sport specificato.
    final int currentElo = player.getScoreForSport(sport);

    // Filtra le partite pertinenti: solo quelle dello sport richiesto e
    // in cui il giocatore ha effettivamente partecipato.
    final relevantMatches = allMatches.where((match) {
      final bool isRelevantSport = match.sport == sport;
      final bool playerParticipated = match.team1.contains(player.id) || match.team2.contains(player.id);
      return isRelevantSport && playerParticipated;
    }).toList();

    // Creiamo un oggetto Player temporaneo con il punteggio specifico per lo sport
    // per adattarci alla firma di buildEloHistoryForPlayerBackward.
    final tempPlayerForBackwardCalc = Player(
      id: player.id,
      name: player.name,
      sportsDetails: {sport: {'punteggio': currentElo}}, // Passa solo il punteggio rilevante
    );

    // Costruisci la cronologia Elo a ritroso con il punteggio attuale dello sport.
    return buildEloHistoryForPlayerBackward(
      matches: relevantMatches,
      player: tempPlayerForBackwardCalc, // Passa il player con il punteggio specifico
      includeMatchesWherePlayerDidNotPlay: includeMatchesWherePlayerDidNotPlay,
    );
  }
}