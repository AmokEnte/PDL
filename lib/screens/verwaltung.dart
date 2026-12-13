import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Verwaltung: alle Backend-Bereiche, für die der Benutzer Rechte hat.
/// Listen und Formulare werden anhand der Feldbeschreibungen vom Server aufgebaut –
/// so bleiben App und Webseiten-Backend automatisch auf demselben Stand.
class VerwaltungScreen extends StatelessWidget {
  const VerwaltungScreen({super.key});

  static IconData icon(String n) {
    switch (n) {
      case 'calendar':
        return Icons.date_range_outlined;
      case 'trophy':
        return Icons.emoji_events_outlined;
      case 'event':
        return Icons.event_available_outlined;
      case 'grid':
        return Icons.grid_view_outlined;
      case 'cup':
        return Icons.military_tech_outlined;
      case 'flag':
        return Icons.flag_outlined;
      case 'person':
        return Icons.person_outline;
      case 'place':
        return Icons.place_outlined;
      case 'download':
        return Icons.download_outlined;
      case 'star':
        return Icons.star_outline;
      case 'group':
        return Icons.groups_outlined;
      case 'text':
        return Icons.article_outlined;
      case 'account':
        return Icons.manage_accounts_outlined;
      case 'key':
        return Icons.key_outlined;
      case 'settings':
        return Icons.settings_outlined;
      case 'list':
        return Icons.receipt_long_outlined;
    }
    return Icons.folder_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('VERWALTUNG')),
      body: DataView<List<Json>>(
        load: () async => objs(await Api.i.get('verwaltung')),
        builder: (context, liste, reload) {
          if (liste.isEmpty) return const EmptyView('Dein Konto hat keine Verwaltungsrechte.', icon: Icons.lock_outline);
          final gruppen = <String, List<Json>>{};
          for (final r in liste) {
            gruppen.putIfAbsent(str(r['gruppe']), () => []).add(r);
          }
          return PageList(children: [
            for (final g in gruppen.entries) ...[
              SectionHeader(title: g.key),
              ResponsiveGrid(
                minBreite: 260,
                abstand: 8,
                children: [
                  for (final r in g.value)
                    PdlCard(
                      margin: EdgeInsets.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => r['einzeln'] == true
                              ? ResourceFormScreen(res: str(r['key']), id: '0', titel: str(r['titel']))
                              : ResourceListScreen(res: str(r['key']), titel: str(r['titel'])),
                        ),
                      ),
                      child: Row(children: [
                        Icon(icon(str(r['icon'])), color: Pdl.gold),
                        const SizedBox(width: 12),
                        Expanded(child: Text(str(r['titel']), style: const TextStyle(fontWeight: FontWeight.w700))),
                        const Icon(Icons.chevron_right, color: Pdl.muted),
                      ]),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
          ]);
        },
      ),
    );
  }
}

/* ======================================================================= Liste */

class ResourceListScreen extends StatefulWidget {
  const ResourceListScreen({super.key, required this.res, required this.titel});
  final String res;
  final String titel;
  @override
  State<ResourceListScreen> createState() => _ResourceListScreenState();
}

class _ResourceListScreenState extends State<ResourceListScreen> {
  Json? _d;
  String? _fehler;
  String _filter = '';
  String _q = '';
  Timer? _debounce;
  final Set<int> _auswahl = {};

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _laden() async {
    try {
      final d = obj(await Api.i.get('verwaltung/${widget.res}', {if (_filter.isNotEmpty) 'filter': _filter, if (_q.isNotEmpty) 'q': _q}));
      if (!mounted) return;
      setState(() {
        _d = d;
        _fehler = null;
        final f = d['filter'] == null ? null : obj(d['filter']);
        if (f != null && _filter.isEmpty) _filter = str(f['wert']);
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = e.toString());
    }
  }

  Map<String, String> get _filterQuery {
    final f = _d?['filter'] == null ? null : obj(_d!['filter']);
    return f == null || _filter.isEmpty ? {} : {str(f['name']): _filter};
  }

  Future<void> _oeffne(String id) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ResourceFormScreen(res: widget.res, id: id, titel: str(_d?['singular'], widget.titel), query: _filterQuery)),
    );
    _laden();
  }

  Future<void> _bulk() async {
    final b = obj(_d?['bulk']);
    final feld = obj(b['feld']);
    String? wert;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: Pdl.panel2,
          title: Text('${b['label']} (${_auswahl.length})'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              AuswahlFeld(feld: feld, wert: wert, onChanged: (v) => set(() => wert = v)),
              if (str(feld['hinweis']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(str(feld['hinweis']), style: const TextStyle(color: Pdl.muted, fontSize: 12.5))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
            TextButton(onPressed: wert == null ? null : () => Navigator.pop(c, true), child: const Text('Zuweisen')),
          ],
        ),
      ),
    );
    if (ok != true || wert == null) return;
    try {
      final r = obj(await Api.i.postFormular('verwaltung/${widget.res}/bulk', {'ids': jsonEncode(_auswahl.toList()), 'wert': wert!}, {}));
      if (!mounted) return;
      await zeigeErgebnis(context, r);
      setState(_auswahl.clear);
      _laden();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
  }

  Color _farbe(String f) {
    switch (f) {
      case 'ok':
        return Pdl.ok;
      case 'red':
        return Pdl.red;
      case 'gold':
        return Pdl.gold;
    }
    return Pdl.muted;
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final auswahlModus = _auswahl.isNotEmpty;
    final darfBulk = d?['bulk'] != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(auswahlModus ? '${_auswahl.length} AUSGEWÄHLT' : widget.titel.toUpperCase()),
        leading: auswahlModus ? IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_auswahl.clear)) : null,
        actions: [
          if (auswahlModus) ...[
            IconButton(
              tooltip: 'Alle auswählen',
              icon: const Icon(Icons.select_all),
              onPressed: () => setState(() => _auswahl.addAll(objs(d?['eintraege']).map((e) => toInt(e['id'])))),
            ),
            TextButton(onPressed: _bulk, child: Text(str(obj(d?['bulk'])['label'], 'Zuweisen'), style: const TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w700))),
          ] else
            IconButton(tooltip: 'Aktualisieren', icon: const Icon(Icons.refresh), onPressed: _laden),
        ],
      ),
      floatingActionButton: d != null && d['neu'] == true && !auswahlModus
          ? FloatingActionButton.extended(
              backgroundColor: Pdl.gold,
              foregroundColor: const Color(0xFF1A1205),
              icon: const Icon(Icons.add),
              label: Text('${str(d['singular'])} anlegen', style: const TextStyle(fontWeight: FontWeight.w800)),
              onPressed: () => _oeffne('neu'),
            )
          : null,
      body: d == null
          ? (_fehler != null ? ErrorView(message: _fehler!, onRetry: _laden) : const Center(child: CircularProgressIndicator(color: Pdl.gold)))
          : RefreshIndicator(
              color: Pdl.gold,
              onRefresh: _laden,
              child: PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
                if (d['filter'] != null) ...[
                  AuswahlFeld(
                    feld: obj(d['filter']),
                    wert: _filter,
                    onChanged: (v) {
                      setState(() {
                        _filter = v ?? '';
                        _auswahl.clear();
                      });
                      _laden();
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  decoration: deko('Suchen', suffix: const Icon(Icons.search, color: Pdl.muted)),
                  onChanged: (v) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 400), () {
                      _q = v.trim();
                      _laden();
                    });
                  },
                ),
                if (darfBulk && !auswahlModus)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Tipp: Lange drücken für Mehrfachauswahl.', style: TextStyle(color: Pdl.muted, fontSize: 12.5)),
                  ),
                const SizedBox(height: 12),
                if (objs(d['eintraege']).isEmpty) const EmptyView('Keine Einträge.'),
                for (final e in objs(d['eintraege'])) _zeile(e, d, darfBulk),
              ]),
            ),
    );
  }

  Widget _zeile(Json e, Json d, bool darfBulk) {
    final id = toInt(e['id']);
    final gewaehlt = _auswahl.contains(id);
    final nurLesen = d['nur_lesen'] == true;
    final bild = str(e['bild']);
    return PdlCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      color: gewaehlt ? const Color(0xFF2E2614) : null,
      onTap: () {
        if (_auswahl.isNotEmpty) {
          setState(() => gewaehlt ? _auswahl.remove(id) : _auswahl.add(id));
        } else if (!nurLesen) {
          _oeffne('$id');
        }
      },
      child: GestureDetector(
        onLongPress: darfBulk ? () => setState(() => _auswahl.add(id)) : null,
        child: Row(children: [
          if (_auswahl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Icon(gewaehlt ? Icons.check_box : Icons.check_box_outline_blank, color: gewaehlt ? Pdl.gold : Pdl.muted),
            ),
          if (bild.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  color: Colors.white,
                  width: 54,
                  height: 40,
                  padding: const EdgeInsets.all(3),
                  child: Image.network(bild, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported, color: Pdl.muted)),
                ),
              ),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(str(e['titel']), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (str(e['untertitel']).isNotEmpty) Text(str(e['untertitel']), style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
            ]),
          ),
          if (str(e['badge']).isNotEmpty) ...[const SizedBox(width: 8), StatusBadge(str(e['badge']), color: _farbe(str(e['farbe'])))],
          if (!nurLesen && _auswahl.isEmpty) const Icon(Icons.chevron_right, color: Pdl.muted),
        ]),
      ),
    );
  }
}

/* ======================================================================= Formular */

class ResourceFormScreen extends StatefulWidget {
  const ResourceFormScreen({super.key, required this.res, required this.id, required this.titel, this.query = const {}});
  final String res;
  final String id; // Zahl, 'neu' oder '0' (Einzelformular)
  final String titel;
  final Map<String, String> query;
  @override
  State<ResourceFormScreen> createState() => _ResourceFormScreenState();
}

class _ResourceFormScreenState extends State<ResourceFormScreen> {
  Json? _form;
  String? _fehler;
  bool _busy = false;
  final Map<String, dynamic> _werte = {};
  final Map<String, String> _dateien = {};
  final Map<String, TextEditingController> _ctrl = {};
  List<String> _fehlerListe = [];

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _laden() async {
    try {
      final f = obj(await Api.i.get('verwaltung/${widget.res}/${widget.id}', widget.query));
      if (!mounted) return;
      _werte.clear();
      _dateien.clear();
      final alt = _ctrl.values.toList();
      _ctrl.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final c in alt) {
          c.dispose();
        }
      });
      for (final feld in objs(f['felder'])) {
        final n = str(feld['name']);
        final t = str(feld['typ']);
        final w = feld['wert'];
        if (t == 'multiselect') {
          _werte[n] = (w is List ? w.map((e) => e.toString()).toList() : <String>[]);
        } else if (t == 'zeilen') {
          _werte[n] = objs(w).map((z) => z.map((k, v) => MapEntry(k, str(v)))).toList();
        } else if (t == 'bool') {
          _werte[n] = w == true || w == 1 || w == '1';
        } else {
          _werte[n] = w == null ? '' : w.toString();
        }
      }
      setState(() {
        _form = f;
        _fehler = null;
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = e.toString());
    }
  }

  TextEditingController _c(String name) => _ctrl.putIfAbsent(name, () => TextEditingController(text: str(_werte[name])));

  bool _sichtbar(Json feld) {
    final w = feld['wenn'];
    if (w is! Map) return true;
    return str(_werte[str(w['feld'])]) == str(w['wert']);
  }

  Map<String, String> _felderFuerVersand() {
    final out = <String, String>{};
    for (final feld in objs(_form?['felder'])) {
      final n = str(feld['name']);
      final t = str(feld['typ']);
      if (['info', 'ueberschrift', 'bild', 'datei'].contains(t)) {
        if ((t == 'bild') && _werte['${n}_entfernen'] == true) out['${n}_entfernen'] = '1';
        continue;
      }
      if (!_sichtbar(feld)) continue;
      final v = _werte[n];
      if (t == 'bool') {
        out[n] = v == true ? '1' : '0';
      } else if (t == 'multiselect' || t == 'zeilen') {
        out[n] = jsonEncode(v ?? []);
      } else {
        out[n] = _ctrl.containsKey(n) ? _ctrl[n]!.text : str(v);
      }
    }
    return out;
  }

  Future<void> _speichern() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _fehlerListe = [];
    });
    try {
      final r = obj(await Api.i.postFormular('verwaltung/${widget.res}/${widget.id}', _felderFuerVersand(), _dateien));
      if (!mounted) return;
      await zeigeErgebnis(context, r);
      if (!mounted) return;
      if (widget.id == 'neu' || widget.id == '0') {
        if (widget.id == 'neu') {
          final neuId = toInt(r['id']);
          final hatAktionen = widget.res == 'ligatermine';
          if (neuId > 0 && hatAktionen) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ResourceFormScreen(res: widget.res, id: '$neuId', titel: widget.titel)));
            return;
          }
          Navigator.pop(context, true);
        } else {
          _laden();
        }
      } else {
        _laden();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _fehlerListe = e.errors.isEmpty ? [e.message] : e.errors);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _bestaetigen(String titel, String text, String ok) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: Text(titel),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _loeschen() async {
    if (!await _bestaetigen('Wirklich löschen?', '„${widget.titel}“ wird endgültig gelöscht. Das kann nicht rückgängig gemacht werden.', 'Löschen')) return;
    try {
      final r = obj(await Api.i.post('verwaltung/${widget.res}/${widget.id}/loeschen'));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Gelöscht.'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
  }

  Future<void> _aktion(Json a) async {
    final frage = str(a['bestaetigen']);
    if (frage.isNotEmpty && !await _bestaetigen(str(a['label']), frage, 'Ausführen')) return;
    setState(() => _busy = true);
    try {
      final r = obj(await Api.i.post('verwaltung/${widget.res}/${widget.id}/aktion/${a['name']}'));
      if (!mounted) return;
      await zeigeErgebnis(context, r);
      _laden();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _form;
    return Scaffold(
        appBar: AppBar(
          title: Text(str(f?['titel'], widget.titel).toUpperCase(), overflow: TextOverflow.ellipsis),
          actions: [
            if (f != null && f['loeschbar'] == true)
              IconButton(tooltip: 'Löschen', icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : _loeschen),
          ],
        ),
        body: f == null
            ? (_fehler != null ? ErrorView(message: _fehler!, onRetry: _laden) : const Center(child: CircularProgressIndicator(color: Pdl.gold)))
            : PageList(children: [
                ContentWidth(
                  max: 760,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (str(f['hinweis']).isNotEmpty) _Hinweis(text: str(f['hinweis'])),
                    for (final feld in objs(f['felder']))
                      if (_sichtbar(feld)) Padding(padding: const EdgeInsets.only(bottom: 12), child: _feld(feld)),
                    if (_fehlerListe.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Pdl.redTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: Pdl.red)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          for (final e in _fehlerListe) Text('• $e', style: const TextStyle(color: Pdl.text)),
                        ]),
                      ),
                    GoldButton(label: 'Speichern', icon: Icons.save_outlined, expand: true, busy: _busy, onPressed: _speichern),
                    if (objs(f['aktionen']).isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text('AKTIONEN', style: TextStyle(color: Pdl.muted, fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      for (final a in objs(f['aktionen']))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: GoldButton(label: str(a['label']), ghost: true, expand: true, onPressed: _busy ? null : () => _aktion(a)),
                        ),
                    ],
                    const SizedBox(height: 24),
                  ]),
                ),
              ]),
    );
  }

  String? _hilfe(Json feld) => str(feld['hinweis']).isEmpty ? null : str(feld['hinweis']);
  String _label(Json feld) => '${str(feld['label'])}${feld['pflicht'] == true ? ' *' : ''}';

  Widget _feld(Json feld) {
    final n = str(feld['name']);
    final t = str(feld['typ']);
    switch (t) {
      case 'ueberschrift':
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(str(feld['label']).toUpperCase(), style: const TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            if (_hilfe(feld) != null) Text(_hilfe(feld)!, style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
            const Divider(color: Pdl.line2),
          ]),
        );
      case 'info':
        return PdlCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(str(feld['label']), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            SelectableText(str(feld['wert']), style: const TextStyle(color: Pdl.text2, height: 1.4)),
          ]),
        );
      case 'bool':
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _werte[n] == true,
          activeColor: Pdl.gold,
          title: Text(str(feld['label'])),
          subtitle: _hilfe(feld) == null ? null : Text(_hilfe(feld)!, style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
          onChanged: (v) => setState(() => _werte[n] = v),
        );
      case 'select':
        return AuswahlFeld(feld: feld, wert: str(_werte[n]), onChanged: (v) => setState(() => _werte[n] = v ?? ''));
      case 'multiselect':
        return MehrfachFeld(feld: feld, werte: List<String>.from(_werte[n] as List), onChanged: (v) => setState(() => _werte[n] = v));
      case 'date':
      case 'time':
      case 'datetime':
        return _DatumFeld(
          label: _label(feld),
          typ: t,
          wert: str(_werte[n]),
          hilfe: _hilfe(feld),
          onChanged: (v) => setState(() => _werte[n] = v),
        );
      case 'bild':
        return _bildFeld(feld);
      case 'datei':
        return _dateiFeld(feld);
      case 'zeilen':
        return _zeilenFeld(feld);
    }
    final vorschlaege = (feld['vorschlaege'] is List) ? (feld['vorschlaege'] as List).map((e) => e.toString()).toList() : <String>[];
    final textfeld = TextField(
      controller: _c(n),
      obscureText: t == 'passwort',
      enableSuggestions: t != 'passwort',
      autocorrect: t == 'textarea' || t == 'text',
      minLines: t == 'textarea' ? 3 : 1,
      maxLines: t == 'textarea' ? 10 : 1,
      maxLength: feld['max'] is int ? feld['max'] as int : null,
      keyboardType: switch (t) {
        'email' => TextInputType.emailAddress,
        'tel' => TextInputType.phone,
        'url' => TextInputType.url,
        'number' => const TextInputType.numberWithOptions(signed: true),
        'decimal' => const TextInputType.numberWithOptions(decimal: true),
        'textarea' => TextInputType.multiline,
        _ => TextInputType.text,
      },
      textCapitalization: t == 'textarea' || t == 'text' ? TextCapitalization.sentences : TextCapitalization.none,
      decoration: deko(_label(feld), hint: str(feld['platzhalter']).isEmpty ? null : str(feld['platzhalter']), helper: _hilfe(feld)).copyWith(counterText: '', helperMaxLines: 3),
    );
    if (vorschlaege.isEmpty) return textfeld;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      textfeld,
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final v in vorschlaege)
          ActionChip(
            label: Text(v, style: const TextStyle(fontSize: 12)),
            backgroundColor: Pdl.panel2,
            side: const BorderSide(color: Pdl.line2),
            onPressed: () => setState(() => _c(n).text = v),
          ),
      ]),
    ]);
  }

  Widget _bildFeld(Json feld) {
    final n = str(feld['name']);
    final url = str(feld['url']);
    final neu = _dateien[n];
    final entfernen = _werte['${n}_entfernen'] == true;
    return PdlCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_label(feld), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (neu != null)
          Text('Neues Bild ausgewählt: ${neu.split('/').last}', style: const TextStyle(color: Pdl.goldHi))
        else if (url.isNotEmpty && !entfernen)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(color: Colors.white, height: 90, padding: const EdgeInsets.all(6), child: Image.network(url, fit: BoxFit.contain)),
          )
        else
          const Text('Kein Bild', style: TextStyle(color: Pdl.muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GoldButton(
            label: 'Bild wählen',
            icon: Icons.image_outlined,
            ghost: true,
            onPressed: () async {
              final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000, imageQuality: 88);
              if (x != null) setState(() => _dateien[n] = x.path);
            },
          ),
          if (neu != null) GoldButton(label: 'Auswahl verwerfen', ghost: true, onPressed: () => setState(() => _dateien.remove(n))),
          if (neu == null && url.isNotEmpty)
            GoldButton(label: entfernen ? 'Bild behalten' : 'Bild entfernen', ghost: true, onPressed: () => setState(() => _werte['${n}_entfernen'] = !entfernen)),
        ]),
      ]),
    );
  }

  Widget _dateiFeld(Json feld) {
    final n = str(feld['name']);
    final neu = _dateien[n];
    return PdlCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_label(feld), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (_hilfe(feld) != null) Text(_hilfe(feld)!, style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
        const SizedBox(height: 8),
        if (neu != null) Text(neu.split('/').last, style: const TextStyle(color: Pdl.goldHi)),
        const SizedBox(height: 6),
        GoldButton(
          label: neu == null ? 'Datei wählen' : 'Andere Datei wählen',
          icon: Icons.attach_file,
          ghost: true,
          onPressed: () async {
            final r = await FilePicker.platform.pickFiles();
            final p = r == null || r.files.isEmpty ? null : r.files.first.path;
            if (p != null) setState(() => _dateien[n] = p);
          },
        ),
      ]),
    );
  }

  Widget _zeilenFeld(Json feld) {
    final n = str(feld['name']);
    final spalten = objs(feld['spalten']);
    final zeilen = (_werte[n] as List).cast<Map<String, String>>();
    return PdlCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(str(feld['label']), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (_hilfe(feld) != null) Text(_hilfe(feld)!, style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
        const SizedBox(height: 10),
        for (var i = 0; i < zeilen.length; i++)
          Padding(
            key: ObjectKey(zeilen[i]),
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final s in spalten)
                Expanded(
                  flex: str(s['typ']) == 'number' ? 2 : 5,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: TextFormField(
                      initialValue: zeilen[i][str(s['name'])] ?? '',
                      keyboardType: str(s['typ']) == 'number' ? TextInputType.number : TextInputType.text,
                      decoration: deko(str(s['label'])),
                      onChanged: (v) => zeilen[i][str(s['name'])] = v,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Zeile entfernen',
                icon: const Icon(Icons.remove_circle_outline, color: Pdl.muted),
                onPressed: () => setState(() => zeilen.removeAt(i)),
              ),
            ]),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              final z = <String, String>{for (final s in spalten) str(s['name']): ''};
              if (z.containsKey('platz')) z['platz'] = '${zeilen.length + 1}';
              zeilen.add(z);
            }),
            icon: const Icon(Icons.add, color: Pdl.gold),
            label: const Text('Zeile hinzufügen', style: TextStyle(color: Pdl.goldHi)),
          ),
        ),
      ]),
    );
  }
}

class _Hinweis extends StatelessWidget {
  const _Hinweis({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Pdl.goldTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: Pdl.lineGold)),
        child: Text(text, style: const TextStyle(color: Pdl.text)),
      );
}

/* ======================================================================= Feld-Bausteine */

/// Einzelauswahl – bei vielen oder gruppierten Optionen als durchsuchbare Liste.
class AuswahlFeld extends StatelessWidget {
  const AuswahlFeld({super.key, required this.feld, required this.wert, required this.onChanged});
  final Json feld;
  final String? wert;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final opts = objs(feld['optionen']);
    final pflicht = feld['pflicht'] == true;
    final label = '${str(feld['label'])}${pflicht ? ' *' : ''}';
    final aktuell = opts.where((o) => str(o['wert']) == (wert ?? '')).toList();
    final text = aktuell.isEmpty ? (pflicht ? 'Bitte wählen …' : '(keine Auswahl)') : str(aktuell.first['text']);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final r = await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Pdl.panel2,
          builder: (c) => _OptionenSheet(titel: str(feld['label']), optionen: opts, gewaehlt: [wert ?? ''], mehrfach: false, leerErlaubt: !pflicht),
        );
        if (r != null) onChanged(r == '\u0000' ? '' : r);
      },
      child: InputDecorator(
        decoration: deko(label, helper: str(feld['hinweis']).isEmpty ? null : str(feld['hinweis']), suffix: const Icon(Icons.arrow_drop_down, color: Pdl.muted)).copyWith(helperMaxLines: 3),
        child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: aktuell.isEmpty ? Pdl.muted : Pdl.text)),
      ),
    );
  }
}

class MehrfachFeld extends StatelessWidget {
  const MehrfachFeld({super.key, required this.feld, required this.werte, required this.onChanged});
  final Json feld;
  final List<String> werte;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final opts = objs(feld['optionen']);
    final namen = {for (final o in opts) str(o['wert']): str(o['text'])};
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final r = await showModalBottomSheet<List<String>>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Pdl.panel2,
          builder: (c) => _OptionenSheet(titel: str(feld['label']), optionen: opts, gewaehlt: werte, mehrfach: true, leerErlaubt: true),
        );
        if (r != null) onChanged(r);
      },
      child: InputDecorator(
        decoration: deko('${str(feld['label'])} (${werte.length})', helper: str(feld['hinweis']).isEmpty ? null : str(feld['hinweis']), suffix: const Icon(Icons.checklist, color: Pdl.muted))
            .copyWith(helperMaxLines: 3),
        child: werte.isEmpty
            ? const Text('Keine Auswahl', style: TextStyle(color: Pdl.muted))
            : Wrap(spacing: 6, runSpacing: 6, children: [
                for (final w in werte.take(30)) StatusBadge(namen[w] ?? w, color: Pdl.gold),
                if (werte.length > 30) StatusBadge('+${werte.length - 30}', color: Pdl.muted),
              ]),
      ),
    );
  }
}

class _OptionenSheet extends StatefulWidget {
  const _OptionenSheet({required this.titel, required this.optionen, required this.gewaehlt, required this.mehrfach, required this.leerErlaubt});
  final String titel;
  final List<Json> optionen;
  final List<String> gewaehlt;
  final bool mehrfach;
  final bool leerErlaubt;
  @override
  State<_OptionenSheet> createState() => _OptionenSheetState();
}

class _OptionenSheetState extends State<_OptionenSheet> {
  String _q = '';
  late final Set<String> _sel = {...widget.gewaehlt};

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final liste = widget.optionen.where((o) => q.isEmpty || '${o['text']} ${o['gruppe'] ?? ''}'.toLowerCase().contains(q)).toList();
    final kinder = <Widget>[];
    String? gruppe;
    if (!widget.mehrfach && widget.leerErlaubt && q.isEmpty) {
      kinder.add(ListTile(title: const Text('(keine Auswahl)', style: TextStyle(color: Pdl.muted)), onTap: () => Navigator.pop(context, '\u0000')));
    }
    for (final o in liste) {
      final g = str(o['gruppe']);
      if (g.isNotEmpty && g != gruppe) {
        gruppe = g;
        kinder.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Text(g.toUpperCase(), style: const TextStyle(color: Pdl.goldHi, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        ));
      }
      final w = str(o['wert']);
      kinder.add(widget.mehrfach
          ? CheckboxListTile(
              dense: true,
              value: _sel.contains(w),
              activeColor: Pdl.gold,
              checkColor: const Color(0xFF1A1205),
              title: Text(str(o['text'])),
              onChanged: (v) => setState(() => v == true ? _sel.add(w) : _sel.remove(w)),
            )
          : ListTile(
              dense: true,
              title: Text(str(o['text'])),
              trailing: _sel.contains(w) ? const Icon(Icons.check, color: Pdl.gold) : null,
              onTap: () => Navigator.pop(context, w),
            ));
    }
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
            child: Row(children: [
              Expanded(child: Text(widget.titel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
              if (widget.mehrfach) ...[
                TextButton(onPressed: () => setState(_sel.clear), child: const Text('Keine')),
                TextButton(
                  onPressed: () => Navigator.pop(context, widget.optionen.map((o) => str(o['wert'])).where(_sel.contains).toList()),
                  child: const Text('Übernehmen', style: TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w800)),
                ),
              ] else
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ]),
          ),
          if (widget.optionen.length > 8)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: TextField(decoration: deko('Suchen', suffix: const Icon(Icons.search, color: Pdl.muted)), onChanged: (v) => setState(() => _q = v)),
            ),
          Expanded(child: kinder.isEmpty ? const EmptyView('Keine Optionen.') : ListView(children: kinder)),
        ]),
      ),
    );
  }
}

class _DatumFeld extends StatelessWidget {
  const _DatumFeld({required this.label, required this.typ, required this.wert, required this.onChanged, this.hilfe});
  final String label;
  final String typ;
  final String wert;
  final String? hilfe;
  final ValueChanged<String> onChanged;

  String _2(int n) => n.toString().padLeft(2, '0');

  String get _anzeige {
    if (wert.isEmpty) return '–';
    if (typ == 'time') return '${wert.length >= 5 ? wert.substring(0, 5) : wert} Uhr';
    final d = DateTime.tryParse(wert.replaceFirst(' ', 'T'));
    if (d == null) return wert;
    final tag = '${_2(d.day)}.${_2(d.month)}.${d.year}';
    return typ == 'datetime' ? '$tag · ${_2(d.hour)}:${_2(d.minute)} Uhr' : tag;
  }

  Future<void> _waehlen(BuildContext context) async {
    final jetzt = DateTime.now();
    final alt = DateTime.tryParse(wert.replaceFirst(' ', 'T'));
    if (typ == 'time') {
      final teile = wert.split(':');
      final t = await showTimePicker(
        context: context,
        initialTime: teile.length >= 2 ? TimeOfDay(hour: int.tryParse(teile[0]) ?? 20, minute: int.tryParse(teile[1]) ?? 0) : const TimeOfDay(hour: 20, minute: 0),
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
      );
      if (t != null) onChanged('${_2(t.hour)}:${_2(t.minute)}');
      return;
    }
    if (!context.mounted) return;
    final d = await showDatePicker(context: context, initialDate: alt ?? jetzt, firstDate: DateTime(2015), lastDate: DateTime(jetzt.year + 6));
    if (d == null) return;
    if (typ == 'date') {
      onChanged('${d.year}-${_2(d.month)}-${_2(d.day)}');
      return;
    }
    if (!context.mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: alt != null ? TimeOfDay(hour: alt.hour, minute: alt.minute) : const TimeOfDay(hour: 20, minute: 0),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    final z = t ?? const TimeOfDay(hour: 20, minute: 0);
    onChanged('${d.year}-${_2(d.month)}-${_2(d.day)} ${_2(z.hour)}:${_2(z.minute)}');
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _waehlen(context),
      child: InputDecorator(
        decoration: deko(label,
                helper: hilfe,
                suffix: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (wert.isNotEmpty) IconButton(tooltip: 'Leeren', icon: const Icon(Icons.clear, size: 18, color: Pdl.muted), onPressed: () => onChanged('')),
                  Icon(typ == 'time' ? Icons.schedule : Icons.calendar_today, color: Pdl.muted, size: 20),
                  const SizedBox(width: 10),
                ]))
            .copyWith(helperMaxLines: 3),
        child: Text(_anzeige),
      ),
    );
  }
}

/* ======================================================================= Ergebnis anzeigen */

/// Zeigt die Rückmeldung des Servers – inkl. erzeugter Einmal-Passwörter (werden nur einmal angezeigt).
Future<void> zeigeErgebnis(BuildContext context, Json r) async {
  final hinweise = (r['hinweise'] is List) ? (r['hinweise'] as List).map((e) => e.toString()).toList() : <String>[];
  final zugang = objs(r['zugangsdaten']);
  if (zugang.isEmpty) {
    meldung(context, [str(r['message'], 'Gespeichert.'), ...hinweise].join('\n'));
    return;
  }
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      backgroundColor: Pdl.panel2,
      title: const Text('Zugangsdaten'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(str(r['message']), style: const TextStyle(color: Pdl.text2)),
            for (final h in hinweise) Text(h, style: const TextStyle(color: Pdl.muted)),
            const SizedBox(height: 8),
            const Text('Das Einmal-Passwort wird nur jetzt angezeigt (14 Tage gültig). Beim ersten Login muss ein eigenes Passwort vergeben werden.',
                style: TextStyle(color: Pdl.goldHi, fontSize: 13)),
            for (final z in zugang)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Pdl.goldTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: Pdl.lineGold)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${z['name']} · ${z['funktion']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('Login: ${z['email']}', style: const TextStyle(color: Pdl.text2)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(child: SelectableText(str(z['passwort']), style: const TextStyle(fontFamily: 'monospace', fontSize: 18, fontWeight: FontWeight.w800, color: Pdl.goldHi))),
                    IconButton(
                      tooltip: 'Kopieren',
                      icon: const Icon(Icons.copy, color: Pdl.gold),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: 'Login: ${z['email']}\nEinmal-Passwort: ${z['passwort']}\nAdresse: $apiBase/login.php'));
                        meldung(c, 'Zugangsdaten kopiert.');
                      },
                    ),
                  ]),
                  if (z['mail'] == true) const Text('✓ Zusätzlich per E-Mail gesendet.', style: TextStyle(color: Pdl.ok, fontSize: 12.5)),
                  if (z['mail'] == false) const Text('E-Mail konnte nicht gesendet werden – bitte die Daten selbst weitergeben.', style: TextStyle(color: Pdl.redHi, fontSize: 12.5)),
                ]),
              ),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Notiert – schließen'))],
    ),
  );
}
