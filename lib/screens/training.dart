import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Trainingsmodus (ab App 1.1.0 / Website 1.15.1): Trainingsabende mit Zu-/Absagen und Anwesenheit,
/// Link bzw. QR-Code für die Spieler, Bestenlisten und Fortschritt je Spieler.
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({super.key});
  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  int? team;
  bool vergangen = false;
  final _key = GlobalKey<DataViewState<Json>>();

  Future<void> _neuerAbend(Json d) async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AbendFormular(daten: d)));
    if (ok == true) _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('TRAINING')),
        body: DataView<Json>(
          key: _key,
          load: () async => obj(await Api.i.get('training', team != null ? {'team': '$team'} : null)),
          builder: (context, d, reload) {
            final abende = objs(d[vergangen ? 'vergangen' : 'kommend']);
            final teams = objs(d['teams']);
            return Stack(children: [
              PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
                if (d['alle'] == true)
                  DropdownButtonFormField<int>(
                    value: toInt(d['team']),
                    decoration: deko('Mannschaft'),
                    dropdownColor: Pdl.panel2,
                    items: [const DropdownMenuItem(value: 0, child: Text('Alle Mannschaften')), for (final t in teams) DropdownMenuItem(value: toInt(t['id']), child: Text(str(t['name'])))],
                    onChanged: (v) => setState(() {
                      team = v;
                      _key.currentState?.reload();
                    }),
                  )
                else
                  Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(str(d['team_name']), style: const TextStyle(color: Pdl.muted))),
                const SizedBox(height: 8),
                _LinkKarte(d: d, team: toInt(d['team']), neu: reload),
                Row(children: [
                  Expanded(child: BlockTitle(vergangen ? 'Vergangene Abende' : 'Nächste Trainingsabende')),
                  TextButton(onPressed: () => setState(() => vergangen = !vergangen), child: Text(vergangen ? 'Kommende' : 'Vergangene', style: const TextStyle(color: Pdl.goldHi))),
                ]),
                if (abende.isEmpty) EmptyView(vergangen ? 'Noch keine vergangenen Trainingsabende.' : 'Noch kein Training geplant – unten rechts anlegen.', icon: Icons.event_available),
                for (final a in abende) _AbendKachel(a: a, onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => AbendScreen(id: toInt(a['id']), team: team)));
                  reload();
                }),
                if (objs(d['bestenlisten']).isNotEmpty) ...[
                  const BlockTitle('Bestenlisten'),
                  for (final b in objs(d['bestenlisten']))
                    PdlCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(str(b['uebung']), style: const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        for (final (i, x) in objs(b['liste']).indexed)
                          InkWell(
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FortschrittScreen(spielerId: toInt(x['spieler_id']), team: team))),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(children: [
                                SizedBox(width: 24, child: Text('${i + 1}.', style: const TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w800))),
                                Expanded(child: Text(str(x['name']))),
                                Text(str(x['wert']), style: const TextStyle(fontWeight: FontWeight.w700)),
                              ]),
                            ),
                          ),
                      ]),
                    ),
                ],
                if (objs(d['kader']).isNotEmpty) ...[
                  const BlockTitle('Fortschritt je Spieler'),
                  PdlCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (final k in objs(d['kader']))
                        ListTile(
                          title: Text(str(k['name'])),
                          trailing: const Icon(Icons.show_chart, color: Pdl.goldHi),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FortschrittScreen(spielerId: toInt(k['id']), team: team))),
                        ),
                    ]),
                  ),
                ],
              ]),
              Positioned(
                right: 16,
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
                child: FloatingActionButton.extended(
                  backgroundColor: Pdl.gold,
                  foregroundColor: const Color(0xFF1A1205),
                  onPressed: () => _neuerAbend(d),
                  icon: const Icon(Icons.add),
                  label: const Text('Trainingsabend'),
                ),
              ),
            ]);
          },
        ),
      );
}

class _LinkKarte extends StatelessWidget {
  const _LinkKarte({required this.d, required this.team, required this.neu});
  final Json d;
  final int team;
  final Future<void> Function() neu;
  @override
  Widget build(BuildContext context) {
    final link = str(d['link']);
    if (d['aktiv'] != true || link.isEmpty) {
      return const PdlCard(child: Text('Der Trainingsmodus ist auf der Website ausgeschaltet (Verwaltung → Training → Übungen & Einstellungen).', style: TextStyle(color: Pdl.muted)));
    }
    return PdlCard(
      color: const Color(0xFF1E1A10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.qr_code_2, color: Pdl.goldHi),
          SizedBox(width: 8),
          Expanded(child: Text('Link für die Spieler', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
        ]),
        const SizedBox(height: 6),
        const Text('Damit sagen die Spieler zu oder ab, spielen Übungen, zählen ein freies Trainingsspiel und sehen ihren Fortschritt – ohne Anmeldung. Ergebnisse zählen nicht für die Tabelle.',
            style: TextStyle(color: Pdl.text2, fontSize: 13)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GoldButton(label: 'Öffnen', icon: Icons.open_in_new, onPressed: () => oeffnen(context, link)),
          GoldButton(
            label: 'Link kopieren',
            icon: Icons.copy,
            ghost: true,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: link));
              if (context.mounted) meldung(context, 'Link kopiert – z. B. in die Mannschafts-Gruppe einfügen.');
            },
          ),
          GoldButton(
            label: 'Neuer Link',
            icon: Icons.refresh,
            ghost: true,
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Neuen Link erzeugen?'),
                  content: const Text('Der bisherige Link und alle QR-Codes werden ungültig.'),
                  actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Erzeugen'))],
                ),
              );
              if (ok != true) return;
              try {
                await Api.i.post('training/link', {'aktion': 'erneuern', 'team': team});
                if (context.mounted) meldung(context, 'Neuer Link erzeugt.');
                await neu();
              } on ApiException catch (e) {
                if (context.mounted) meldung(context, e.message, fehler: true);
              }
            },
          ),
        ]),
      ]),
    );
  }
}

class _AbendKachel extends StatelessWidget {
  const _AbendKachel({required this.a, required this.onTap});
  final Json a;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => PdlCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: a['abgesagt'] == true ? Pdl.redTint : Pdl.goldTint, borderRadius: BorderRadius.circular(10)),
            child: Column(children: [
              Text(datum(a['datum']).split('.').first, style: const TextStyle(fontFamily: 'Anton', fontSize: 20, color: Pdl.goldHi)),
              Text(parseDt(a['datum']) != null ? monatKurz(parseDt(a['datum'])!) : '', style: const TextStyle(fontSize: 11, color: Pdl.text2)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(str(a['titel']), style: TextStyle(fontWeight: FontWeight.w800, decoration: a['abgesagt'] == true ? TextDecoration.lineThrough : null)),
              Text('${str(a['text'])}${str(a['ort']).isNotEmpty ? ' · ${a['ort']}' : ''}', style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
              const SizedBox(height: 4),
              a['abgesagt'] == true
                  ? const Text('abgesagt', style: TextStyle(color: Pdl.redHi, fontWeight: FontWeight.w700, fontSize: 12.5))
                  : Text('✓ ${toInt(a['zu'])}  ✗ ${toInt(a['ab'])}${toInt(a['vielleicht']) > 0 ? '  ? ${a['vielleicht']}' : ''}${a['vorbei'] == true ? '  · ${a['da']} da' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Pdl.muted),
        ]),
      );
}

/// Ein Trainingsabend: Zu-/Absagen und Anwesenheit der Spieler, Ergebnisse, absagen/löschen.
class AbendScreen extends StatefulWidget {
  const AbendScreen({super.key, required this.id, this.team});
  final int id;
  final int? team;
  @override
  State<AbendScreen> createState() => _AbendScreenState();
}

class _AbendScreenState extends State<AbendScreen> {
  final _key = GlobalKey<DataViewState<Json>>();
  final Map<int, String> status = {};
  final Map<int, bool?> da = {};
  bool geaendert = false, speichert = false;

  Future<void> _speichern() async {
    setState(() => speichert = true);
    try {
      await Api.i.post('training/abend/${widget.id}', {
        'aktion': 'teilnahme',
        'liste': [for (final id in {...status.keys, ...da.keys}) {'spieler': id, if (status.containsKey(id)) 'status': status[id], if (da.containsKey(id)) 'anwesend': da[id]}],
      });
      if (mounted) meldung(context, 'Gespeichert.');
      geaendert = false;
      status.clear();
      da.clear();
      _key.currentState?.reload();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
    if (mounted) setState(() => speichert = false);
  }

  Future<void> _aktion(String a, {bool serie = false}) async {
    try {
      await Api.i.post('training/abend/${widget.id}', {'aktion': a, if (serie) 'serie': true});
      if (!mounted) return;
      meldung(context, a == 'loeschen' ? 'Gelöscht.' : 'Gespeichert.');
      if (a == 'loeschen') {
        Navigator.pop(context, true);
      } else {
        _key.currentState?.reload();
      }
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('TRAININGSABEND')),
        body: DataView<Json>(
          key: _key,
          load: () async => obj(await Api.i.get('training/abend/${widget.id}', widget.team != null ? {'team': '${widget.team}'} : null)),
          builder: (context, d, reload) {
            final vorbei = d['vorbei'] == true || str(d['datum']) == DateTime.now().toIso8601String().substring(0, 10);
            final spieler = objs(d['spieler']);
            return PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 100), children: [
              PdlCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(str(d['titel']), style: const TextStyle(fontFamily: 'Anton', fontSize: 22, color: Pdl.goldHi)),
                  Text(str(d['text']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (str(d['ort']).isNotEmpty) Text(str(d['ort']), style: const TextStyle(color: Pdl.text2)),
                  if (str(d['notiz']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(str(d['notiz']), style: const TextStyle(color: Pdl.muted))),
                  const SizedBox(height: 8),
                  Text(d['abgesagt'] == true ? 'Abgesagt' : '✓ ${toInt(d['zu'])} Zusagen · ✗ ${toInt(d['ab'])} Absagen · ? ${toInt(d['vielleicht'])}${vorbei ? ' · ${toInt(d['da'])} anwesend' : ''}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: d['abgesagt'] == true ? Pdl.redHi : Pdl.text)),
                  if (d['bearbeiten'] == true) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      GoldButton(label: d['abgesagt'] == true ? 'Findet statt' : 'Absagen', ghost: true, icon: Icons.event_busy, onPressed: () => _aktion('absagen')),
                      GoldButton(label: 'Löschen', red: true, icon: Icons.delete_outline, onPressed: () async {
                        final w = await showDialog<String>(
                          context: context,
                          builder: (c) => SimpleDialog(title: const Text('Trainingsabend löschen?'), children: [
                            SimpleDialogOption(onPressed: () => Navigator.pop(c, 'eins'), child: const Text('Nur diesen Abend')),
                            if (d['serie'] == true) SimpleDialogOption(onPressed: () => Navigator.pop(c, 'serie'), child: const Text('Diesen und alle folgenden der Serie')),
                            SimpleDialogOption(onPressed: () => Navigator.pop(c), child: const Text('Abbrechen')),
                          ]),
                        );
                        if (w != null) _aktion('loeschen', serie: w == 'serie');
                      }),
                    ]),
                  ],
                ]),
              ),
              BlockTitle(vorbei ? 'Zu-/Absagen & Anwesenheit' : 'Zu- und Absagen'),
              if (spieler.isEmpty) const EmptyView('Keine aktiven Spieler.'),
              PdlCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (final s in spieler) _TeilnahmeZeile(
                    s: s,
                    status: status[toInt(s['id'])] ?? str(s['status'], 'offen'),
                    da: da.containsKey(toInt(s['id'])) ? da[toInt(s['id'])] : (s['anwesend'] as bool?),
                    zeigeDa: vorbei,
                    onStatus: (v) => setState(() {
                      status[toInt(s['id'])] = v;
                      geaendert = true;
                    }),
                    onDa: (v) => setState(() {
                      da[toInt(s['id'])] = v;
                      geaendert = true;
                    }),
                  ),
                ]),
              ),
              if (objs(d['ergebnisse']).isNotEmpty) ...[
                const BlockTitle('Ergebnisse an diesem Abend'),
                PdlCard(
                  child: Column(children: [
                    for (final e in objs(d['ergebnisse']))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          SizedBox(width: 46, child: Text(uhrzeit(e['zeit']), style: const TextStyle(color: Pdl.muted, fontSize: 12))),
                          Expanded(child: Text('${str(e['name'])} · ${str(e['uebung'])}', style: const TextStyle(fontSize: 13.5))),
                          Text(str(e['wert']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                        ]),
                      ),
                  ]),
                ),
              ],
              if (geaendert) Padding(padding: const EdgeInsets.only(top: 12), child: GoldButton(label: 'Speichern', icon: Icons.save, expand: true, busy: speichert, onPressed: _speichern)),
            ]);
          },
        ),
      );
}

class _TeilnahmeZeile extends StatelessWidget {
  const _TeilnahmeZeile({required this.s, required this.status, required this.da, required this.zeigeDa, required this.onStatus, required this.onDa});
  final Json s;
  final String status;
  final bool? da;
  final bool zeigeDa;
  final ValueChanged<String> onStatus;
  final ValueChanged<bool?> onDa;
  @override
  Widget build(BuildContext context) {
    Widget knopf(String wert, String zeichen, Color farbe) {
      final an = status == wert;
      return Padding(
        padding: const EdgeInsets.only(left: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () => onStatus(an ? 'offen' : wert),
          child: Container(
            width: 38,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: an ? farbe : Pdl.panel3, borderRadius: BorderRadius.circular(9), border: Border.all(color: Pdl.line2)),
            child: Text(zeichen, style: TextStyle(fontWeight: FontWeight.w800, color: an ? Colors.white : Pdl.muted)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(children: [
        Expanded(child: Text(str(s['name']), style: const TextStyle(fontWeight: FontWeight.w600))),
        knopf('zu', '✓', Pdl.ok),
        knopf('vielleicht', '?', Pdl.goldLo),
        knopf('ab', '✗', Pdl.red),
        if (zeigeDa) ...[
          const SizedBox(width: 10),
          Checkbox(value: da ?? false, activeColor: Pdl.gold, onChanged: (v) => onDa(v)),
        ],
      ]),
    );
  }
}

/// Neuer Trainingsabend (optional als Serie).
class AbendFormular extends StatefulWidget {
  const AbendFormular({super.key, required this.daten});
  final Json daten;
  @override
  State<AbendFormular> createState() => _AbendFormularState();
}

class _AbendFormularState extends State<AbendFormular> {
  DateTime tag = DateTime.now().add(const Duration(days: 1));
  DateTime? bis;
  TimeOfDay beginn = const TimeOfDay(hour: 19, minute: 30);
  TimeOfDay ende = const TimeOfDay(hour: 22, minute: 0);
  String wiederholung = '';
  late int team = toInt(widget.daten['team']);
  final titel = TextEditingController();
  final ort = TextEditingController();
  final notiz = TextEditingController();
  bool speichert = false;

  String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _t(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _speichern() async {
    setState(() => speichert = true);
    try {
      final r = obj(await Api.i.post('training/abend', {
        'datum': _d(tag), 'beginn': _t(beginn), 'ende': _t(ende), 'titel': titel.text, 'ort': ort.text, 'notiz': notiz.text,
        'mannschaft_id': team, 'wiederholung': wiederholung, if (wiederholung.isNotEmpty) 'bis': _d(bis ?? tag.add(const Duration(days: 84))),
      }));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Angelegt.'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
    if (mounted) setState(() => speichert = false);
  }

  @override
  Widget build(BuildContext context) {
    final teams = objs(widget.daten['teams']);
    Widget wahl(String label, String wert, VoidCallback tap) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(onTap: tap, child: InputDecorator(decoration: deko(label), child: Text(wert))),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('NEUES TRAINING')),
      body: PageList(children: [
        if (widget.daten['alle'] == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<int>(
              value: team,
              decoration: deko('Mannschaft'),
              dropdownColor: Pdl.panel2,
              items: [const DropdownMenuItem(value: 0, child: Text('Alle Mannschaften')), for (final t in teams) DropdownMenuItem(value: toInt(t['id']), child: Text(str(t['name'])))],
              onChanged: (v) => setState(() => team = v ?? 0),
            ),
          ),
        wahl('Datum', datum(_d(tag), wochentag: true), () async {
          final d = await showDatePicker(context: context, initialDate: tag, firstDate: DateTime.now().subtract(const Duration(days: 30)), lastDate: DateTime.now().add(const Duration(days: 730)));
          if (d != null) setState(() => tag = d);
        }),
        Row(children: [
          Expanded(child: wahl('Beginn', _t(beginn), () async {
            final t = await showTimePicker(context: context, initialTime: beginn);
            if (t != null) setState(() => beginn = t);
          })),
          const SizedBox(width: 12),
          Expanded(child: wahl('Ende', _t(ende), () async {
            final t = await showTimePicker(context: context, initialTime: ende);
            if (t != null) setState(() => ende = t);
          })),
        ]),
        Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: titel, decoration: deko('Titel', hint: 'Training'))),
        Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: ort, decoration: deko('Ort'))),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            value: wiederholung,
            decoration: deko('Wiederholen'),
            dropdownColor: Pdl.panel2,
            items: const [DropdownMenuItem(value: '', child: Text('Nein, einmalig')), DropdownMenuItem(value: 'woche', child: Text('Jede Woche')), DropdownMenuItem(value: 'zwei', child: Text('Alle zwei Wochen'))],
            onChanged: (v) => setState(() => wiederholung = v ?? ''),
          ),
        ),
        if (wiederholung.isNotEmpty)
          wahl('Wiederholen bis', datum(_d(bis ?? tag.add(const Duration(days: 84)))), () async {
            final d = await showDatePicker(context: context, initialDate: bis ?? tag.add(const Duration(days: 84)), firstDate: tag, lastDate: tag.add(const Duration(days: 730)));
            if (d != null) setState(() => bis = d);
          }),
        Padding(padding: const EdgeInsets.only(bottom: 16), child: TextField(controller: notiz, minLines: 2, maxLines: 5, decoration: deko('Hinweis für die Spieler', hint: 'z. B. Heute Doppel-Training'))),
        GoldButton(label: 'Anlegen', icon: Icons.check, expand: true, busy: speichert, onPressed: _speichern),
      ]),
    );
  }
}

/// Fortschritt eines Spielers: je Übung letzter Wert, Bestwert, Schnitt, Trend und Verlauf.
class FortschrittScreen extends StatelessWidget {
  const FortschrittScreen({super.key, required this.spielerId, this.team});
  final int spielerId;
  final int? team;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('FORTSCHRITT')),
        body: DataView<Json>(
          load: () async => obj(await Api.i.get('training/spieler/$spielerId', team != null ? {'team': '$team'} : null)),
          builder: (context, d, reload) {
            final l = objs(d['uebungen']);
            return PageList(children: [
              Text(str(d['name']), style: const TextStyle(fontFamily: 'Anton', fontSize: 24, color: Pdl.goldHi)),
              const SizedBox(height: 8),
              if (l.isEmpty) const EmptyView('Noch keine Trainingsergebnisse.', icon: Icons.show_chart),
              for (final u in l)
                PdlCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${str(u['name'])}  ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
                      Text('${toInt(u['n'])}×', style: const TextStyle(color: Pdl.muted)),
                      if (toInt(u['trend']) != 0) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(toInt(u['trend']) > 0 ? Icons.trending_up : Icons.trending_down, color: toInt(u['trend']) > 0 ? Pdl.ok : Pdl.redHi)),
                    ]),
                    const SizedBox(height: 6),
                    Wrap(spacing: 16, runSpacing: 4, children: [
                      Text.rich(TextSpan(children: [const TextSpan(text: 'Zuletzt ', style: TextStyle(color: Pdl.muted)), TextSpan(text: str(u['letzter']), style: const TextStyle(fontWeight: FontWeight.w700))])),
                      Text.rich(TextSpan(children: [const TextSpan(text: 'Bestwert ', style: TextStyle(color: Pdl.muted)), TextSpan(text: str(u['best']), style: const TextStyle(fontWeight: FontWeight.w700))])),
                      if (str(u['schnitt']).isNotEmpty) Text.rich(TextSpan(children: [const TextSpan(text: 'Ø letzte 5 ', style: TextStyle(color: Pdl.muted)), TextSpan(text: str(u['schnitt']), style: const TextStyle(fontWeight: FontWeight.w700))])),
                    ]),
                    if ((u['verlauf'] as List? ?? []).length >= 2) ...[
                      const SizedBox(height: 12),
                      SizedBox(height: 120, width: double.infinity, child: CustomPaint(painter: _Verlauf((u['verlauf'] as List).map((e) => (e as num).toDouble()).toList(), u['niedrig_besser'] == true))),
                    ],
                  ]),
                ),
            ]);
          },
        ),
      );
}

class _Verlauf extends CustomPainter {
  _Verlauf(this.werte, this.niedrigBesser);
  final List<double> werte;
  final bool niedrigBesser;
  @override
  void paint(Canvas canvas, Size size) {
    var lo = werte.reduce(math.min), hi = werte.reduce(math.max);
    if (hi == lo) { hi += 1; lo -= 1; }
    const links = 34.0, unten = 6.0;
    final b = size.width - links - 6, h = size.height - unten - 6;
    Offset p(int i) => Offset(links + b * (werte.length == 1 ? 0 : i / (werte.length - 1)), 6 + h * (1 - (werte[i] - lo) / (hi - lo)));
    final gitter = Paint()..color = Pdl.line2..strokeWidth = 1;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final v in [hi, (hi + lo) / 2, lo]) {
      final y = 6 + h * (1 - (v - lo) / (hi - lo));
      canvas.drawLine(Offset(links, y), Offset(size.width - 6, y), gitter);
      tp.text = TextSpan(text: v.abs() < 10 && v != v.roundToDouble() ? v.toStringAsFixed(1).replaceAll('.', ',') : v.round().toString(), style: const TextStyle(color: Pdl.muted, fontSize: 10));
      tp.layout();
      tp.paint(canvas, Offset(links - tp.width - 4, y - tp.height / 2));
    }
    final pfad = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < werte.length; i++) { pfad.lineTo(p(i).dx, p(i).dy); }
    canvas.drawPath(pfad, Paint()..color = Pdl.gold..strokeWidth = 2.5..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round);
    final best = niedrigBesser ? werte.reduce(math.min) : werte.reduce(math.max);
    for (var i = 0; i < werte.length; i++) {
      canvas.drawCircle(p(i), werte[i] == best ? 5 : 3, Paint()..color = werte[i] == best ? Pdl.goldHi : Pdl.text2);
    }
  }

  @override
  bool shouldRepaint(covariant _Verlauf old) => old.werte != werte;
}
