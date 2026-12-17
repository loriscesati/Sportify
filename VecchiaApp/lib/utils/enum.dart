import 'package:flutter/material.dart'; // Necessario per IconData e Icons

/// Enum per i tipi di sport generali disponibili.
enum Sport {
  tennis,
  pingpong,
  calcetto,
  carte,
  scatola,
}

/// Enum per i giochi di carte specifici.
enum CardGame {
  scopa,
  scoponeScientifico,
  briscola,
  briscolaChiamata,
  briscolaDichiarata,
  scalaQuaranta,
  machiavelli,
  bang,
  uno,
  bruschetta,
}

/// Enum per i giochi di carte specifici.
enum BoardGame {
  freccette,
  bang,
  trivia
}

/// Helper per ottenere il nome visualizzato dello sport generale dall'enum.
String getSportDisplayName(Sport sport) {
  switch (sport) {
    case Sport.tennis:
      return 'Tennis';
    case Sport.pingpong:
      return 'Ping-pong';
    case Sport.calcetto:
      return 'Calcetto';
    case Sport.carte:
      return 'Carte';
    case Sport.scatola:
      return 'in Scatola';
  }
}

/// Helper per ottenere il nome dello sport generale come chiave per Firestore.
String getSportFirestoreKey(Sport sport) {
  switch (sport) {
    case Sport.tennis:
      return 'tennis';
    case Sport.pingpong:
      return 'ping-pong';
    case Sport.calcetto:
      return 'calcetto';
    case Sport.carte:
      return 'carte';
    case Sport.scatola:
      return 'scatola';
  }
}

/// Helper per ottenere il nome visualizzato del gioco di carte dall'enum.
String getCardGameDisplayName(CardGame game) {
  switch (game) {
    case CardGame.scopa:
      return 'Scopa';
    case CardGame.scoponeScientifico:
      return 'Scopone Scientifico';
    case CardGame.briscola:
      return 'Briscola';
    case CardGame.briscolaChiamata:
      return 'Briscola Chiamata';
    case CardGame.briscolaDichiarata:
      return 'Briscola Dichiarata';
    case CardGame.scalaQuaranta:
      return 'Scala Quaranta';
    case CardGame.machiavelli:
      return 'Machiavelli';
    case CardGame.bang:
      return 'Bang!';
    case CardGame.uno:
      return 'Uno';
    case CardGame.bruschetta:
      return 'Bruschetta';
  }
}

/// Helper per ottenere il nome del gioco di carte come chiave per Firestore.
/// Usa il kebab-case per i nomi multi-parola per coerenza.
String getCardGameFirestoreKey(CardGame game) {
  switch (game) {
    case CardGame.scopa:
      return 'scopa';
    case CardGame.scoponeScientifico:
      return 'scopone-scientifico'; 
    case CardGame.briscola:
      return 'briscola';
    case CardGame.briscolaChiamata:
      return 'briscola-chiamata';
    case CardGame.briscolaDichiarata:
      return 'briscola-dichiarata';
    case CardGame.scalaQuaranta:
      return 'scala-quaranta';
    case CardGame.machiavelli:
      return 'machiavelli';
    case CardGame.bang:
      return 'bang';
    case CardGame.uno:
      return 'uno';
    case CardGame.bruschetta:
      return 'bruschetta';
  }
}

/// Helper per ottenere il nome visualizzato dello sport (o gioco di carte) da una stringa (es. da Firestore).
String getSportDisplayString(String firestoreKey) {
  // Prova prima a trovare un match esatto con gli sport generali
  for (var sport in Sport.values) {
    if (getSportFirestoreKey(sport) == firestoreKey) {
      return getSportDisplayName(sport);
    }
  }
  // Se non è uno sport generale, prova con i giochi di carte
  for (var cardGame in CardGame.values) {
    if (getCardGameFirestoreKey(cardGame) == firestoreKey) {
      return getCardGameDisplayName(cardGame);
    }
  }
  return firestoreKey; // Fallback per nomi sconosciuti
}

/// Helper per ottenere l'icona dello sport (o gioco di carte).
IconData getSportIcon(String firestoreKey) {
  switch (firestoreKey) {
    case 'tennis':
      return Icons.sports_tennis;
    case 'ping-pong':
      return Icons.sports_golf;
    case 'calcetto':
      return Icons.sports_soccer;
    // Per tutti i giochi di carte, restituisci un'icona generica per le carte
    case 'scopa':
    case 'scopone-scientifico':
    case 'briscola':
    case 'briscola-chiamata':
    case 'briscola-dichiarata':
    case 'scala-quaranta':
    case 'machiavelli':
    case 'bang':
    case 'uno':
    case 'bruschetta':
      return Icons.casino; 
    default:
      return Icons.sports; // Icona generica per sport sconosciuti
  }
}

/// Helper per ottenere l'enum Sport da una chiave stringa di Firestore.
Sport? getSportFromFirestoreKey(String firestoreKey) {
  for (var sport in Sport.values) {
    if (getSportFirestoreKey(sport) == firestoreKey) {
      return sport;
    }
  }
  return null;
}

/// Helper per ottenere l'enum CardGame da una chiave stringa di Firestore.
CardGame? getCardGameFromFirestoreKey(String firestoreKey) {
  for (var game in CardGame.values) {
    if (getCardGameFirestoreKey(game) == firestoreKey) {
      return game;
    }
  }
  return null;
}

/// Enum per i team vincenti (Team 1 o Team 2).
enum Team { team1, team2 }
