import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'news.dart';
import 'spielplan.dart';
import 'start.dart';
import 'tabelle.dart';

class TurniereScreen extends StatefulWidget {
  const TurniereScreen({super.key});
  @override
  State<TurniereScreen> createState() => _TurniereScreenState();
}

class _TurniereScreenState extends State<TurniereScreen> {
  int? _saison;
  final _key = GlobalKey<DataViewState<Json>>();

  static const _status = {
    'geplant': ('Geplant', Pdl.muted),
    'anmeldung': ('Anmeldung offen', Pdl.ok),
    'laufend': ('Läuft', Pdl.red),
    'abgeschlossen': ('Abgeschlossen', Pdl.gold),
    'abgesagt': ('Abgesagt', Pdl.red),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TURNIERE & LIGEN')),
      body: DataView<Json>(
        key: _key,
        load: () async => obj(await Api.i.get('turniere', {if (_saison != null) 'saison': '$_saison'})),
        builder: (context, d, reload) {
          final saisons = objs(d['saisons']);
          final ligen = objs(d['ligen']);
          final turniere = objs(d['turniere']);
          final kommend = turniere.where((t) => ['geplant', 'anmeldung', 'laufend'].contains(t['status'])).toList();
          final vorbei = turniere.where((t) => ['abgeschlossen', 'abgesagt'].contains(t['status'])).toList().reversed.toList();
          return PageList(children: [
            if (saisons.length > 1)
              DropdownButtonFormField<int>(
                value: toInt(d['saison_id']),
                dropdownColor: Pdl.panel2,
                decoration: deko('Saison'),
                items: [for (final s in saisons) DropdownMenuItem(value: toInt(s['id']), child: Text('${s['name']}${s['aktiv'] == true ? ' (aktuell)' : ''}'))],
                onChanged: (v) {
                  setState(() => _saison = v);
                  _key.currentState?.reload();
                },
              ),
            const SectionHeader(title: 'Saisonübersicht', eyebrow: 'Ligen'),
            if (ligen.isEmpty) const EmptyView('Für diese Saison sind noch keine Ligen angelegt.'),
            ResponsiveGrid(minBreite: 320, children: [
              for (final l in ligen)
                PdlCard(
                  margin: EdgeInsets.zero,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${l['typ']} · ${l['disziplin']}'.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Pdl.gold)),
                    Text(str(l['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                    const SizedBox(height: 6),
                    Text('${l['spielart']} · ${l['modus']} · ${l['teams'] ?? 0} Teams', style: const TextStyle(color: Pdl.text2)),
                    if (l['fuehrung'] != null) Text('Führung: ${obj(l['fuehrung'])['name']} (${obj(l['fuehrung'])['punkte']} Pkt.)', style: const TextStyle(color: Pdl.text2)),
                    if (l['naechster'] != null) Text('Nächster Termin: ${datum(l['naechster'], wochentag: true)}', style: const TextStyle(color: Pdl.text2)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: toInt(l['gesamt']) == 0 ? 0 : toInt(l['gespielt']) / toInt(l['gesamt']),
                        minHeight: 8,
                        backgroundColor: Pdl.panel3,
                        color: Pdl.gold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${l['gespielt']} / ${l['gesamt']} Begegnungen gespielt', style: const TextStyle(color: Pdl.muted, fontSize: 12)),
                    if (str(l['beschreibung']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(str(l['beschreibung']), style: const TextStyle(color: Pdl.muted, fontSize: 13))),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      GoldButton(label: 'Tabelle', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TabelleScreen()))),
                      GoldButton(label: 'Spielplan', ghost: true, onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SpielplanScreen()))),
                    ]),
                  ]),
                ),
            ]),
            const SectionHeader(title: 'Turniere', eyebrow: 'Termine & Anmeldung'),
            if (kommend.isEmpty) const EmptyView('Aktuell sind keine Turniere geplant.'),
            for (final t in kommend) _TurnierKarte(t: t, status: _status),
            if (vorbei.isNotEmpty) ...[
              const SectionHeader(title: 'Ergebnisse', eyebrow: 'Abgeschlossene Turniere'),
              for (final t in vorbei) _TurnierKarte(t: t, status: _status),
            ],
          ]);
        },
      ),
    );
  }
}

class _TurnierKarte extends StatelessWidget {
  const _TurnierKarte({required this.t, required this.status});
  final Json t;
  final Map<String, (String, Color)> status;
  @override
  Widget build(BuildContext context) {
    final st = status[str(t['status'])] ?? ('', Pdl.muted);
    final erg = objs(t['ergebnisse']);
    Widget fakt(String k, String? v) => v == null || v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$k: ', style: const TextStyle(color: Pdl.muted)),
              TextSpan(text: v, style: const TextStyle(color: Pdl.text2)),
            ])),
          );
    return PdlCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DatumKachel(datum: parseDt(t['datum'])),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 4, children: [StatusBadge(st.$1, color: st.$2), StatusBadge(str(t['disziplin']))]),
            const SizedBox(height: 6),
            Text(str(t['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            fakt('Beginn', t['beginn'] == null ? null : '${t['beginn']} Uhr'),
            fakt('Ort', t['ort']?.toString()),
            fakt('Modus', t['modus']?.toString()),
            fakt('Startgeld', t['startgeld'] == null ? null : '${zahl(t['startgeld'])} €'),
            fakt('Plätze', t['max_teilnehmer'] == null ? null : 'max. ${t['max_teilnehmer']}'),
            fakt('Meldeschluss', t['anmeldeschluss'] == null ? null : datum(t['anmeldeschluss'])),
            fakt('Anmeldung', t['anmeldung']?.toString()),
            if (str(t['beschreibung']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: FormatText(str(t['beschreibung']))),
            if (erg.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final e in erg.take(8))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: toInt(e['platz']) == 1 ? Pdl.goldButton : null,
                        color: toInt(e['platz']) == 1 ? null : (toInt(e['platz']) == 2 ? const Color(0xFFD7D5CF) : (toInt(e['platz']) == 3 ? const Color(0xFFB07A45) : Pdl.panel3)),
                      ),
                      child: Text('${e['platz']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: toInt(e['platz']) <= 3 ? const Color(0xFF1A1205) : Pdl.text)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${e['name']}${str(e['bemerkung']).isNotEmpty ? ' · ${e['bemerkung']}' : ''}')),
                  ]),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}
