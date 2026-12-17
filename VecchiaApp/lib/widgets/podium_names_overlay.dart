import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../config/app_theme.dart'; // Importa AppColors, assicurati che il percorso sia corretto

class PodioNamesOverlay extends StatelessWidget {
  // Ogni elemento in queste liste sarà [nome, cognome, punteggioAsString]
  final List<String> player1Details, player2Details, player3Details;
  final double widgetWidth;
  final double widgetHeight;

  const PodioNamesOverlay({
    super.key,
    required this.player1Details,
    required this.player2Details,
    required this.player3Details,
    required this.widgetWidth,
    required this.widgetHeight,
  });

  // Metodo helper generico per creare il widget Text
  Widget _buildText(String text, double fontSize, {FontWeight fontWeight = FontWeight.normal, Color color = Colors.white, TextAlign textAlign = TextAlign.center, double? lineHeight}) {
    return Text(
      text,
      style: TextStyle(
        fontSize: fontSize,
        color: color,
        fontWeight: fontWeight,
        height: lineHeight, // Aggiunto il parametro height
      ),
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  // Contenuto per SOPRA il gradino: Nome e Cognome
  Widget _buildPlayerNameSurname(List<String> details, int rank, double scale) {
    final String name = details.isNotEmpty ? details[0] : 'Nome';
    final String surname = details.length > 1 ? details[1] : 'Cognome';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Nome (più piccolo, peso normale)
        _buildText(name, (rank == 1 ? 32 : 28) * scale, fontWeight: FontWeight.normal, lineHeight: 0.8),
        // Cognome (più grande, peso bold)
        _buildText(surname, (rank == 1 ? 42 : 38) * scale, fontWeight: FontWeight.bold, lineHeight: 1),
      ],
    );
  }

  // Contenuto per DENTRO il gradino: Punti e Ranking
  Widget _buildPlayerScoreRank(List<String> details, int rank, double scale, Color rankColor) {
    final int score = details.length > 2 ? (int.tryParse(details[2]) ?? 0) : 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Punti (dimensione normale, colore azzurro)
        _buildText('Punti: $score', 20 * scale, color: AppColors.lightBlue, fontWeight: FontWeight.normal, lineHeight: 0.8), // Ridotto line height
        // Ranking (più grande, peso bold, con ombra e colore del podio)
        Text(
          '#$rank',
          style: TextStyle(
            color: rankColor,
            fontSize: (rank == 1 ? 28 : 22) * scale,
            fontWeight: FontWeight.bold,
            shadows: [
              Shadow(
                blurRadius: 5.0 * scale,
                color: rankColor.withOpacity(0.8),
                offset: Offset(0, 2 * scale),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widgetWidth-5;
    final h = widgetHeight;

    // Le dimensioni di riferimento del podio dal PodiumPainter:
    // refWidth = 600, refHeight = 200 + f (80) = 280
    const double podiumBaseWidth = 600;
    const double podiumBaseHeight = 280; // Allineato con refHeight del PodiumPainter

    // Calcolo della scala per adattare il contenuto alle dimensioni del widget
    final double scaleX = w / podiumBaseWidth;
    final double scaleY = h / podiumBaseHeight;
    final double overallScale = math.min(scaleX, scaleY); // Scala uniforme per font e icone

    // Coordinate Y di riferimento dal PodiumPainter, DOPO la traslazione di +f (80)
    // Queste sono le Y del TOP della superficie di ciascun gradino nel sistema 600x280.
    // Dalle definizioni del path in PodiumPainter:
    // 1° posto: y = (5 + f) = 85
    // 2° posto: y = (100 + f) = 180
    // 3° posto: y = (140 + f) = 220
    const double refYTop1stPlace = 85;
    const double refYTop2ndPlace = 180;
    const double refYTop3rdPlace = 220;

    // Calcolo delle posizioni assolute dal fondo del WIDGET per la TOP surface di ciascun gradino.
    // bottomPositionXthPlace indica la distanza dal fondo del widget alla TOP surface del gradino.
    final double bottomPosition1stPlace = (podiumBaseHeight - refYTop1stPlace) * scaleY;
    final double bottomPosition2ndPlace = (podiumBaseHeight - refYTop2ndPlace) * scaleY;
    final double bottomPosition3rdPlace = (podiumBaseHeight - refYTop3rdPlace) * scaleY;

    // Offsets per posizionare il contenuto
    const double verticalOffsetAboveStep = 5.0;
    const double verticalOffsetIntoStepFromTop = 10.0;

    // Centri orizzontali per ogni gradino (basati su podiumBaseWidth di riferimento)
    const double center1stPlaceX = podiumBaseWidth / 2; // Centro del podio
    const double center2ndPlaceX = podiumBaseWidth * (100 / 600); // Ora a sinistra (era 500/600)
    const double center3rdPlaceX = podiumBaseWidth * (500 / 600); // Ora a destra (era 100/600)

    // Larghezza allocata per il contenuto dei giocatori
    final double contentBoxWidth = widgetWidth * 0.5;

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        children: [
          // === Giocatore 1 (Centrale, più alto) ===
          // Nome e Cognome (sopra il gradino)
          Positioned(
            left: (center1stPlaceX * scaleX) - (contentBoxWidth / 2),
            bottom: bottomPosition1stPlace + (verticalOffsetAboveStep * overallScale),
            child: SizedBox(
              width: contentBoxWidth,
              child: _buildPlayerNameSurname(player1Details, 1, overallScale),
            ),
          ),
          // Punti e Ranking (dentro il gradino)
          Positioned(
            left: (center1stPlaceX * scaleX) - (contentBoxWidth / 2),
            top: (refYTop1stPlace * scaleY) + (verticalOffsetIntoStepFromTop * overallScale),
            child: SizedBox(
              width: contentBoxWidth,
              child: _buildPlayerScoreRank(player1Details, 1, overallScale, AppColors.gold),
            ),
          ),

          // === Giocatore 2 (SINISTRA) ===
          // Nome e Cognome (sopra il gradino)
          Positioned(
            left: (center2ndPlaceX * scaleX) - (contentBoxWidth / 2),
            bottom: bottomPosition2ndPlace + (verticalOffsetAboveStep * overallScale),
            child: SizedBox(
              width: contentBoxWidth,
              child: _buildPlayerNameSurname(player2Details, 2, overallScale),
            ),
          ),
          // Punti e Ranking (dentro il gradino)
          Positioned(
            left: (center2ndPlaceX * scaleX) - (contentBoxWidth / 2),
            top: (refYTop2ndPlace * scaleY) + (verticalOffsetIntoStepFromTop * overallScale),
            child: SizedBox(
              width: contentBoxWidth,
              child: _buildPlayerScoreRank(player2Details, 2, overallScale, AppColors.silver),
            ),
          ),

          // === Giocatore 3 (DESTRA) ===
          // Nome e Cognome (sopra il gradino)
          Positioned(
            left: (center3rdPlaceX * scaleX) - (contentBoxWidth / 2),
            bottom: bottomPosition3rdPlace + (verticalOffsetAboveStep * overallScale),
            child: SizedBox(
              width: contentBoxWidth,
              child: _buildPlayerNameSurname(player3Details, 3, overallScale),
            ),
          ),
          // Punti e Ranking (dentro il gradino)
          Positioned(
            left: (center3rdPlaceX * scaleX) - (contentBoxWidth / 2),
            top: (refYTop3rdPlace * scaleY) + (verticalOffsetIntoStepFromTop * overallScale),
            child: SizedBox(
              width: contentBoxWidth,
              child: _buildPlayerScoreRank(player3Details, 3, overallScale, AppColors.bronze),
            ),
          ),
        ],
      ),
    );
  }
}