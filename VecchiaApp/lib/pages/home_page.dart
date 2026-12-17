import 'package:flutter/material.dart';
import '../utils/app_routes.dart';
import '../widgets/app_drawer.dart';
import '../models/sport_config.dart';

class HomePage extends StatelessWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Sportify"),
        centerTitle: true,
      ),
      drawer: const AppDrawer(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- SEZIONE SPORT ---
            _buildSectionTitle(context, "Sport Classici", Icons.sports_soccer),
            _buildGrid(context, ['Calcio', 'Tennis', 'Ping Pong']),

            const SizedBox(height: 25),

            // --- SEZIONE GIOCHI IN SCATOLA ---
            _buildSectionTitle(context, "Giochi in Scatola & Bar", Icons.casino),
            _buildGrid(context, ['Freccette', 'Bang', 'Trivia']),

            const SizedBox(height: 25),

            // --- SEZIONE CARTE ---
            _buildSectionTitle(context, "Carte", Icons.style),
            _buildGrid(context, ['Carte']),

            const SizedBox(height: 25),
            const Divider(),

            // --- LINK RAPIDI ---
            _buildSectionTitle(context, "Gestione", Icons.settings),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                      context,
                      "Classifica",
                      Icons.leaderboard,
                      Colors.orange,
                          () => Navigator.pushNamed(context, AppRoutes.classifica)
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildActionCard(
                      context,
                      "Scommesse",
                      Icons.monetization_on,
                      Colors.green,
                          () => Navigator.pushNamed(context, AppRoutes.scommesseLogin)
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  // Costruisce il titolo della sezione
  Widget _buildSectionTitle(BuildContext context, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onBackground.withOpacity(0.8)
          ),
        ),
      ],
    );
  }

  // Costruisce la griglia dei giochi
  Widget _buildGrid(BuildContext context, List<String> sports) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(), // Disabilita scroll interno
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, // 3 colonne per compattezza
        childAspectRatio: 1.0,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: sports.length,
      itemBuilder: (context, index) {
        final sportName = sports[index];
        final config = SportConfig.configurations[sportName];

        return _buildGameCard(
          context,
          title: sportName,
          icon: config?.icon ?? Icons.help_outline,
          onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.nuovaPartita,
              arguments: sportName // Passiamo il nome come argomento!
          ),
        );
      },
    );
  }

  // Card quadrata per il singolo gioco
  Widget _buildGameCard(BuildContext context, {
    required String title,
    required IconData icon,
    required VoidCallback onTap
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: Theme.of(context).primaryColor),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Card rettangolare per azioni (Classifica, Scommesse)
  Widget _buildActionCard(BuildContext context, String title, IconData icon, Color color, VoidCallback onTap) {
    return Card(
      color: color.withOpacity(0.1),
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withOpacity(0.3))
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold))
            ],
          ),
        ),
      ),
    );
  }
}