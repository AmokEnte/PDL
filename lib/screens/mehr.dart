import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'downloads.dart';
import 'einstellungen.dart';
import 'kalender.dart';
import 'locations.dart';
import 'login.dart';
import 'mannschaften.dart';
import 'mein_bereich.dart';
import 'nachrichten.dart';
import 'pokal.dart';
import 'news.dart';
import 'turniere.dart';
import 'verein.dart';

class MehrScreen extends StatelessWidget {
  const MehrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void oeffne(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget eintrag(IconData i, String t, String? sub, VoidCallback onTap, {bool hervor = false}) => PdlCard(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          color: hervor ? const Color(0xFF1E1A10) : null,
          onTap: onTap,
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: hervor ? Pdl.gold : Pdl.goldTint, borderRadius: BorderRadius.circular(10)),
              child: Icon(i, color: hervor ? const Color(0xFF1A1205) : Pdl.goldHi),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                if (sub != null) Text(sub, style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Pdl.muted),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('MEHR')),
      body: AnimatedBuilder(
        animation: session,
        builder: (context, _) => PageList(children: [
          if (session.angemeldet)
            eintrag(Icons.shield_outlined, 'Mein Bereich', '${session.name} · ${str(session.benutzer?['rolle'])}', () => oeffne(const MeinBereichScreen()), hervor: true),
          if (session.angemeldet)
            eintrag(Icons.mail_outline, 'Nachrichten', 'Postfach, Chat mit Ligaleitung & Kapitänen', () => oeffne(const NachrichtenScreen()))
          else
            eintrag(Icons.login, 'Login für Kapitäne & Ligaleitung', 'Ergebnisse, Spieler, Verlegungen, Freigaben', () => oeffne(const LoginScreen()), hervor: true),
          const SizedBox(height: 8),
          eintrag(Icons.event_note_outlined, 'Kalender', 'Spiele, Turniere & Vereinstermine', () => oeffne(const KalenderScreen())),
          eintrag(Icons.article_outlined, 'News', 'Neuigkeiten aus der Liga', () => oeffne(const NewsListScreen())),
          eintrag(Icons.groups_outlined, 'Mannschaften', 'Teams mit Verein, Liga und Spielstätte', () => oeffne(const MannschaftenScreen())),
          eintrag(Icons.place_outlined, 'Locations', 'Spielorte mit Adresse und Kontakt', () => oeffne(const LocationsScreen())),
          eintrag(Icons.emoji_events_outlined, 'Turniere & Ligen', 'Wettbewerbe und Saisonübersicht', () => oeffne(const TurniereScreen())),
          eintrag(Icons.account_tree_outlined, 'Pokal', 'K.O.-Runden, Auslosung und Pokalsieger', () => oeffne(const PokalScreen())),
          eintrag(Icons.diversity_3_outlined, 'Verein & Vorstand', 'Wer wir sind', () => oeffne(const VereinScreen())),
          eintrag(Icons.folder_outlined, 'Downloads', 'Spielberichtsbögen, Formulare', () => oeffne(const DownloadsScreen())),
          eintrag(Icons.notifications_outlined, 'Mein Team & Benachrichtigungen', session.meinTeamName ?? 'Push-Nachrichten einstellen', () => oeffne(const EinstellungenScreen())),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            TextButton(onPressed: () => oeffnen(context, apiBase), child: const Text('Website')),
            TextButton(onPressed: () => oeffnen(context, '$apiBase/kontakt.php'), child: const Text('Kontakt')),
            TextButton(onPressed: () => oeffnen(context, '$apiBase/impressum.php'), child: const Text('Impressum')),
            TextButton(onPressed: () => oeffnen(context, '$apiBase/datenschutz.php'), child: const Text('Datenschutz')),
          ]),
          const SizedBox(height: 8),
          const Center(child: Text('Pfalz Dart Liga e.V. · App 1.1', style: TextStyle(color: Pdl.muted, fontSize: 12))),
        ]),
      ),
    );
  }
}
