import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Spielerstamm: Kapitäne sehen ihre Mannschaft, die Ligaleitung alle.
class KaderScreen extends StatefulWidget {
  const KaderScreen({super.key});
  @override
  State<KaderScreen> createState() => _KaderScreenState();
}

class _KaderScreenState extends State<KaderScreen> {
  int? _team;
  bool _inaktiv = false;
  final _key = GlobalKey<DataViewState<Json>>();

  Future<void> _bearbeiten(Json d, [Json? s]) async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => SpielerFormular(daten: d, spieler: s, teamVorgabe: _team)));
    if (ok == true) _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SPIELERSTAMM')),
      body: DataView<Json>(
        key: _key,
        load: () async => obj(await Api.i.get('kader', {if (_team != null) 'team': '$_team', if (_inaktiv) 'inaktiv': '1'})),
        builder: (context, d, reload) {
          final alleTeams = d['alle_teams'] == true;
          final teams = objs(d['teams']);
          final spieler = objs(d['spieler']);
          return Stack(children: [
            PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
              if (alleTeams)
                DropdownButtonFormField<int?>(
                  value: _team,
                  isExpanded: true,
                  dropdownColor: Pdl.panel2,
                  decoration: deko('Mannschaft'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Alle Mannschaften')),
                    for (final t in teams) DropdownMenuItem<int?>(value: toInt(t['id']), child: Text(str(t['name']))),
                  ],
                  onChanged: (v) {
                    setState(() => _team = v);
                    _key.currentState?.reload();
                  },
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _inaktiv,
                activeColor: Pdl.gold,
                title: const Text('Inaktive Spieler anzeigen'),
                onChanged: (v) {
                  setState(() => _inaktiv = v);
                  _key.currentState?.reload();
                },
              ),
              if (spieler.isEmpty) const EmptyView('Keine Spieler gefunden.'),
              for (final s in spieler)
                PdlCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () => _bearbeiten(d, s),
                  child: Row(children: [
                    CircleAvatar(backgroundColor: Pdl.panel3, child: Text(initialen('${s['vorname']} ${s['nachname']}'), style: const TextStyle(color: Pdl.text2, fontSize: 13))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s['vorname']} ${s['nachname']}${str(s['spitzname']).isNotEmpty ? ' „${s['spitzname']}“' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text([if (alleTeams) str(s['team'], 'ohne Team'), if (str(s['passnummer']).isNotEmpty) 'Pass ${s['passnummer']}'].join(' · '),
                            style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                      ]),
                    ),
                    Wrap(spacing: 4, children: [
                      if (str(s['funktion']) != 'Spieler') StatusBadge(str(s['funktion']), color: str(s['funktion']) == 'Kapitän' ? Pdl.gold : Pdl.red),
                      if (s['aktiv'] != true) const StatusBadge('inaktiv', color: Pdl.muted),
                      if (s['oeffentlich'] != true) const StatusBadge('privat', color: Pdl.muted),
                    ]),
                  ]),
                ),
            ]),
            Positioned(
              right: 16,
              bottom: 16,
              child: SafeArea(child: GoldButton(label: 'Spieler anlegen', icon: Icons.person_add_alt_1, onPressed: () => _bearbeiten(d))),
            ),
          ]);
        },
      ),
    );
  }
}

class SpielerFormular extends StatefulWidget {
  const SpielerFormular({super.key, required this.daten, this.spieler, this.teamVorgabe});
  final Json daten;
  final Json? spieler;
  final int? teamVorgabe;
  @override
  State<SpielerFormular> createState() => _SpielerFormularState();
}

class _SpielerFormularState extends State<SpielerFormular> {
  final _form = GlobalKey<FormState>();
  late final _vorname = TextEditingController(text: str(widget.spieler?['vorname']));
  late final _nachname = TextEditingController(text: str(widget.spieler?['nachname']));
  late final _spitzname = TextEditingController(text: str(widget.spieler?['spitzname']));
  late final _pass = TextEditingController(text: str(widget.spieler?['passnummer']));
  late final _mail = TextEditingController(text: str(widget.spieler?['email']));
  late final _tel = TextEditingController(text: str(widget.spieler?['telefon']));
  late String _funktion = str(widget.spieler?['funktion'], 'Spieler');
  late bool _aktiv = widget.spieler == null ? true : widget.spieler!['aktiv'] == true;
  late bool _oeffentlich = widget.spieler == null ? true : widget.spieler!['oeffentlich'] == true;
  late int? _team = widget.spieler == null ? widget.teamVorgabe : intOrNull(widget.spieler!['mannschaft_id']);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_vorname, _nachname, _spitzname, _pass, _mail, _tel]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _alle => widget.daten['alle_teams'] == true;
  bool get _istIch => widget.spieler != null && toInt(widget.spieler!['id']) == toInt(widget.daten['eigene_spieler_id']);

  Future<void> _speichern() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = {
      'vorname': _vorname.text,
      'nachname': _nachname.text,
      'spitzname': _spitzname.text,
      'passnummer': _pass.text,
      'email': _mail.text,
      'telefon': _tel.text,
      'funktion': _funktion,
      'aktiv': _aktiv,
      'oeffentlich': _oeffentlich,
      if (_alle) 'mannschaft_id': _team,
    };
    try {
      final r = obj(await Api.i.post(widget.spieler == null ? 'kader' : 'kader/${widget.spieler!['id']}', body));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Gespeichert.'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _entfernen() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: const Text('Spieler entfernen?'),
        content: const Text('Spieler mit Einsätzen werden nur deaktiviert – Ergebnisse und Statistiken bleiben erhalten.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Entfernen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = obj(await Api.i.post('kader/${widget.spieler!['id']}/entfernen'));
      if (!mounted) return;
      meldung(context, str(r['message']));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      meldung(context, e.message, fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teams = objs(widget.daten['teams']);
    final funktionen = ['Spieler', 'Co-Kapitän', if (_alle || _funktion == 'Kapitän') 'Kapitän'];
    return Scaffold(
      appBar: AppBar(title: Text(widget.spieler == null ? 'NEUER SPIELER' : 'SPIELER BEARBEITEN')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          ContentWidth(
            max: 640,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(controller: _vorname, decoration: deko('Vorname *'), textCapitalization: TextCapitalization.words, validator: (v) => (v ?? '').trim().isEmpty ? 'Pflichtfeld' : null),
              const SizedBox(height: 12),
              TextFormField(controller: _nachname, decoration: deko('Nachname *'), textCapitalization: TextCapitalization.words, validator: (v) => (v ?? '').trim().isEmpty ? 'Pflichtfeld' : null),
              const SizedBox(height: 12),
              if (_alle) ...[
                DropdownButtonFormField<int?>(
                  value: teams.any((t) => toInt(t['id']) == _team) ? _team : null,
                  isExpanded: true,
                  dropdownColor: Pdl.panel2,
                  decoration: deko('Mannschaft'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('– ohne Mannschaft –')),
                    for (final t in teams) DropdownMenuItem<int?>(value: toInt(t['id']), child: Text(str(t['name']))),
                  ],
                  onChanged: (v) => setState(() => _team = v),
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<String>(
                value: funktionen.contains(_funktion) ? _funktion : 'Spieler',
                dropdownColor: Pdl.panel2,
                decoration: deko('Funktion',
                        helper: _alle
                            ? 'Jede Mannschaft hat genau einen Kapitän und Co-Kapitän. Wer die Funktion bekommt, übernimmt sie – der bisherige wird Spieler.'
                            : 'Wählst du einen neuen Co-Kapitän, wird der bisherige automatisch Spieler. Einen Kapitän legt die Ligaleitung fest.')
                    .copyWith(helperMaxLines: 3),
                items: [for (final f in funktionen) DropdownMenuItem(value: f, child: Text(f))],
                onChanged: _istIch ? null : (v) => setState(() => _funktion = v ?? 'Spieler'),
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _spitzname, decoration: deko('Spitzname (optional)')),
              const SizedBox(height: 12),
              TextFormField(controller: _pass, decoration: deko('Spielerpass-Nr. (optional)')),
              const SizedBox(height: 12),
              TextFormField(controller: _mail, keyboardType: TextInputType.emailAddress, decoration: deko('E-Mail (intern, optional)')),
              const SizedBox(height: 12),
              TextFormField(controller: _tel, keyboardType: TextInputType.phone, decoration: deko('Telefon (intern, optional)')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _aktiv,
                activeColor: Pdl.gold,
                title: const Text('Aktiv im Spielerstamm'),
                onChanged: _istIch ? null : (v) => setState(() => _aktiv = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _oeffentlich,
                activeColor: Pdl.gold,
                title: const Text('Name & Statistik öffentlich anzeigen'),
                subtitle: const Text('Ohne Freigabe erscheint der Spieler anonym (Datenschutz).', style: TextStyle(color: Pdl.muted)),
                onChanged: (v) => setState(() => _oeffentlich = v),
              ),
              const SizedBox(height: 16),
              GoldButton(label: 'Speichern', icon: Icons.check, expand: true, busy: _busy, onPressed: _speichern),
              if (widget.spieler != null && !_istIch && widget.spieler!['aktiv'] == true) ...[
                const SizedBox(height: 10),
                GoldButton(label: 'Spieler entfernen', icon: Icons.person_remove_alt_1, red: true, expand: true, onPressed: _entfernen),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
