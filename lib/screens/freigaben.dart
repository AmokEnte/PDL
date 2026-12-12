import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Neue Zugangsanfragen (Kapitäne / Co-Kapitäne) prüfen und freischalten.
class FreigabenScreen extends StatefulWidget {
  const FreigabenScreen({super.key});
  @override
  State<FreigabenScreen> createState() => _FreigabenScreenState();
}

class _FreigabenScreenState extends State<FreigabenScreen> {
  final _key = GlobalKey<DataViewState<Json>>();

  Future<void> _freigeben(Json a, Json d) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Pdl.panel2,
      builder: (_) => _FreigabeSheet(anfrage: a, daten: d),
    );
    if (ok == true) _key.currentState?.reload();
  }

  Future<void> _ablehnen(Json a) async {
    final grund = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: const Text('Anfrage ablehnen?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${a['name']} (${a['email']}) wird per E-Mail informiert.'),
          const SizedBox(height: 12),
          TextField(controller: grund, maxLines: 3, decoration: deko('Begründung (optional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ablehnen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = obj(await Api.i.post('admin/freigabe/${a['id']}/ablehnen', {'grund': grund.text}));
      if (mounted) meldung(context, str(r['message']));
      _key.currentState?.reload();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ZUGANGSANFRAGEN')),
      body: DataView<Json>(
        key: _key,
        load: () async => obj(await Api.i.get('admin/freigaben')),
        builder: (context, d, reload) {
          final anfragen = objs(d['anfragen']);
          return PageList(children: [
            if (anfragen.isEmpty) const EmptyView('Keine offenen Anfragen.', icon: Icons.how_to_reg),
            ResponsiveGrid(minBreite: 380, children: [
              for (final a in anfragen)
                PdlCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(str(a['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                      StatusBadge(str(a['funktion'], 'Kapitän')),
                    ]),
                    const SizedBox(height: 4),
                    Text(str(a['email']), style: const TextStyle(color: Pdl.text2)),
                    if (str(a['telefon']).isNotEmpty) Text(str(a['telefon']), style: const TextStyle(color: Pdl.text2)),
                    const SizedBox(height: 6),
                    Text(
                      a['mannschaft'] != null ? 'Mannschaft: ${a['mannschaft']}' : (str(a['mannschaft_neu']).isNotEmpty ? 'Neue Mannschaft: ${a['mannschaft_neu']}' : 'Keine Mannschaft angegeben'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (str(a['nachricht']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('„${a['nachricht']}“', style: const TextStyle(color: Pdl.muted))),
                    Text('Angefragt ${datum(a['erstellt_am'])}', style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      GoldButton(label: 'Freischalten', icon: Icons.check, onPressed: () => _freigeben(a, d)),
                      GoldButton(label: 'Ablehnen', icon: Icons.close, red: true, onPressed: () => _ablehnen(a)),
                    ]),
                  ]),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}

class _FreigabeSheet extends StatefulWidget {
  const _FreigabeSheet({required this.anfrage, required this.daten});
  final Json anfrage;
  final Json daten;
  @override
  State<_FreigabeSheet> createState() => _FreigabeSheetState();
}

class _FreigabeSheetState extends State<_FreigabeSheet> {
  int? _rolle;
  int? _team;
  late final _neu = TextEditingController(text: str(widget.anfrage['mannschaft_neu']));
  bool _ersetzen = false;
  bool _busy = false;

  List<Json> get _rollen => objs(widget.daten['rollen']);

  @override
  void initState() {
    super.initState();
    final wunsch = str(widget.anfrage['funktion']) == 'Co-Kapitän' ? 'co_kapitaen' : 'kapitaen';
    for (final r in _rollen) {
      if (r['system'] == wunsch) _rolle = toInt(r['id']);
    }
    _team = intOrNull(widget.anfrage['mannschaft_id']);
  }

  @override
  void dispose() {
    _neu.dispose();
    super.dispose();
  }

  bool get _teamRolle => _rollen.any((r) => toInt(r['id']) == _rolle && r['team'] == true);

  Future<void> _senden() async {
    setState(() => _busy = true);
    try {
      final r = obj(await Api.i.post('admin/freigabe/${widget.anfrage['id']}', {
        'rolle_id': _rolle,
        'mannschaft_id': _team,
        'neues_team': _team == null ? _neu.text : '',
        'ersetzen': _ersetzen,
      }));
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
    final teams = objs(widget.daten['teams']);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GoldTitle('${widget.anfrage['name']}'.toUpperCase(), size: 22),
          const SizedBox(height: 14),
          DropdownButtonFormField<int?>(
            value: _rolle,
            isExpanded: true,
            dropdownColor: Pdl.panel3,
            decoration: deko('Rolle'),
            items: [for (final r in _rollen) DropdownMenuItem<int?>(value: toInt(r['id']), child: Text(str(r['name'])))],
            onChanged: (v) => setState(() => _rolle = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            value: teams.any((t) => toInt(t['id']) == _team) ? _team : null,
            isExpanded: true,
            dropdownColor: Pdl.panel3,
            decoration: deko('Mannschaft'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('– keine / neue Mannschaft –')),
              for (final t in teams) DropdownMenuItem<int?>(value: toInt(t['id']), child: Text(str(t['name']))),
            ],
            onChanged: (v) => setState(() => _team = v),
          ),
          if (_team == null) ...[
            const SizedBox(height: 12),
            TextField(controller: _neu, decoration: deko('Neue Mannschaft anlegen (optional)')),
          ],
          if (_teamRolle)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _ersetzen,
              activeColor: Pdl.gold,
              title: const Text('Bisherigen Kapitän/Co-Kapitän ersetzen'),
              subtitle: const Text('Der bisherige Funktionsträger wird zum Spieler.', style: TextStyle(color: Pdl.muted)),
              onChanged: (v) => setState(() => _ersetzen = v),
            ),
          const SizedBox(height: 16),
          GoldButton(label: 'Zugang freischalten', icon: Icons.how_to_reg, expand: true, busy: _busy, onPressed: _rolle == null ? null : _senden),
        ]),
      ),
    );
  }
}
