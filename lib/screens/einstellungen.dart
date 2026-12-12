import 'package:flutter/material.dart';

import '../api.dart';
import '../push.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class EinstellungenScreen extends StatelessWidget {
  const EinstellungenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('EINSTELLUNGEN')),
      body: DataView<List<Json>>(
        load: () async => objs(await Api.i.get('teams')),
        builder: (context, teams, reload) => AnimatedBuilder(
          animation: session,
          builder: (context, _) => PageList(children: [
            const Eyebrow('Mein Team'),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              value: teams.any((t) => toInt(t['id']) == session.meinTeamId) ? session.meinTeamId : null,
              isExpanded: true,
              dropdownColor: Pdl.panel2,
              decoration: deko('Mein Team', helper: 'Dein Team wird in Spielplan und Tabelle hervorgehoben. Mit Push erhältst du seine Ergebnisse.'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('– kein Team –')),
                for (final t in teams) DropdownMenuItem<int?>(value: toInt(t['id']), child: Text(str(t['name']))),
              ],
              onChanged: (v) async {
                await Push.i.teamKuendigen(session.meinTeamId);
                final name = v == null ? null : str(teams.firstWhere((t) => toInt(t['id']) == v)['name']);
                await session.setMeinTeam(v, name);
                await Push.i.themenAktualisieren();
              },
            ),
            const SizedBox(height: 24),
            const Eyebrow('Push-Benachrichtigungen'),
            const SizedBox(height: 8),
            if (!Push.i.konfiguriert)
              const PdlCard(child: Text('Push-Benachrichtigungen sind in dieser App-Version noch nicht eingerichtet (Firebase-Zugang fehlt).', style: TextStyle(color: Pdl.muted)))
            else if (!Push.i.aktiv)
              const PdlCard(child: Text('Push-Benachrichtigungen konnten nicht aktiviert werden. Bitte erlaube Benachrichtigungen in den Systemeinstellungen.', style: TextStyle(color: Pdl.muted))),
            PdlCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                SwitchListTile(
                  value: session.pushNews,
                  activeColor: Pdl.gold,
                  title: const Text('Neue News'),
                  subtitle: const Text('Wenn ein neuer Beitrag veröffentlicht wird', style: TextStyle(color: Pdl.muted)),
                  onChanged: (v) async {
                    await session.setPush(news: v);
                    await Push.i.themenAktualisieren();
                  },
                ),
                SwitchListTile(
                  value: session.pushErgebnisse,
                  activeColor: Pdl.gold,
                  title: const Text('Alle Ergebnisse'),
                  subtitle: const Text('Jedes freigegebene Ergebnis der Liga', style: TextStyle(color: Pdl.muted)),
                  onChanged: (v) async {
                    await session.setPush(ergebnisse: v);
                    await Push.i.themenAktualisieren();
                  },
                ),
                SwitchListTile(
                  value: session.pushTeam,
                  activeColor: Pdl.gold,
                  title: const Text('Ergebnisse meines Teams'),
                  subtitle: Text(session.meinTeamName ?? 'Zuerst oben ein Team wählen', style: const TextStyle(color: Pdl.muted)),
                  onChanged: (v) async {
                    if (!v) await Push.i.teamKuendigen(session.meinTeamId);
                    await session.setPush(teamPush: v);
                    await Push.i.themenAktualisieren();
                  },
                ),
              ]),
            ),
            const SizedBox(height: 10),
            const Text(
              'Kapitäne und Ligaleitung erhalten nach dem Login zusätzlich persönliche Hinweise, z. B. wenn eine Verlegung entschieden wurde oder ein Ergebnis zur Freigabe wartet.',
              style: TextStyle(color: Pdl.muted, fontSize: 12.5),
            ),
          ]),
        ),
      ),
    );
  }
}
