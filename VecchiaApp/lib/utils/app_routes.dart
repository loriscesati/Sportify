class AppRoutes {
  // Rotte Generali
  static const String home = '/';
  static const String classifica = '/classifica';
  static const String storico = '/storico';
  static const String statistiche = '/statistiche';
  static const String aggiungiGiocatore = '/aggiungi_giocatore';
  static const String gestioneScommesse = '/gestione_scommesse';

  // Alias/Rotte Aggiuntive usate nel Main
  static const String storicoPartite = '/storico'; // Alias per storico
  static const String statisticheGiocatori = '/statistiche'; // Alias per statistiche
  static const String visualizzaGiocatori = '/visualizza_giocatori';
  static const String scommesseLogin = '/scommesse_login';
  static const String disclaimer = '/disclaimer';

  // UNICA ROTTA PER TUTTE LE PARTITE
  static const String nuovaPartita = '/nuova_partita';
}
