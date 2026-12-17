import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/sport_config.dart';
import '../../utils/elo_calculator.dart';

class NuovaPartitaGenerica extends StatefulWidget {
  final String sportName;

  const NuovaPartitaGenerica({Key? key, required this.sportName}) : super(key: key);

  @override
  _NuovaPartitaGenericaState createState() => _NuovaPartitaGenericaState();
}

class _NuovaPartitaGenericaState extends State<NuovaPartitaGenerica> {
  late SportConfig config;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Stato UI
  bool isLoading = false;
  List<QueryDocumentSnapshot> allPlayers = [];

  // Stato Partita 1v1 / Team
  String? playerAId;
  String? playerBId;
  int scoreA = 0;
  int scoreB = 0;
  List<String> sets = [];

  // Stato Partita Carte
  String? selectedWinnerId;
  List<String> selectedLosersIds = [];

  @override
  void initState() {
    super.initState();
    config = SportConfig.get(widget.sportName);
    _fetchPlayers();

    // Default per freccette (es. 301 o 501, qui mettiamo 0 per indicare "Punti Rimanenti a fine match")
    if (config.scoreType == ScoreType.countdown) {
      scoreA = 0;
      scoreB = 0;
    }
  }

  Future<void> _fetchPlayers() async {
    var snapshot = await _db.collection('users').orderBy('displayName').get();
    setState(() {
      allPlayers = snapshot.docs;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (allPlayers.isEmpty) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: Text("Nuova ${config.name}")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // SELEZIONE GIOCATORI
            if (config.eloType == EloType.oneVsOne) _build1v1Selectors(),
            if (config.eloType == EloType.freeForAll) _buildFreeForAllSelectors(),

            const Divider(height: 30),

            // PUNTEGGIO
            if (config.scoreType == ScoreType.simple) _buildSimpleScore(),
            if (config.scoreType == ScoreType.countdown) _buildCountdownScore(), // UI Freccette
            if (config.scoreType == ScoreType.sets) _buildSetsScore(),
            if (config.scoreType == ScoreType.winnerTakesAll) _buildWinnerSelector(),

            const SizedBox(height: 30),

            // SALVATAGGIO
            isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: _saveMatchToFirebase,
              child: const Text("CONFERMA E SALVA"),
            ),
          ],
        ),
      ),
    );
  }

  // --- WIDGETS ---

  Widget _build1v1Selectors() {
    return Row(
      children: [
        Expanded(child: _buildDropdown("Giocatore A", playerAId, (v) => setState(() => playerAId = v))),
        const Padding(padding: EdgeInsets.all(8.0), child: Text("VS", style: TextStyle(fontWeight: FontWeight.bold))),
        Expanded(child: _buildDropdown("Giocatore B", playerBId, (v) => setState(() => playerBId = v))),
      ],
    );
  }

  Widget _buildFreeForAllSelectors() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Partecipanti:", style: TextStyle(fontWeight: FontWeight.bold)),
        Wrap(
          spacing: 5,
          children: allPlayers.map((doc) {
            final id = doc.id;
            final name = doc['displayName'] ?? 'User';
            final isSelected = selectedLosersIds.contains(id) || selectedWinnerId == id;
            return FilterChip(
              label: Text(name),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  if (selected) selectedLosersIds.add(id);
                  else {
                    selectedLosersIds.remove(id);
                    if (selectedWinnerId == id) selectedWinnerId = null;
                  }
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSimpleScore() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildCounter(scoreA, (v) => setState(() => scoreA = v)),
        const Text(" - ", style: TextStyle(fontSize: 30)),
        _buildCounter(scoreB, (v) => setState(() => scoreB = v)),
      ],
    );
  }

  // Nuova UI per Freccette: Inserimento manuale punti rimanenti
  Widget _buildCountdownScore() {
    return Column(
      children: [
        const Text("Punti Rimanenti (Chi è a 0 ha vinto)", style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            SizedBox(
              width: 100,
              child: TextFormField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Punti A", border: OutlineInputBorder()),
                initialValue: "0",
                onChanged: (v) => scoreA = int.tryParse(v) ?? 0,
              ),
            ),
            const Text("vs"),
            SizedBox(
              width: 100,
              child: TextFormField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Punti B", border: OutlineInputBorder()),
                initialValue: "0",
                onChanged: (v) => scoreB = int.tryParse(v) ?? 0,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSetsScore() {
    return Column(
      children: [
        Wrap(children: sets.map((s) => Chip(label: Text(s), onDeleted: () => setState(() => sets.remove(s)))).toList()),
        ElevatedButton(
          onPressed: () {
            setState(() => sets.add("6-4"));
          },
          child: const Text("Aggiungi Set (es. 6-4)"),
        )
      ],
    );
  }

  Widget _buildWinnerSelector() {
    return DropdownButtonFormField<String>(
      decoration: const InputDecoration(labelText: "Vincitore"),
      value: selectedWinnerId,
      items: allPlayers
          .where((doc) => selectedLosersIds.contains(doc.id))
          .map((doc) => DropdownMenuItem(value: doc.id, child: Text(doc['displayName'] ?? 'User')))
          .toList(),
      onChanged: (v) => setState(() => selectedWinnerId = v),
    );
  }

  Widget _buildDropdown(String label, String? value, Function(String?) onChanged) {
    return DropdownButtonFormField<String>(
      decoration: InputDecoration(labelText: label),
      value: value,
      items: allPlayers.map((doc) => DropdownMenuItem(value: doc.id, child: Text(doc['displayName']))).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildCounter(int val, Function(int) setVal) {
    return Column(
      children: [
        IconButton(icon: const Icon(Icons.keyboard_arrow_up), onPressed: () => setVal(val + 1)),
        Text("$val", style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
        IconButton(icon: const Icon(Icons.keyboard_arrow_down), onPressed: () => val > 0 ? setVal(val - 1) : null),
      ],
    );
  }

  // --- LOGICA DI SALVATAGGIO ---

  Future<void> _saveMatchToFirebase() async {
    setState(() => isLoading = true);
    final batch = _db.batch();

    try {
      if (config.eloType == EloType.oneVsOne) {
        if (playerAId == null || playerBId == null) throw "Seleziona i giocatori";

        var docA = allPlayers.firstWhere((d) => d.id == playerAId);
        var docB = allPlayers.firstWhere((d) => d.id == playerBId);
        int eloA = docA['currentElo'] ?? 1200;
        int eloB = docB['currentElo'] ?? 1200;

        int delta;
        bool isDraw = false;

        // Logica Determinazione Vincitore
        bool aWins = false;
        bool bWins = false;

        if (config.scoreType == ScoreType.countdown) {
          // Freccette: Vince chi ha MENO punti (idealmente 0)
          if (scoreA < scoreB) aWins = true;
          else if (scoreB < scoreA) bWins = true;
          else isDraw = true; // Raro nelle freccette ma possibile in teoria se finiscono i turni
        } else {
          // Calcio/PingPong: Vince chi ha PIÙ punti
          if (scoreA > scoreB) aWins = true;
          else if (scoreB > scoreA) bWins = true;
          else isDraw = true;
        }

        if (isDraw && !config.name.contains("Calcio")) throw "Pareggio non ammesso in questo sport";

        if (isDraw) {
          delta = 0;
        } else if (aWins) {
          delta = EloCalculator.calculate1v1Delta(eloA, eloB);
        } else {
          delta = -EloCalculator.calculate1v1Delta(eloB, eloA); // A ha perso
        }

        // Batch Update
        batch.update(docA.reference, {'currentElo': eloA + delta, 'matchesPlayed': FieldValue.increment(1)});
        batch.update(docB.reference, {'currentElo': eloB - delta, 'matchesPlayed': FieldValue.increment(1)});

        var matchRef = _db.collection('matches').doc();
        batch.set(matchRef, {
          'sport': config.name,
          'date': FieldValue.serverTimestamp(),
          'players': [playerAId, playerBId],
          'result': config.scoreType == ScoreType.sets ? sets.join(', ') : "$scoreA - $scoreB",
          'eloChanges': {playerAId: delta, playerBId: -delta}
        });

      } else {
        // LOGICA CARTE (Invariata)
        if (selectedWinnerId == null) throw "Seleziona un vincitore";
        selectedLosersIds.remove(selectedWinnerId);

        var winnerDoc = allPlayers.firstWhere((d) => d.id == selectedWinnerId);
        int winnerElo = winnerDoc['currentElo'] ?? 1200;

        Map<String, int> losersMap = {};
        for (var id in selectedLosersIds) {
          var doc = allPlayers.firstWhere((d) => d.id == id);
          losersMap[id] = doc['currentElo'] ?? 1200;
        }

        var deltas = EloCalculator.calculateFreeForAllDeltas(selectedWinnerId!, winnerElo, losersMap);

        deltas.forEach((userId, change) {
          var ref = _db.collection('users').doc(userId);
          batch.update(ref, {'currentElo': FieldValue.increment(change), 'matchesPlayed': FieldValue.increment(1)});
        });

        var matchRef = _db.collection('matches').doc();
        batch.set(matchRef, {
          'sport': config.name,
          'date': FieldValue.serverTimestamp(),
          'winner': selectedWinnerId,
          'losers': selectedLosersIds,
          'eloChanges': deltas
        });
      }

      await batch.commit();
      if (mounted) Navigator.pop(context);

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Errore: $e")));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }
}