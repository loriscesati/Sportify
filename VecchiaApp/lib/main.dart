// ignore_for_file: avoid_print

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'config/app_theme.dart';
import 'firebase_options.dart';

import 'pages/home_page.dart';
import 'pages/aggiungi_giocatore.dart';
import 'pages/classifica.dart';
import 'pages/storico.dart';
import 'pages/ringraziamenti.dart';

import 'pages/Statistiche/statistiche_giocatori.dart';
import 'pages/Statistiche/dettaglio_statistiche.dart';

import 'pages/Betting/betting_login.dart';
import 'pages/gestione_scommesse.dart';
import 'pages/nuova_partita_generica.dart';

import 'utils/app_routes.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print("Handling a background message: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
      .then((_) {
    runApp(const MyApp());
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sportify',
      theme: AppTheme.darkTheme,
      home: const HomePage(),
      routes: {
        AppRoutes.aggiungiGiocatore: (context) => const AggiungiGiocatorePage(),
        AppRoutes.scommesseLogin: (context) => const LoginPageScommesse(),
        AppRoutes.gestioneScommesse: (context) => const GestioneScommessePage(),

        // --- UNICA ROTTA DINAMICA PER LE PARTITE ---
        AppRoutes.nuovaPartita: (context) {
          // Recupera il nome dello sport passato come argomento
          final args = ModalRoute.of(context)?.settings.arguments;
          final String sport = args is String ? args : 'Calcio'; // Fallback
          return NuovaPartitaGenerica(sportName: sport);
        },

        // --- ALTRE ROTTE DINAMICHE ---
        AppRoutes.classifica: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          final String selectedSport = args is String ? args : 'Tennis';
          return ClassificaPage(selectedSport: selectedSport);
        },

        AppRoutes.storicoPartite: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          final String selectedSport = args is String ? args : 'Tennis';
          // Corretto: Uso StoricoPartitePage invece di StoricoPage
          return StoricoPartitePage(selectedSport: selectedSport);
        },

        AppRoutes.statisticheGiocatori: (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          final String selectedSport = args is String ? args : 'Tennis';
          return StatisticheGiocatoriPage(selectedSport: selectedSport);
        },

        AppRoutes.visualizzaGiocatori: (context) {
          final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
          final String playerId = args?['playerId'] ?? 'default_id';
          final String selectedSport = args?['sport'] ?? 'Tennis';
          return DettaglioStatisticheGiocatorePage(playerId: playerId, selectedSport: selectedSport);
        },
      },
      onUnknownRoute: (settings) {
        return MaterialPageRoute(builder: (_) => const Scaffold(body: Center(child: Text('Pagina non trovata'))));
      },
    );
  }
}