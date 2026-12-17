import 'package:flutter/material.dart';
import '../utils/app_routes.dart';
import '../models/sport_config.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildHeader(context),

          _buildDrawerItem(context, icon: Icons.home, text: 'Home', route: AppRoutes.home),

          const Divider(),
          const Padding(
            padding: EdgeInsets.only(left: 16, top: 10, bottom: 5),
            child: Text("NUOVA PARTITA", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 12)),
          ),

          // Categoria SPORT
          ExpansionTile(
            leading: const Icon(Icons.sports_soccer),
            title: const Text("Sport"),
            children: [
              _buildSportItem(context, 'Calcio'),
              _buildSportItem(context, 'Tennis'),
              _buildSportItem(context, 'Ping Pong'),
            ],
          ),

          // Categoria GIOCHI IN SCATOLA
          ExpansionTile(
            leading: const Icon(Icons.casino),
            title: const Text("Giochi in Scatola"),
            children: [
              _buildSportItem(context, 'Freccette'),
              _buildSportItem(context, 'Bang'),
              _buildSportItem(context, 'Trivia'),
            ],
          ),

          // Categoria CARTE
          ExpansionTile(
            leading: const Icon(Icons.style),
            title: const Text("Carte"),
            children: [
              _buildSportItem(context, 'Carte'),
            ],
          ),

          const Divider(),
          const Padding(
            padding: EdgeInsets.only(left: 16, top: 10, bottom: 5),
            child: Text("STATISTICHE & UTILI", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 12)),
          ),

          _buildDrawerItem(context, icon: Icons.leaderboard, text: 'Classifica', route: AppRoutes.classifica),
          _buildDrawerItem(context, icon: Icons.history, text: 'Storico Partite', route: AppRoutes.storico),
          _buildDrawerItem(context, icon: Icons.bar_chart, text: 'Statistiche', route: AppRoutes.statistiche),
          _buildDrawerItem(context, icon: Icons.person_add, text: 'Aggiungi Giocatore', route: AppRoutes.aggiungiGiocatore),

          const Divider(),
          _buildDrawerItem(context, icon: Icons.monetization_on, text: 'Scommesse', route: AppRoutes.scommesseLogin),

        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return UserAccountsDrawerHeader(
      decoration: BoxDecoration(
          color: Theme.of(context).primaryColor,
          image: const DecorationImage(
            image: AssetImage('assets/images/drawer_bg.jpg'),
            fit: BoxFit.cover,
            opacity: 0.2,
          )
      ),
      accountName: const Text("Sportify", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
      accountEmail: const Text("Registra le tue vittorie"),
      currentAccountPicture: CircleAvatar(
        backgroundColor: Colors.white,
        child: Icon(Icons.emoji_events, size: 40, color: Theme.of(context).primaryColor),
      ),
    );
  }

  Widget _buildDrawerItem(BuildContext context, {required IconData icon, required String text, required String route}) {
    return ListTile(
      leading: Icon(icon),
      title: Text(text),
      onTap: () {
        Navigator.pop(context);
        Navigator.pushNamed(context, route);
      },
    );
  }

  // Metodo Semplificato: Richiede solo il nome, la rotta è automatica
  Widget _buildSportItem(BuildContext context, String sportName) {
    final config = SportConfig.configurations[sportName];
    final icon = config?.icon ?? Icons.circle_outlined;

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 32),
      leading: Icon(icon, size: 20),
      title: Text(sportName),
      onTap: () {
        Navigator.pop(context);
        // Chiamata alla rotta generica passando il nome dello sport
        Navigator.pushNamed(
            context,
            AppRoutes.nuovaPartita,
            arguments: sportName
        );
      },
    );
  }
}