import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../push.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'begegnung.dart';
import 'locations.dart';
import 'statistik.dart';

class MannschaftenScreen extends StatefulWidget {
  const MannschaftenScreen({super.key});
  @override
  State<MannschaftenScreen> createState() => _MannschaftenScreenState();
}

class _MannschaftenScreenState extends State<MannschaftenScreen> {
  String _suche = '';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MANNSCHAFTEN')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('mannschaften')),
        builder: (context, d, reload) {
          final gruppen = objs(d['gruppen']);
          bool passt(Json t) => _suche.isEmpty || '${t['name']} ${t['spielstaette']} ${t['ort']}'.toLowerCase().contains(_suche.toLowerCase());
          return PageList(children: [
            TextField(decoration: deko('Mannschaft, Verein oder Ort suchen', suffix: const Icon(Icons.search, color: Pdl.muted)), onChanged: (v) => setState(() => _suche = v)),
            if (gruppen.isEmpty) ...[const SizedBox(height: 16), const EmptyView('Für diese Saison sind noch keine Mannschaften gemeldet.')],
            for (final g in gruppen)
              if (objs(g['teams']).any(passt)) ...[
                BlockTitle(str(obj(g['liga'])['name'])),
                ResponsiveGrid(minBreite: 320, children: [
                  for (final t in objs(g['teams']).where(passt))
                    PdlCard(
                      margin: EdgeInsets.zero,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MannschaftScreen(id: toInt(t['id'])))),
                      child: Row(children: [
                        TeamBadge(name: str(t['name']), kurz: t['kurz']?.toString(), size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(str(t['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            const SizedBox(height: 4),
                            Text('${str(t['spielstaette'], '–')}${str(t['ort']).isNotEmpty ? ', ${t['ort']}' : ''} · ${t['spieler']} Spieler',
                                style: const TextStyle(color: Pdl.text2, fontSize: 12.5)),
                          ]),
                        ),
                        if (toInt(t['id']) == session.meinTeamId) const Icon(Icons.star_rounded, color: Pdl.gold),
                      ]),
                    ),
                ]),
              ],
          ]);
        },
      ),
    );
  }
}

class MannschaftScreen extends StatelessWidget {
  const MannschaftScreen({super.key, required this.id});
  final int id;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MANNSCHAFT')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('mannschaft/$id')),
        builder: (context, m, reload) {
          final platz = m['platz'] == null ? null : obj(m['platz']);
          final liga = m['liga'] == null ? null : obj(m['liga']);
          final ort = m['spielstaette'] == null ? null : obj(m['spielstaette']);
          final kader = objs(m['kader']);
          final spiele = objs(m['spiele']);
          return PageList(children: [
            Row(children: [
              TeamBadge(name: str(m['name']), kurz: m['kurz']?.toString(), size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (liga != null) Eyebrow('${liga['name']} · Saison ${liga['saison']}'),
                  const SizedBox(height: 4),
                  GoldTitle(str(m['name']), size: 28),
                  if (str(obj(m['spielstaette'])['name']).isNotEmpty) Text(str(obj(m['spielstaette'])['name']), style: const TextStyle(color: Pdl.text2)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            AnimatedBuilder(
              animation: session,
              builder: (context, _) {
                final mein = session.meinTeamId == id;
                return Wrap(spacing: 8, runSpacing: 8, children: [
                  GoldButton(
                    label: mein ? 'Mein Team ✓' : 'Als mein Team festlegen',
                    icon: mein ? Icons.star_rounded : Icons.star_outline_rounded,
                    ghost: mein,
                    onPressed: () async {
                      final alt = session.meinTeamId;
                      if (mein) {
                        await Push.i.teamKuendigen(alt);
                        await session.setMeinTeam(null, null);
                      } else {
                        await Push.i.teamKuendigen(alt);
                        await session.setMeinTeam(id, str(m['name']));
                      }
                      await Push.i.themenAktualisieren();
                      if (context.mounted) meldung(context, mein ? 'Mein Team entfernt.' : '${m['name']} ist jetzt dein Team – du wirst über Ergebnisse informiert.');
                    },
                  ),
                  if (m['kalender'] != null)
                    GoldButton(
                      label: 'Spiele in den Kalender',
                      icon: Icons.event_available,
                      ghost: true,
                      // Abo-Link: die Kalender-App übernimmt Verlegungen automatisch; sonst Datei-Download
                      onPressed: () async {
                        final abo = str(m['kalender_abo']);
                        var ok = false;
                        if (abo.isNotEmpty) {
                          try {
                            ok = await launchUrl(Uri.parse(abo), mode: LaunchMode.externalApplication);
                          } catch (_) {}
                        }
                        if (!ok && context.mounted) await oeffnen(context, str(m['kalender']));
                      },
                    ),
                ]);
              },
            ),
            if (platz != null) ...[
              const SizedBox(height: 14),
              ResponsiveGrid(minBreite: 150, abstand: 10, children: [
                KpiTile(label: 'Platz', value: '${platz['platz']}.'),
                KpiTile(label: 'Punkte', value: '${platz['punkte']}'),
                KpiTile(label: 'Bilanz', value: '${platz['s']}-${platz['u']}-${platz['n']}'),
                KpiTile(label: 'Leg-Diff.', value: signed(toInt(platz['legs_diff']))),
              ]),
            ],
            if (ort != null) ...[
              const BlockTitle('Spielstätte'),
              PdlCard(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LocationsScreen())),
                child: Row(children: [
                  const Icon(Icons.place, color: Pdl.red),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(str(ort['name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(str(ort['adresse']), style: const TextStyle(color: Pdl.muted)),
                    ]),
                  ),
                ]),
              ),
            ],
            const BlockTitle('Spielerstamm'),
            if (kader.isEmpty) const EmptyView('Noch keine Spieler gemeldet.'),
            PdlCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(children: [
                for (final s in kader)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(backgroundColor: Pdl.panel3, child: Text(initialen(str(s['name'])), style: const TextStyle(color: Pdl.text2, fontSize: 13))),
                    title: Text(str(s['name'])),
                    trailing: str(s['funktion']) == 'Spieler' ? null : StatusBadge(str(s['funktion']), color: str(s['funktion']) == 'Kapitän' ? Pdl.gold : Pdl.red),
                    onTap: s['oeffentlich'] == true ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => SpielerScreen(id: toInt(s['id'])))) : null,
                  ),
              ]),
            ),
            const BlockTitle('Spielplan'),
            if (spiele.isEmpty) const EmptyView('Noch keine Begegnungen angesetzt.'),
            ResponsiveGrid(minBreite: 340, children: [
              for (final b in spiele) MatchTile(b: b, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BegegnungScreen(id: toInt(b['id']))))),
            ]),
          ]);
        },
      ),
    );
  }
}
