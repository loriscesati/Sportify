// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

// Definizione dei colori dell'applicazione
class AppColors {
  static const Color black = Color(0xFF1E1E1E);
  static const Color darkGrey = Color(0xFF2C2C2C);
  static const Color lightGrey = Color(0xFFCCCCCC);
  static const Color white = Color(0xFFFFFFFF);
  static const Color azure = Color(0xFF007BFF); // Blu brillante
  static const Color darkBlue = Color(0xFF0056B3); // Blu più scuro
  static const Color lightBlue = Color(0xFF87CEEB); // Blu cielo
  static const Color yellow = Color(0xFFFFD700); // Oro
  static const Color darkBlueVariant =Color(0xFF1A3B5B); // Una variante di blu scuro
  static const Color red =Color(0xFFFF0000); // Aggiunto per i messaggi di errore
  static const Color green =Color.fromARGB(255, 83, 232, 155); // Aggiunto per i messaggi di errore

  static const Color gold = Color(0xFFFFD700); // Oro
  static const Color silver = Color.fromARGB(218, 179, 197, 195); // Argento
  static const Color bronze = Color.fromARGB(193, 186, 174, 110); // Bronzo
}

// Definizione del tema dell'applicazione
class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark, // Imposta il tema scuro
      primaryColor: AppColors.black,
      // Colore di sfondo predefinito per gli Scaffold
      scaffoldBackgroundColor: AppColors.darkGrey,
      // Tema del testo per l'intera applicazione
      textTheme: const TextTheme(
        bodyMedium: TextStyle(color: AppColors.lightBlue),
        bodyLarge: TextStyle(color: AppColors.lightBlue),
        titleLarge: TextStyle(
          color: AppColors.azure,
          fontWeight: FontWeight.bold,
        ),
        titleSmall: TextStyle(
          color: AppColors.azure,
          fontWeight: FontWeight.bold,
        ),
      ),
      // Colore per gli indicatori di progresso (es. CircularProgressIndicator)
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.azure,
      ),
      // Tema della AppBar
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.black, // Sfondo scuro per la AppBar
        foregroundColor:
            AppColors.white, // Colore del testo/icone nella AppBar
      ),
      // Tema della BottomNavigationBar
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.black, // Sfondo scuro
        selectedItemColor:
            AppColors.azure, // Colore dell'elemento selezionato
        unselectedItemColor:
            AppColors.lightGrey, // Colore degli elementi non selezionati
        type: BottomNavigationBarType
            .fixed, // Per visualizzare tutte le etichette
      ),
      // Tema del Drawer
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.black, // Sfondo scuro per il drawer
      )
    );
  }
}
