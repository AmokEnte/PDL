import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

const _statusFarbe = {'offen': Pdl.gold, 'genehmigt': Pdl.ok, 'abgelehnt': Pdl.red, 'zurueckgezogen': Pdl.muted};
const _statusText = {'offen': 'offen', 'genehmigt': 'genehmigt', 'abgelehnt': 'abgelehnt', 'zurueckgezogen': 'zurückgezogen'};

class VerlegungenScreen extends StatefulWidget {
  const VerlegungenScreen({super.key});
  @override
  State<VerlegungenScreen> createState() => _VerlegungenScreenState();
}

class _VerlegungenScreenState extends State<VerlegungenScreen> {
  final _key = GlobalKey<DataViewState<Json>>();

  Future<void> _entscheiden(Json v, bool genehmigen) async {
    final kommentar = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: Text(genehmigen ? 'Verlegung genehmigen?' : 'Verlegung ablehnen?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${v['heim']} – ${v['gast']}\nNeu: ${terminText(v['neuer_termin'])}'),
          const SizedBox(height: 12),
          TextField(controller: kommentar, maxLines: 3, decoration: deko('Kommentar (optional, wird mitgeteilt)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(genehmigen ? 'Genehmigen' : 'Ablehnen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = obj(await Api.i.post('verlegung/${v['id']}/entscheiden', {'genehmigen': genehmigen, 'kommentar': kommentar.text}));
      if (mounted) meldung(context, str(r['message']));
      _key.currentState?.reload();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
  }

  Future<void> _zurueckziehen(Json v) async {
    try {
      final r = obj(await Api.i.post('verlegung/${v['id']}/zurueckziehen'));
      if (mounted) meldung(context, str(r['message']));
      _key.currentState?.reload();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final leitung = session.can('verlegungen.entscheiden');
    return Scaffold(
      appBar: AppBar(title: Text(leitung ? 'VERLEGUNGSANTRÄGE' : 'SPIELVERLEGUNGEN')),
      body: DataView<Json>(
        key: _key,
        load: () async => obj(await Api.i.get('verlegungen')),
        builder: (context, d, reload) {
          final antraege = objs(d['antraege']);
          return Stack(children: [
            PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
              if (session.can('team.verlegung'))
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Verlegungen müssen von der Ligaleitung genehmigt werden. Bitte den neuen Termin vorher mit dem Gegner abstimmen.', style: TextStyle(color: Pdl.muted)),
                ),
              if (antraege.isEmpty) const EmptyView('Keine Verlegungsanträge vorhanden.', icon: Icons.event_available),
              for (final v in antraege)
                PdlCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${v['heim']} – ${v['gast']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                      StatusBadge(_statusText[v['status']] ?? str(v['status']), color: _statusFarbe[v['status']] ?? Pdl.muted),
                    ]),
                    Text('${v['liga']} · beantragt ${datum(v['beantragt_am'])}${str(v['beantragt_von']).isNotEmpty ? ' von ${v['beantragt_von']}' : ''}',
                        style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                    const SizedBox(height: 8),
                    Text('Bisher: ${terminText(v['alter_termin'])}', style: const TextStyle(color: Pdl.text2)),
                    Text('Neu: ${terminText(v['neuer_termin'])}${str(v['ort']).isNotEmpty ? ' · ${v['ort']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(str(v['grund']), style: const TextStyle(color: Pdl.text2)),
                    if (v['status'] != 'offen' && v['entschieden_am'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('Entschieden ${datum(v['entschieden_am'])}${str(v['kommentar']).isNotEmpty ? ': ${v['kommentar']}' : ''}', style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                      ),
                    if (v['status'] == 'offen') ...[
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (leitung) GoldButton(label: 'Genehmigen', icon: Icons.check, onPressed: () => _entscheiden(v, true)),
                        if (leitung) GoldButton(label: 'Ablehnen', icon: Icons.close, red: true, onPressed: () => _entscheiden(v, false)),
                        if (v['eigener'] == true) GoldButton(label: 'Zurückziehen', ghost: true, onPressed: () => _zurueckziehen(v)),
                      ]),
                    ],
                  ]),
                ),
            ]),
            if (session.can('team.verlegung'))
              Positioned(
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: GoldButton(
                    label: 'Verlegung beantragen',
                    icon: Icons.event_repeat,
                    onPressed: () async {
                      final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const VerlegungBeantragenScreen()));
                      if (ok == true) _key.currentState?.reload();
                    },
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class VerlegungBeantragenScreen extends StatefulWidget {
  const VerlegungBeantragenScreen({super.key, this.begegnungId});
  final int? begegnungId;
  @override
  State<VerlegungBeantragenScreen> createState() => _VerlegungBeantragenScreenState();
}

class _VerlegungBeantragenScreenState extends State<VerlegungBeantragenScreen> {
  int? _beg;
  int? _loc;
  DateTime? _termin;
  final _grund = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _beg = widget.begegnungId;
  }

  @override
  void dispose() {
    _grund.dispose();
    super.dispose();
  }

  Future<void> _terminWaehlen() async {
    final jetzt = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _termin ?? jetzt.add(const Duration(days: 7)),
      firstDate: jetzt,
      lastDate: jetzt.add(const Duration(days: 400)),
      locale: const Locale('de', 'DE'),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: _termin != null ? TimeOfDay.fromDateTime(_termin!) : const TimeOfDay(hour: 20, minute: 0));
    if (t == null) return;
    setState(() => _termin = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _senden() async {
    if (_beg == null || _termin == null || _grund.text.trim().length < 10) {
      meldung(context, 'Bitte Begegnung, neuen Termin und eine Begründung (mind. 10 Zeichen) angeben.', fehler: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = obj(await Api.i.post('verlegungen', {'begegnung_id': _beg, 'neuer_termin': apiDatum(_termin!), 'grund': _grund.text, 'location_id': _loc}));
      if (!mounted) return;
      meldung(context, str(r['message']));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('VERLEGUNG BEANTRAGEN')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('verlegungen')),
        builder: (context, d, reload) {
          final begs = objs(d['begegnungen']);
          final locs = objs(d['locations']);
          return PageList(children: [
            ContentWidth(
              max: 640,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Bitte stimme den neuen Termin vorher mit dem Gegner ab. Die Ligaleitung entscheidet, du wirst benachrichtigt.', style: TextStyle(color: Pdl.muted)),
                const SizedBox(height: 14),
                if (begs.isEmpty) const EmptyView('Keine verlegbaren Begegnungen.'),
                if (begs.isNotEmpty) ...[
                  DropdownButtonFormField<int?>(
                    value: begs.any((b) => toInt(b['id']) == _beg) ? _beg : null,
                    isExpanded: true,
                    dropdownColor: Pdl.panel2,
                    decoration: deko('Begegnung'),
                    items: [
                      for (final b in begs)
                        DropdownMenuItem<int?>(
                          value: toInt(b['id']),
                          child: Text('${datum(b['termin'], wochentag: true)} · ${obj(b['heim'])['name']} – ${obj(b['gast'])['name']}', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _beg = v),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _terminWaehlen,
                    borderRadius: BorderRadius.circular(10),
                    child: InputDecorator(
                      decoration: deko('Neuer Termin', suffix: const Icon(Icons.event, color: Pdl.gold)),
                      child: Text(_termin == null ? 'Datum & Uhrzeit wählen' : terminText(_termin!.toIso8601String()), style: TextStyle(color: _termin == null ? Pdl.muted : Pdl.text)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    value: _loc,
                    isExpanded: true,
                    dropdownColor: Pdl.panel2,
                    decoration: deko('Spielort (optional)'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('– unverändert –')),
                      for (final l in locs) DropdownMenuItem<int?>(value: toInt(l['id']), child: Text(str(l['name']))),
                    ],
                    onChanged: (v) => setState(() => _loc = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: _grund, maxLines: 4, maxLength: 2000, decoration: deko('Begründung', hint: 'z. B. Location geschlossen, Termin mit Gegner abgestimmt …')),
                  const SizedBox(height: 10),
                  GoldButton(label: 'Antrag stellen', icon: Icons.send, expand: true, busy: _busy, onPressed: _senden),
                ],
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
