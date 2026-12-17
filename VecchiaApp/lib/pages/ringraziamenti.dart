// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart'; // Import for TapGestureRecognizer
import 'dart:async'; // Import for Timer
import 'package:firebase_auth/firebase_auth.dart'; // Import for FirebaseAuth
import '../config/app_theme.dart'; // Importa per i colori e il tema
import '../utils/app_routes.dart'; // Importa AppRoutes dal percorso corretto

class DisclaimerPage extends StatefulWidget {
  const DisclaimerPage({super.key});

  @override
  State<DisclaimerPage> createState() => _DisclaimerPageState();
}

class _DisclaimerPageState extends State<DisclaimerPage> {
  int _tapCount = 0;
  Timer? _tapTimer;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _tapTimer?.cancel(); // Cancella il timer per prevenire memory leaks
    super.dispose();
  }

  /// Gestisce il triplo tap sulla data dell'ultima revisione.
  /// Se l'utente loggato è "loriscesati@gmail.com" o "lucapppp1415@gmail.com",
  /// naviga alla pagina di gestione delle scommesse.
  void _handleTapOnDate() {
    _tapCount++;

    // Resetta il timer se è già in esecuzione per assicurare tap consecutivi
    _tapTimer?.cancel();
    _tapTimer = Timer(Duration(milliseconds: 500), () { // Finestra di 500ms per tap consecutivi
      _tapCount = 0; // Resetta il contatore se i tap non sono consecutivi
    });

    if (_tapCount == 5) {
      _tapCount = 0; // Resetta immediatamente dopo 3 tap
      _tapTimer?.cancel(); // Cancella il timer poiché l'azione è stata intrapresa

      final User? user = _auth.currentUser;
      if (user != null) {
        final String? userEmail = user.email;
        if (userEmail == 'loriscesati@gmail.com' || userEmail == 'lucapppp1415@gmail.com') {
          // Naviga alla GestioneScommessePage
          // Pop la pagina corrente se necessario, poi push la nuova
          Navigator.pop(context); 
          Navigator.pushNamed(context, AppRoutes.gestioneScommesse);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Diritti e Privacy', // Titolo aggiornato
          style: TextStyle(color: AppColors.white),
        ),
        backgroundColor: AppColors.darkBlue,
        toolbarHeight: 60,
        iconTheme: const IconThemeData(color: AppColors.white),
      ),
      body: Container(
        decoration: const BoxDecoration(color: AppColors.darkGrey),
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: RichText(
            textAlign: TextAlign.justify,
            text: TextSpan(
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 15,
                height: 1.5,
              ),
              children: <TextSpan>[
                // Titolo principale
                TextSpan(
                  text: 'Disclaimer e Termini di Utilizzo\n\n',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: 'Benvenuti nella nostra applicazione mobile. Prima di procedere con l\'utilizzo dei servizi offerti, si prega di leggere attentamente il presente disclaimer e i termini di utilizzo, che regolano il rapporto tra l\'utente e il gestore dell\'applicazione.\n\n',
                ),
                // Divisore
                TextSpan(
                  text: '–––\n\n', // Simula il divisore orizzontale
                  style: TextStyle(color: AppColors.lightBlue),
                ),

                // Sezione 1: Riconoscimenti e Diritti d'Autore
                TextSpan(
                  text: '1. Riconoscimenti e Diritti d\'Autore\n\n',
                  style: TextStyle(
                    color: AppColors.azure,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: 'Il gestore dell\'applicazione desidera esprimere la più sincera gratitudine a coloro che hanno contribuito alla realizzazione e allo sviluppo di questo progetto.\n\n',
                ),
                TextSpan(
                  text: 'Si ringrazia sentitamente ',
                ),
                TextSpan(
                  text: 'Loris Cesati',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: ' per il suo inestimabile contributo come autore e sviluppatore principale dell\'applicazione. La sua visione e dedizione sono state fondamentali per la creazione di questa piattaforma.\n\n',
                ),
                TextSpan(
                  text: 'Un ringraziamento speciale è dovuto anche a ',
                ),
                TextSpan(
                  text: 'Gemini',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: ', l\'assistente di intelligenza artificiale di Google, per il supporto tecnico, la generazione di codice, i suggerimenti di miglioramento e l\'assistenza nella formulazione di sezioni del presente documento. Il contributo di Gemini ha permesso di ottimizzare e arricchire l\'applicazione, dimostrando le capacità della collaborazione tra ingegno umano e intelligenza artificiale.\n\n',
                ),
                TextSpan(
                  text: 'Tutti i diritti d\'autore, i diritti di proprietà intellettuale e qualsiasi altro diritto relativo al codice sorgente dell\'applicazione, al design, ai contenuti testuali (salvo ove diversamente specificato) e alle funzionalità implementate, sono di proprietà esclusiva del gestore dell\'applicazione e dei suoi licenziatari, ai sensi delle normative vigenti in materia di diritto d\'autore e proprietà intellettuale (ad esempio, la Legge 22 aprile 1941, n. 633, in Italia, e le direttive europee pertinenti).\n\n',
                ),
                // Divisore
                TextSpan(
                  text: '–––\n\n',
                  style: TextStyle(color: AppColors.lightBlue),
                ),

                // Sezione 2: Limitazione di Responsabilità
                TextSpan(
                  text: '2. Limitazione di Responsabilità\n\n',
                  style: TextStyle(
                    color: AppColors.azure,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: 'L\'applicazione è fornita "così com\'è" e "come disponibile", senza alcuna garanzia esplicita o implicita di alcun tipo. Il gestore dell\'applicazione non si assume alcuna responsabilità per eventuali danni diretti, indiretti, incidentali, speciali, consequenziali o punitivi, inclusi, a titolo esemplificativo ma non esaustivo, danni per perdita di profitti, dati, uso, avviamento o altre perdite intangibili, derivanti dall\'accesso o dall\'utilizzo o dall\'impossibilità di accedere o utilizzare l\'applicazione.\n\n',
                ),
                TextSpan(
                  text: 'Il gestore dell\'applicazione non sarà responsabile per eventuali malfunzionamenti, interruzioni del servizio, errori, omissioni, o per qualsiasi danno o pregiudizio che possa derivare dall\'uso dell\'applicazione o dal suo contenuto. L\'utente riconosce e accetta che l\'utilizzo dell\'applicazione avviene a proprio rischio e pericolo.\n\n',
                ),
                TextSpan(
                  text: 'In particolare, il gestore dell\'applicazione declina ogni responsabilità per:\n',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: '* Qualsiasi danno o dipendenza (ludopatia o altro) che possa derivare dall\'uso delle funzionalità di scommessa o di gestione delle lire all\'interno dell\'applicazione. Le funzionalità di scommessa sono puramente ludiche e non implicano valore monetario reale.\n',
                ),
                TextSpan(
                  text: '* Eventuali perdite di lire o di progressi di gioco dovute a errori tecnici, malfunzionamenti dell\'applicazione, interruzioni del servizio, o qualsiasi altra causa.\n',
                ),
                TextSpan(
                  text: '* Danni derivanti da virus, attacchi informatici o altri componenti dannosi che possano infettare l\'attrezzatura informatica dell\'utente a seguito dell\'uso dell\'applicazione.\n\n',
                ),
                // Divisore
                TextSpan(
                  text: '–––\n\n',
                  style: TextStyle(color: AppColors.lightBlue),
                ),

                // Sezione 3: Diritti del Gestore dell'Applicazione e Modifiche
                TextSpan(
                  text: '3. Diritti del Gestore dell\'Applicazione e Modifiche\n\n',
                  style: TextStyle(
                    color: AppColors.azure,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: 'Il gestore dell\'applicazione si riserva il diritto insindacabile di modificare, sospendere o interrompere, in qualsiasi momento e senza preavviso, l\'accesso all\'applicazione o a qualsiasi sua parte, inclusi i servizi e le funzionalità offerte.\n\n',
                ),
                TextSpan(
                  text: 'In relazione alle partite, scommesse e lire, il gestore dell\'applicazione si riserva, a sua esclusiva discrezione, il diritto di:\n',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: '* Cancellare partite: Eliminare partite che non siano ritenute corrette, appropriate o che violino i termini di utilizzo impliciti o espliciti della comunità di utenti.\n',
                ),
                TextSpan(
                  text: '* Cancellare o modificare lire: Modificare o annullare l\'ammontare di lire assegnate o detenute dagli utenti.\n',
                ),
                TextSpan(
                  text: '* Annullare o modificare scommesse: Annullare scommesse già piazzate o modificarne i termini, inclusi i risultati.\n\n',
                ),
                TextSpan(
                  text: 'Tali azioni potranno essere intraprese dal gestore dell\'applicazione in qualsiasi momento, per qualsiasi motivo, o anche senza alcuna spiegazione o giustificazione agli utenti interessati. L\'utente, accettando il presente disclaimer, rinuncia a qualsiasi pretesa o diritto di risarcimento in relazione a tali modifiche o cancellazioni.\n\n',
                ),
                // Divisore
                TextSpan(
                  text: '–––\n\n',
                  style: TextStyle(color: AppColors.lightBlue),
                ),

                // NUOVA SEZIONE: Privacy Policy
                TextSpan(
                  text: '4. Privacy Policy\n\n',
                  style: TextStyle(
                    color: AppColors.azure,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: 'La tua privacy è importante per noi. Questa sezione descrive come raccogliamo, utilizziamo e proteggiamo le tue informazioni personali all\'interno dell\'applicazione.\n\n',
                ),
                TextSpan(
                  text: 'a. Dati Raccolti:\n',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: '* **Informazioni di Registrazione**: Quando ti registri, raccogliamo il tuo indirizzo email, nome e cognome. Questi dati sono essenziali per la creazione e la gestione del tuo account utente.\n',
                ),
                TextSpan(
                  text: '* **Dati di Gioco**: Raccogliamo dati relativi alla tua attività di gioco, inclusi punteggi, statistiche sportive, preferenze di gioco e "lire" accumulate. Questi dati sono utilizzati per il funzionamento delle funzionalità dell\'applicazione, come classifiche, storico partite e scommesse ludiche.\n',
                ),
                TextSpan(
                  text: '* **Dati Tecnici**: Potremmo raccogliere automaticamente alcune informazioni tecniche sul tuo dispositivo (es. tipo di dispositivo, sistema operativo) per scopi di ottimizzazione e debug dell\'applicazione.\n\n',
                ),
                TextSpan(
                  text: 'b. Utilizzo dei Dati:\n',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: '* I dati raccolti sono utilizzati esclusivamente per fornire, mantenere, proteggere e migliorare l\'applicazione e le sue funzionalità. Non vendiamo né condividiamo le tue informazioni personali con terze parti per scopi di marketing.\n',
                ),
                TextSpan(
                  text: '* Le "lire" e le scommesse all\'interno dell\'applicazione sono puramente virtuali e non hanno alcun valore monetario reale. I dati relativi a queste attività sono utilizzati solo per scopi ludici e di gestione interna dell\'applicazione.\n\n',
                ),
                TextSpan(
                  text: 'c. Sicurezza dei Dati:\n',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: '* Adottiamo misure di sicurezza adeguate per proteggere i tuoi dati da accessi non autorizzati, alterazioni, divulgazioni o distruzioni. **Utilizziamo servizi di backend sicuri come Firebase di Google per l\'autenticazione e l\'archiviazione dei dati, che implementano standard di sicurezza elevati e tutelano la privacy secondo le politiche di Google.**\n',
                ),
                TextSpan(
                  text: '* **La tua password è gestita e crittografata direttamente da Firebase Authentication, il che significa che non è accessibile in chiaro al gestore dell\'applicazione e beneficia della robusta sicurezza dell\'ecosistema Google.**\n\n',
                ),
                TextSpan(
                  text: 'd. I Tuoi Diritti:\n',
                  style: TextStyle(color: AppColors.lightBlue, fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: '* Hai il diritto di accedere, correggere, aggiornare o richiedere la cancellazione dei tuoi dati personali in qualsiasi momento. Per esercitare questi diritti, puoi contattarci tramite le modalità indicate nell\'applicazione.\n\n',
                ),
                // Divisore
                TextSpan(
                  text: '–––\n\n',
                  style: TextStyle(color: AppColors.lightBlue),
                ),

                // Sezione 5: Disposizioni Generali (rinumerata)
                TextSpan(
                  text: '5. Disposizioni Generali\n\n',
                  style: TextStyle(
                    color: AppColors.azure,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: 'Il presente disclaimer costituisce l\'intero accordo tra l\'utente e il gestore dell\'applicazione in relazione all\'utilizzo dell\'applicazione. Qualsiasi termine o condizione non espressamente menzionato nel presente disclaimer non sarà considerato parte dell\'accordo.\n\n',
                ),
                TextSpan(
                  text: 'L\'invalidità di una qualsiasi disposizione del presente disclaimer non pregiudica la validità delle restanti disposizioni.\n\n',
                ),
                TextSpan(
                  text: 'L\'utilizzo dell\'applicazione implica l\'accettazione piena e incondizionata di tutti i termini e le condizioni qui stabiliti. Se l\'utente non accetta i presenti termini, è pregato di non utilizzare l\'applicazione.\n\n',
                ),
                // Divisore
                TextSpan(
                  text: '–––\n\n',
                  style: TextStyle(color: AppColors.lightBlue),
                ),
                TextSpan(
                  text: 'Data dell\'ultima revisione: 30 luglio 2025', // Data aggiornata
                  style: TextStyle(color: AppColors.lightBlue, fontSize: 13),
                  recognizer: TapGestureRecognizer()..onTap = _handleTapOnDate, // Aggiunto TapGestureRecognizer
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
