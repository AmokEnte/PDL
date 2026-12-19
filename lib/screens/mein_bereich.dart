import 'package:flutter/material.dart';

import '../api.dart';
import '../push.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'begegnung.dart';
import 'ergebnis_erfassen.dart';
import 'freigaben.dart';
import 'kader.dart';
import 'nachrichten.dart';
import 'news_admin.dart';
import 'training.dart';
import 'verwaltung.dart';
import 'verlegungen.dart';

class MeinBereichScreen extends StatefulWidget {
  const MeinBereichScreen({super.key});
  @override
  State<MeinBereichScreen> createState() => _MeinBereichScreenState();
}

class _MeinBereichScreenState extends State<MeinBereichScreen> {
  final _key = GlobalKey<DataViewState<Json>>();

  Future<void> _oeffne(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MEIN BEREICH'), actions: [
        IconButton(
          tooltip: 'Abmelden',
          icon: const Icon(Icons.logout),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                backgroundColor: Pdl.panel2,
                title: const Text('Abmelden?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
                  TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Abmelden')),
                ],
              ),
            );
            if (ok == true) {
              await session.abmelden(pushToken: Push.i.token);
              if (context.mounted) Navigator.pop(context);
            }
          },
        ),
      ]),
      body: DataView<Json>(
        key: _key,
        load: () async {
          final d = obj(await Api.i.get('mein/uebersicht'));
          session.benutzer = obj(d['benutzer']);
          return d;
        },
        builder: (context, d, reload) {
          final u = obj(d['benutzer']);
          final z = obj(d['zahlen']);
          final team = u['team'] == null ? null : obj(u['team']);
          final spiele = objs(d['team_spiele']);
          final verwaltung = session.admin ||
              session.canAny(const ['ligen.verwalten', 'liga.termine', 'spielplan.verwalten', 'turniere.verwalten', 'mannschaften.verwalten', 'spieler.verwalten',
                  'locations.verwalten', 'downloads.verwalten', 'sponsoren.verwalten', 'vorstand.verwalten', 'benutzer.verwalten', 'rollen.verwalten',
                  'einstellungen.verwalten', 'protokoll.ansehen']);
          final kacheln = <Widget>[
            KpiTile(
              label: 'Nachrichten',
              value: toInt(z['nachrichten']) > 0 ? '${z['nachrichten']}' : '✉',
              warn: toInt(z['nachrichten']) > 0,
              sub: toInt(z['nachrichten']) > 0 ? 'ungelesen' : 'Postfach & Chat',
              onTap: () => _oeffne(const NachrichtenScreen()),
            ),
            if (session.can('kontakt.ansehen'))
              KpiTile(
                label: 'Kontaktanfragen',
                value: '${z['kontakt'] ?? 0}',
                warn: toInt(z['kontakt']) > 0,
                sub: 'vom Kontaktformular',
                onTap: () => _oeffne(Scaffold(appBar: AppBar(title: const Text('KONTAKTANFRAGEN')), body: const KontaktanfragenView())),
              ),
            if (verwaltung) KpiTile(label: 'Verwaltung', value: '⚙', sub: 'Spielbetrieb, Stammdaten, Inhalte, System', onTap: () => _oeffne(const VerwaltungScreen())),
            if (session.can('benutzer.verwalten'))
              KpiTile(label: 'Zugangsanfragen', value: '${z['freigaben'] ?? 0}', warn: toInt(z['freigaben']) > 0, sub: 'prüfen & freigeben', onTap: () => _oeffne(const FreigabenScreen())),
            if (session.canAny(['verlegungen.entscheiden', 'team.verlegung']))
              KpiTile(
                label: 'Verlegungen',
                value: session.can('verlegungen.entscheiden') ? '${z['verlegungen'] ?? 0}' : '⇄',
                warn: toInt(z['verlegungen']) > 0,
                sub: session.can('verlegungen.entscheiden') ? 'offene Anträge' : 'beantragen & Status',
                onTap: () => _oeffne(const VerlegungenScreen()),
              ),
            if (session.canAny(['ergebnisse.verwalten', 'ergebnisse.freigeben', 'team.ergebnisse']))
              KpiTile(
                label: 'Ergebnisse',
                value: session.can('ergebnisse.freigeben') ? '${z['ergebnisse_gemeldet'] ?? 0}' : '✎',
                warn: toInt(z['ergebnisse_gemeldet']) > 0,
                sub: session.can('ergebnisse.freigeben') ? 'zur Freigabe · ${z['ergebnisse_offen'] ?? 0} ausstehend' : 'eintragen',
                onTap: () => _oeffne(const ErgebnisseListeScreen()),
              ),
            if (session.canAny(['spieler.verwalten', 'team.spieler']))
              KpiTile(label: 'Spielerstamm', value: '♟', sub: session.can('spieler.verwalten') ? 'alle Mannschaften' : 'Spieler anlegen & bearbeiten', onTap: () => _oeffne(const KaderScreen())),
            if (session.can('news.verwalten')) KpiTile(label: 'News', value: '✦', sub: 'schreiben & veröffentlichen', onTap: () => _oeffne(const NewsAdminScreen())),
            if (session.canAny(['team.training', 'training.verwalten'])) KpiTile(label: 'Training', value: '⏱', sub: 'Trainingsabende, Zu-/Absagen, Fortschritt', onTap: () => _oeffne(const TrainingScreen())),
          ];
          return PageList(children: [
            Row(children: [
              CircleAvatar(radius: 28, backgroundColor: Pdl.gold, child: Text(initialen('${u['vorname']} ${u['nachname']}'), style: const TextStyle(color: Color(0xFF1A1205), fontWeight: FontWeight.w800))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hallo ${u['vorname']}!', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  Text([str(u['rolle']), if (team != null) '${team['funktion'] ?? ''} ${team['name']}'.trim()].join(' · '), style: const TextStyle(color: Pdl.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            if (kacheln.isEmpty)
              const EmptyView('Dein Konto hat noch keine Rechte in der App. Für Kapitänsrechte muss es mit einem Spieler (Kapitän/Co-Kapitän) verknüpft sein – bitte wende dich an die Ligaleitung.'),
            ResponsiveGrid(minBreite: 165, abstand: 10, children: kacheln),
            if (team != null) ...[
              SectionHeader(title: str(team['name']), eyebrow: 'Anstehende Begegnungen'),
              if (spiele.isEmpty) const EmptyView('Keine offenen Begegnungen.'),
              for (final b in spiele)
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  MatchTile(b: b, zeigeLiga: true, onTap: () => _oeffne(BegegnungScreen(id: toInt(b['id'])))),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14, top: 0),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      if (session.can('team.ergebnisse') && b['ergebnis_status'] != 'freigegeben')
                        GoldButton(label: 'Ergebnis eintragen', icon: Icons.edit_note, onPressed: () => _oeffne(ErgebnisErfassenScreen(id: toInt(b['id'])))),
                      if (session.can('team.verlegung'))
                        GoldButton(label: 'Verlegung', icon: Icons.event_repeat, ghost: true, onPressed: () => _oeffne(VerlegungBeantragenScreen(begegnungId: toInt(b['id'])))),
                    ]),
                  ),
                ]),
            ],
            const SizedBox(height: 20),
            Center(
              child: TextButton.icon(
                onPressed: () => oeffnen(context, '$apiBase/admin/index.php'),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Backend auf der Website öffnen'),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
