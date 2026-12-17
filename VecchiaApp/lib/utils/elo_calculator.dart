import 'dart:math';

class EloCalculator {
  static const int kFactor = 32;

  /// Probabilità di vittoria (0.0 - 1.0)
  static double calculateExpectedScore(int playerElo, int opponentElo) {
    return 1 / (1 + pow(10, (opponentElo - playerElo) / 400));
  }

  /// Calcolo 1v1 o Team vs Team
  static int calculate1v1Delta(int winnerElo, int loserElo, {bool isDraw = false}) {
    double expected = calculateExpectedScore(winnerElo, loserElo);
    double actual = isDraw ? 0.5 : 1.0;
    return (kFactor * (actual - expected)).round();
  }

  /// Calcolo Free-For-All (Carte)
  /// Ritorna mappa {userId: eloChange}
  /// Nota: Qui usiamo gli ID o indici per mappare i delta
  static Map<String, int> calculateFreeForAllDeltas(
      String winnerId, int winnerElo, Map<String, int> losers) {

    int totalWinnerGain = 0;
    Map<String, int> deltas = {};

    losers.forEach((loserId, loserElo) {
      int delta = calculate1v1Delta(winnerElo, loserElo);
      deltas[loserId] = -delta; // Il perdente perde punti
      totalWinnerGain += delta; // Il vincitore li accumula
    });

    deltas[winnerId] = totalWinnerGain;
    return deltas;
  }
}