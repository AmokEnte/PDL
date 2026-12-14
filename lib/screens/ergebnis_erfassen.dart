import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Liste der Begegnungen zum Eintragen bzw. Freigeben.
class ErgebnisseListeScreen extends StatefulWidget {
  const ErgebnisseListeScreen({super.key});
  @override
  State<ErgebnisseListeScreen> createState() => _ErgebnisseListeScreenState();
}

class _ErgebnisseListeScreenState extends State<ErgebnisseListeScreen> {
  String _filter = 'faellig';
  final _key = GlobalKey<DataViewState<List<Json>>>();
  static const _filterNamen = {'faellig': 'Fällig', 'live': 'Live', 'gemeldet': 'Zur Freigabe', 'offen': 'Ohne Ergebnis', 'freigegeben': 'Freigegeben', 'alle': 'Alle'};

  @override
  Widget build(BuildContext context) {
    final leitung = session.canAny(['ergebnisse.verwalten', 'ergebnisse.freigeben']);
    return Scaffold(
      appBar: AppBar(title: Text(leitung ? 'ERGEBNISSE' : 'MEINE ERGEBNISSE')),
      body: DataView<List<Json>>(
        key: _key,
        load: () async => objs(await Api.i.get('ergebnisse', {'filter': _filter})),
        builder: (context, liste, reload) => PageList(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final e in _filterNamen.entries)
                if (leitung || e.key != 'gemeldet')
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: _filter == e.key,
                      showCheckmark: false,
                      selectedColor: Pdl.gold,
                      backgroundColor: Pdl.panel,
                      side: const BorderSide(color: Pdl.line2),
                      labelStyle: TextStyle(color: _filter == e.key ? const Color(0xFF1A1205) : Pdl.text2, fontWeight: FontWeight.w700),
                      onSelected: (_) {
                        setState(() => _filter = e.key);
                        _key.currentState?.reload();
                      },
                    ),
                  ),
            ]),
          ),
          const SizedBox(height: 12),
          if (liste.isEmpty) const EmptyView('Keine Begegnungen für diesen Filter.'),
          ResponsiveGrid(minBreite: 340, children: [
            for (final b in liste)
              MatchTile(
                b: b,
                zeigeLiga: true,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => ErgebnisErfassenScreen(id: toInt(b['id']))));
                  _key.currentState?.reload();
                },
              ),
          ]),
        ]),
      ),
    );
  }
}

/// Ergebniserfassung: Aufstellung · 16 Einzel in 4 Blöcken + 4 Doppel · Statistik
class ErgebnisErfassenScreen extends StatefulWidget {
  const ErgebnisErfassenScreen({super.key, required this.id});
  final int id;
  @override
  State<ErgebnisErfassenScreen> createState() => _ErgebnisErfassenScreenState();
}

class _ErgebnisErfassenScreenState extends State<ErgebnisErfassenScreen> {
  Json? _f;
  String? _ladefehler;
  bool _speichert = false;

  // Zustand
  final Map<String, Map<int, int?>> _auf = {'H': {}, 'G': {}};
  final Map<int, Map<String, int?>> _p = {};
  final Map<String, TextEditingController> _st = {};
  final _bemerkung = TextEditingController();
  final Set<int> _manuell = {}; // Einzel mit Einwechslung

  // Live-Erfassung
  Timer? _liveTimer;
  String? _liveGesendet; // zuletzt gesendeter Stand (JSON)
  bool _liveSpeichert = false;
  String _liveInfo = '';

  static const _statFelder = [('s180', '180'), ('s171', '171'), ('s140', '140+'), ('hf', 'High Finishes'), ('sl', 'Short')];

  @override
  void initState() {
    super.initState();
    _laden();
    // Während eines Live-Spiels jede Änderung nach wenigen Sekunden automatisch senden
    _liveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _f == null || !_istLive || !_darf || _liveSpeichert || _speichert) return;
      if (jsonEncode(_livePayload()) != _liveGesendet) _liveSenden(still: true);
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    for (final c in _st.values) {
      c.dispose();
    }
    _bemerkung.dispose();
    super.dispose();
  }

  Future<void> _laden() async {
    setState(() {
      _f = null;
      _ladefehler = null;
    });
    try {
      final f = obj(await Api.i.get('ergebnis/${widget.id}'));
      _auf['H'] = {};
      _auf['G'] = {};
      for (final side in ['H', 'G']) {
        obj(obj(f['aufstellung'])[side]).forEach((k, v) => _auf[side]![int.parse(k)] = intOrNull(v));
      }
      _p.clear();
      _manuell.clear();
      for (final m in objs(f['modus'])) {
        _p[toInt(m['nr'])] = {'h1': null, 'h2': null, 'g1': null, 'g2': null, 'lh': null, 'lg': null};
      }
      obj(f['partien']).forEach((k, v) {
        final p = obj(v);
        final nr = int.parse(k);
        _p[nr] = {'h1': intOrNull(p['h1']), 'h2': intOrNull(p['h2']), 'g1': intOrNull(p['g1']), 'g2': intOrNull(p['g2']), 'lh': intOrNull(p['lh']), 'lg': intOrNull(p['lg'])};
      });
      // Einzel, deren Spieler von der Aufstellungsposition abweichen, gelten als Einwechslung
      for (final m in objs(f['modus'])) {
        if (m['typ'] != 'einzel') continue;
        final nr = toInt(m['nr']);
        final p = _p[nr]!;
        if ((p['h1'] != null && p['h1'] != _auf['H']![toInt(m['h'])]) || (p['g1'] != null && p['g1'] != _auf['G']![toInt(m['g'])])) _manuell.add(nr);
      }
      for (final c in _st.values) {
        c.dispose();
      }
      _st.clear();
      obj(f['statistik']).forEach((pid, v) {
        final s = obj(v);
        for (final feld in _statFelder) {
          final wert = s[feld.$1];
          var text = wert == null || wert == 0 || wert == '' ? '' : wert.toString();
          _ctl(int.parse(pid), feld.$1).text = text;
        }
      });
      _bemerkung.text = str(obj(f['begegnung'])['bemerkung']);
      setState(() => _f = f);
      _liveGesendet = jsonEncode(_livePayload());
    } catch (e) {
      setState(() => _ladefehler = e.toString());
    }
  }

  TextEditingController _ctl(int pid, String feld) => _st.putIfAbsent('$pid|$feld', () => TextEditingController());

  int get _need => toInt(_f?['need'], 2);
  bool get _darf => _f?['darf_bearbeiten'] == true;
  bool get _istLive => str(_f?['ergebnis_status']) == 'live';
  bool get _liveMoeglich => _f?['live_moeglich'] == true;
  List<Json> _kader(String side) => objs(obj(_f?['kader'])[side]);
  String _name(String side, int? id) {
    if (id == null) return '';
    for (final k in _kader(side)) {
      if (toInt(k['id']) == id) return str(k['name']);
    }
    return '?';
  }

  /// Aufgestellte Spieler einer Seite (Position → Spieler).
  List<MapEntry<int, int>> _aufgestellt(String side) {
    final e = _auf[side]!.entries.where((x) => x.value != null).map((x) => MapEntry(x.key, x.value!)).toList()..sort((a, b) => a.key.compareTo(b.key));
    return e;
  }

  String _posLabel(String side, int pos) => pos <= 4 ? '$side$pos' : 'E${pos - 4}';

  /// Doppel mit dem Standardvorschlag vorbelegen, solange sie leer sind.
  void _doppelVorschlag() {
    for (final m in objs(_f?['modus'])) {
      if (m['typ'] != 'doppel') continue;
      final p = _p[toInt(m['nr'])]!;
      final v = m['vorschlag'] as List?;
      if (v == null || v.length < 2) continue;
      final vh = (v[0] as List).map((e) => toInt(e)).toList();
      final vg = (v[1] as List).map((e) => toInt(e)).toList();
      p['h1'] ??= _auf['H']![vh[0]];
      p['h2'] ??= _auf['H']![vh[1]];
      p['g1'] ??= _auf['G']![vg[0]];
      p['g2'] ??= _auf['G']![vg[1]];
    }
  }

  (int, int, int, int, int) _stand() {
    var sh = 0, sg = 0, lh = 0, lg = 0, fertig = 0;
    for (final p in _p.values) {
      final a = p['lh'], b = p['lg'];
      if (a == null || b == null) continue;
      lh += a;
      lg += b;
      if (a >= _need && a > b) {
        sh++;
        fertig++;
      } else if (b >= _need && b > a) {
        sg++;
        fertig++;
      }
    }
    return (sh, sg, lh, lg, fertig);
  }

  /// Prüfungen vor dem Absenden (die endgültige Prüfung macht der Server).
  List<String> _pruefen() {
    final fehler = <String>[];
    for (final side in ['H', 'G']) {
      for (var pos = 1; pos <= 4; pos++) {
        if (_auf[side]![pos] == null) {
          fehler.add('${side == 'H' ? 'Heim' : 'Gast'}: Stammspieler ${_posLabel(side, pos)} fehlt.');
          break;
        }
      }
      final ids = _aufgestellt(side).map((e) => e.value).toList();
      if (ids.toSet().length != ids.length) fehler.add('${side == 'H' ? 'Heim' : 'Gast'}: Ein Spieler steht mehrfach in der Aufstellung.');
    }
    final runden = <String, Set<int>>{};
    for (final m in objs(_f?['modus'])) {
      final nr = toInt(m['nr']);
      final p = _p[nr]!;
      if (p['lh'] == null || p['lg'] == null) {
        fehler.add('Spiel $nr: Ergebnis fehlt.');
        continue;
      }
      if (m['typ'] == 'doppel') {
        for (final side in ['h', 'g']) {
          final a = p['${side}1'], b = p['${side}2'];
          if (a == null || b == null) {
            fehler.add('Spiel $nr (Doppel ${m['doppel']}): Bitte beide Spieler wählen.');
          } else if (a == b) {
            fehler.add('Spiel $nr (Doppel ${m['doppel']}): zwei verschiedene Spieler wählen.');
          } else {
            final key = '${m['block']}$side';
            final set = runden.putIfAbsent(key, () => <int>{});
            if (set.contains(a) || set.contains(b)) fehler.add('Doppel nach Block ${m['block']}: Ein Spieler steht in beiden Doppeln.');
            set..add(a)..add(b);
          }
        }
      }
    }
    return fehler.toSet().toList();
  }

  Map<String, Map<String, int?>> _partienPayload() {
    final p = <String, Map<String, int?>>{};
    for (final m in objs(_f?['modus'])) {
      final nr = toInt(m['nr']);
      final x = Map<String, int?>.from(_p[nr]!);
      if (m['typ'] == 'einzel' && !_manuell.contains(nr)) {
        x['h1'] = null; // Server nimmt den Spieler laut Aufstellungsposition
        x['g1'] = null;
      }
      p['$nr'] = x;
    }
    return p;
  }

  Map<String, dynamic> _livePayload() => {
        'aufst': {
          for (final side in ['H', 'G']) side: {for (final e in _aufgestellt(side)) '${e.key}': e.value}
        },
        'p': _partienPayload(),
      };

  /// Zwischenstand live senden (Website und App zeigen ihn sofort).
  Future<void> _liveSenden({bool still = false}) async {
    final payload = _livePayload();
    final json = jsonEncode(payload);
    setState(() {
      _liveSpeichert = true;
      if (still) _liveInfo = 'speichert …';
    });
    try {
      final r = obj(await Api.i.post('ergebnis/${widget.id}/live', payload));
      if (!mounted) return;
      _liveGesendet = json;
      setState(() {
        _f!['ergebnis_status'] = 'live';
        _f!['freigabe_noetig'] = _f!['freigabe_noetig'] == true || !session.can('ergebnisse.freigeben');
        _liveInfo = 'gespeichert ${str(r['zeit']).length >= 5 ? str(r['zeit']).substring(0, 5) : str(r['zeit'])} Uhr';
      });
      if (!still) meldung(context, '${str(r['message'], 'Live-Stand gespeichert.')} Website und App zeigen ihn jetzt.');
    } on ApiException catch (e) {
      if (!mounted) return;
      _liveGesendet = json; // nicht endlos wiederholen – erst bei der nächsten Änderung erneut
      setState(() => _liveInfo = 'nicht gespeichert');
      _fehlerDialog(e.errors.isNotEmpty ? e.errors : [e.message]);
    } catch (e) {
      if (mounted) setState(() => _liveInfo = 'keine Verbindung – wird erneut versucht');
    } finally {
      if (mounted) setState(() => _liveSpeichert = false);
    }
  }

  Future<void> _beenden() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: const Text('Spiel beenden?'),
        content: const Text('Das Endergebnis wird geprüft und an die Ligaleitung zur Bestätigung gemeldet. Danach ist keine Live-Erfassung mehr möglich.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Beenden & melden')),
        ],
      ),
    );
    if (ok == true) await _speichern();
  }

  Future<void> _speichern() async {
    final fehler = _pruefen();
    if (fehler.isNotEmpty) {
      _fehlerDialog(fehler);
      return;
    }
    setState(() => _speichert = true);
    final st = <String, Map<String, String>>{};
    final aufIds = {..._aufgestellt('H').map((e) => e.value), ..._aufgestellt('G').map((e) => e.value)};
    for (final pid in aufIds) {
      final m = <String, String>{};
      for (final f in _statFelder) {
        final t = _st['$pid|${f.$1}']?.text.trim() ?? '';
        if (t.isNotEmpty) m[f.$1] = t;
      }
      if (m.isNotEmpty) st['$pid'] = m;
    }
    final p = _partienPayload();
    try {
      final r = obj(await Api.i.post('ergebnis/${widget.id}', {
        'aufst': {
          for (final side in ['H', 'G']) side: {for (final e in _aufgestellt(side)) '${e.key}': e.value}
        },
        'p': p,
        'st': st,
        'bemerkung': _bemerkung.text,
      }));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Gespeichert.'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      _fehlerDialog(e.errors.isNotEmpty ? e.errors : [e.message]);
    } finally {
      if (mounted) setState(() => _speichert = false);
    }
  }

  Future<void> _freigeben() async {
    try {
      final r = obj(await Api.i.post('ergebnis/${widget.id}/freigeben'));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Freigegeben.'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      meldung(context, e.message, fehler: true);
    }
  }

  void _fehlerDialog(List<String> fehler) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: const Text('Bitte prüfen'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              for (final f in fehler.take(14))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 6, right: 8), child: Icon(Icons.circle, size: 6, color: Pdl.redHi)),
                    Expanded(child: Text(f)),
                  ]),
                ),
              if (fehler.length > 14) Text('… und ${fehler.length - 14} weitere'),
            ]),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_ladefehler != null) {
      return Scaffold(appBar: AppBar(title: const Text('ERGEBNIS')), body: ErrorView(message: _ladefehler!, onRetry: _laden));
    }
    final f = _f;
    if (f == null) {
      return Scaffold(appBar: AppBar(title: const Text('ERGEBNIS')), body: const Center(child: CircularProgressIndicator(color: Pdl.gold)));
    }
    final b = obj(f['begegnung']);
    final heim = obj(b['heim']);
    final gast = obj(b['gast']);
    final (sh, sg, lh, lg, fertig) = _stand();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${str(heim['kurz'], str(heim['name']))} – ${str(gast['kurz'], str(gast['name']))}'.toUpperCase(), overflow: TextOverflow.ellipsis),
          bottom: const TabBar(
            indicatorColor: Pdl.gold,
            labelColor: Pdl.goldHi,
            unselectedLabelColor: Pdl.muted,
            tabs: [Tab(text: 'Aufstellung'), Tab(text: 'Spiele'), Tab(text: 'Statistik')],
          ),
        ),
        body: Column(children: [
          if (!_darf)
            Container(
              width: double.infinity,
              color: Pdl.goldTint,
              padding: const EdgeInsets.all(12),
              child: Text(
                f['kann_freigeben'] == true ? 'Dieses Ergebnis wurde gemeldet und wartet auf Freigabe.' : 'Das Ergebnis ist freigegeben. Korrekturen nimmt die Ligaleitung vor.',
                style: const TextStyle(color: Color(0xFFF3E2B4)),
              ),
            ),
          if (_darf && _liveMoeglich)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: BoxDecoration(
                color: _istLive ? const Color(0x33C8152F) : Pdl.panel,
                border: Border(bottom: BorderSide(color: _istLive ? const Color(0x99E8304A) : Pdl.line)),
              ),
              child: Row(children: [
                if (_istLive) const LiveBadge() else const Icon(Icons.sensors, color: Pdl.redHi, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _istLive
                        ? 'Änderungen werden automatisch gesendet${_liveInfo.isEmpty ? '' : ' · $_liveInfo'}'
                        : 'Live-Erfassung: Stand während des Spiels eintragen – Website und App zeigen ihn sofort.',
                    style: const TextStyle(fontSize: 12.5, color: Pdl.text2),
                  ),
                ),
                const SizedBox(width: 6),
                TextButton.icon(
                  onPressed: _liveSpeichert ? null : () => _liveSenden(),
                  icon: _liveSpeichert
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Pdl.redHi))
                      : Icon(_istLive ? Icons.cloud_upload_outlined : Icons.play_arrow, color: Pdl.redHi, size: 18),
                  label: Text(_istLive ? 'Senden' : 'Live starten', style: const TextStyle(color: Pdl.redHi, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          Expanded(
            child: TabBarView(children: [
              _aufstellungTab(heim, gast),
              _spieleTab(),
              _statistikTab(),
            ]),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: const BoxDecoration(color: Color(0xF50C0C0E), border: Border(top: BorderSide(color: Pdl.lineGold))),
              child: Row(children: [
                ScoreChip(heim: sh, gast: sg),
                const SizedBox(width: 10),
                Expanded(child: Text('Legs $lh:$lg\n$fertig/20 Spiele', style: const TextStyle(color: Pdl.muted, fontSize: 12.5))),
                if (f['kann_freigeben'] == true) ...[
                  GoldButton(label: 'Freigeben', ghost: true, onPressed: _freigeben),
                  const SizedBox(width: 8),
                ],
                if (_darf)
                  GoldButton(
                    label: _istLive && f['freigabe_noetig'] == true ? 'Beenden' : (f['freigabe_noetig'] == true ? 'Melden' : 'Speichern'),
                    icon: _istLive ? Icons.flag : Icons.check,
                    busy: _speichert,
                    onPressed: _istLive && f['freigabe_noetig'] == true ? _beenden : _speichern,
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _aufstellungTab(Json heim, Json gast) {
    Widget seite(String side, Json team) {
      final kader = _kader(side);
      return PdlCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            TeamBadge(name: str(team['name']), kurz: team['kurz']?.toString(), size: 34),
            const SizedBox(width: 10),
            Expanded(child: Text(str(team['name']).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: .8))),
            StatusBadge(side == 'H' ? 'Heim' : 'Gast', color: Pdl.muted),
          ]),
          if (kader.isEmpty) const Padding(padding: EdgeInsets.only(top: 10), child: Text('Für diese Mannschaft sind keine Spieler angelegt.', style: TextStyle(color: Pdl.redHi))),
          const SizedBox(height: 10),
          for (var pos = 1; pos <= 8; pos++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Container(
                  width: 46,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xFF0C0C0E), borderRadius: BorderRadius.circular(8), border: Border.all(color: pos <= 4 ? Pdl.lineGold : Pdl.line2)),
                  child: Text(_posLabel(side, pos), textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Anton', fontSize: 16, color: pos <= 4 ? Pdl.goldHi : Pdl.text2)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    value: kader.any((k) => toInt(k['id']) == _auf[side]![pos]) ? _auf[side]![pos] : null,
                    isExpanded: true,
                    dropdownColor: Pdl.panel2,
                    decoration: deko(pos <= 4 ? 'Stammspieler' : 'Ersatz (optional)'),
                    items: [
                      DropdownMenuItem<int?>(value: null, child: Text(pos <= 4 ? '– wählen –' : '– kein Ersatz –', style: const TextStyle(color: Pdl.muted))),
                      for (final k in kader)
                        DropdownMenuItem<int?>(
                          value: toInt(k['id']),
                          child: Text('${k['name']}${str(k['funktion']) == 'Kapitän' ? ' (C)' : (str(k['funktion']) == 'Co-Kapitän' ? ' (Co)' : '')}', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: _darf
                        ? (v) => setState(() {
                              _auf[side]![pos] = v;
                              _doppelVorschlag();
                            })
                        : null,
                  ),
                ),
              ]),
            ),
        ]),
      );
    }

    return ListView(padding: const EdgeInsets.all(16), children: [
      ContentWidth(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Je 4 Stammspieler und bis zu 4 Ersatzspieler. Die Einzel werden automatisch nach Spielplan belegt; Einwechslungen stellst du im Reiter „Spiele“ ein.',
              style: TextStyle(color: Pdl.muted)),
          const SizedBox(height: 12),
          ResponsiveGrid(minBreite: 360, children: [seite('H', heim), seite('G', gast)]),
          const SizedBox(height: 8),
          TextField(controller: _bemerkung, enabled: _darf, maxLines: 2, maxLength: 500, decoration: deko('Bemerkung zur Begegnung (öffentlich, optional)')),
        ]),
      ),
    ]);
  }

  Widget _spielerDropdown(String side, int? wert, ValueChanged<int?> onChanged, {String leer = '–'}) {
    final opts = _aufgestellt(side);
    return DropdownButtonFormField<int?>(
      value: opts.any((e) => e.value == wert) ? wert : null,
      isExpanded: true,
      dropdownColor: Pdl.panel2,
      decoration: deko(side == 'H' ? 'Heim' : 'Gast').copyWith(contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
      items: [
        DropdownMenuItem<int?>(value: null, child: Text(leer, style: const TextStyle(color: Pdl.muted))),
        for (final e in opts) DropdownMenuItem<int?>(value: e.value, child: Text('${_posLabel(side, e.key)} · ${_name(side, e.value)}', overflow: TextOverflow.ellipsis)),
      ],
      onChanged: _darf ? onChanged : null,
    );
  }

  Widget _legsAuswahl(int nr) {
    final p = _p[nr]!;
    final n = _need;
    final optionen = <(int, int)>[for (var i = 0; i < n; i++) (n, i), for (var i = n - 1; i >= 0; i--) (i, n)];
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final o in optionen)
        ChoiceChip(
          label: Text('${o.$1}:${o.$2}'),
          selected: p['lh'] == o.$1 && p['lg'] == o.$2,
          showCheckmark: false,
          selectedColor: o.$1 > o.$2 ? Pdl.gold : Pdl.red,
          backgroundColor: Pdl.panel3,
          side: const BorderSide(color: Pdl.line2),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w800,
            color: p['lh'] == o.$1 && p['lg'] == o.$2 ? (o.$1 > o.$2 ? const Color(0xFF1A1205) : Colors.white) : Pdl.text2,
          ),
          onSelected: _darf
              ? (_) => setState(() {
                    p['lh'] = o.$1;
                    p['lg'] = o.$2;
                  })
              : null,
        ),
    ]);
  }

  Widget _spieleTab() {
    final modus = objs(_f?['modus']);
    final widgets = <Widget>[];
    String? letzter;
    for (final m in modus) {
      final nr = toInt(m['nr']);
      final p = _p[nr]!;
      final doppel = m['typ'] == 'doppel';
      final kopf = doppel ? 'Doppel nach Block ${m['block']}' : 'Block ${m['block']}';
      if (kopf != letzter) {
        widgets.add(BlockTitle(kopf));
        if (doppel) {
          widgets.add(const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Spieler frei wählbar – aber kein Spieler darf in beiden Doppeln dieses Blocks stehen.', style: TextStyle(color: Pdl.muted, fontSize: 12.5)),
          ));
        }
        letzter = kopf;
      }
      Widget inhalt;
      if (doppel) {
        inhalt = Column(children: [
          Row(children: [
            Expanded(child: _spielerDropdown('H', p['h1'], (v) => setState(() => p['h1'] = v))),
            const SizedBox(width: 6),
            Expanded(child: _spielerDropdown('H', p['h2'], (v) => setState(() => p['h2'] = v))),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: _spielerDropdown('G', p['g1'], (v) => setState(() => p['g1'] = v))),
            const SizedBox(width: 6),
            Expanded(child: _spielerDropdown('G', p['g2'], (v) => setState(() => p['g2'] = v))),
          ]),
        ]);
      } else {
        final hPos = toInt(m['h']), gPos = toInt(m['g']);
        final manuell = _manuell.contains(nr);
        if (manuell) {
          inhalt = Column(children: [
            _spielerDropdown('H', p['h1'] ?? _auf['H']![hPos], (v) => setState(() => p['h1'] = v), leer: 'laut Aufstellung'),
            const SizedBox(height: 6),
            _spielerDropdown('G', p['g1'] ?? _auf['G']![gPos], (v) => setState(() => p['g1'] = v), leer: 'laut Aufstellung'),
          ]);
        } else {
          final hn = _name('H', _auf['H']![hPos]);
          final gn = _name('G', _auf['G']![gPos]);
          inhalt = Row(children: [
            Expanded(child: Text(hn.isEmpty ? 'H$hPos (Aufstellung fehlt)' : hn, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('vs', style: TextStyle(color: Pdl.muted))),
            Expanded(child: Text(gn.isEmpty ? 'G$gPos (Aufstellung fehlt)' : gn, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]);
        }
      }
      final gewonnen = p['lh'] != null && p['lg'] != null;
      widgets.add(PdlCard(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        color: doppel ? const Color(0xFF1E1115) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text('$nr', style: const TextStyle(color: Pdl.muted, fontWeight: FontWeight.w700)),
            const SizedBox(width: 10),
            Text(doppel ? 'DOPPEL ${m['doppel']}' : 'H${m['h']} : G${m['g']}', style: const TextStyle(fontFamily: 'Anton', fontSize: 15, color: Pdl.goldHi)),
            const Spacer(),
            if (gewonnen) Icon(Icons.check_circle, size: 18, color: (p['lh'] ?? 0) > (p['lg'] ?? 0) ? Pdl.gold : Pdl.redHi),
            if (!doppel && _darf)
              TextButton(
                onPressed: () => setState(() {
                  if (_manuell.contains(nr)) {
                    _manuell.remove(nr);
                    p['h1'] = null;
                    p['g1'] = null;
                  } else {
                    _manuell.add(nr);
                    p['h1'] = _auf['H']![toInt(m['h'])];
                    p['g1'] = _auf['G']![toInt(m['g'])];
                  }
                }),
                child: Text(_manuell.contains(nr) ? 'Standard' : 'Einwechslung', style: const TextStyle(fontSize: 12.5)),
              ),
          ]),
          const SizedBox(height: 6),
          inhalt,
          const SizedBox(height: 10),
          _legsAuswahl(nr),
        ]),
      ));
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      ContentWidth(max: 760, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widgets)),
    ]);
  }

  Widget _statistikTab() {
    final spieler = [..._aufgestellt('H').map((e) => ('H', e.key, e.value)), ..._aufgestellt('G').map((e) => ('G', e.key, e.value))];
    return ListView(padding: const EdgeInsets.all(16), children: [
      ContentWidth(
        max: 860,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Anzahl 180er/171er/140+, High Finishes (101–170, mehrere mit Komma) und kürzestes Leg in Darts. Leere Felder werden ignoriert.',
              style: TextStyle(color: Pdl.muted)),
          const SizedBox(height: 12),
          if (spieler.isEmpty) const EmptyView('Bitte zuerst die Aufstellung erfassen.'),
          for (final s in spieler)
            PdlCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_posLabel(s.$1, s.$2)} · ${_name(s.$1, s.$3)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final feld in _statFelder)
                    SizedBox(
                      width: feld.$1 == 'hf' ? 150 : 78,
                      child: TextField(
                        controller: _ctl(s.$3, feld.$1),
                        enabled: _darf,
                        keyboardType: feld.$1 == 'hf' ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(feld.$1 == 'hf' ? r'[0-9, ]' : r'[0-9]'))],
                        decoration: deko(feld.$2).copyWith(contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                      ),
                    ),
                ]),
              ]),
            ),
        ]),
      ),
    ]);
  }
}
