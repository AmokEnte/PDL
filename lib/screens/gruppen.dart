import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Gruppen-Chat: Verlauf mit Absendernamen, Systemhinweisen und Eingabefeld.
class GruppeScreen extends StatefulWidget {
  const GruppeScreen({super.key, required this.gruppeId, this.name = ''});
  final int gruppeId;
  final String name;
  @override
  State<GruppeScreen> createState() => _GruppeScreenState();
}

class _GruppeScreenState extends State<GruppeScreen> {
  Json _gruppe = {};
  List<Json> _mitglieder = [];
  List<Json> _msgs = [];
  bool _laedt = true;
  String? _fehler;
  bool _sendet = false;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _laden();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _laden(still: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _laden({bool still = false}) async {
    try {
      final d = obj(await Api.i.get('nachrichten/gruppe/${widget.gruppeId}', null, still));
      if (!mounted) return;
      final neu = objs(d['nachrichten']);
      final mehr = neu.length != _msgs.length;
      setState(() {
        _gruppe = obj(d['gruppe']);
        _mitglieder = objs(d['mitglieder']);
        _msgs = neu;
        _laedt = false;
        _fehler = null;
      });
      if (mehr) _nachUnten();
    } catch (e) {
      if (mounted && !still) setState(() { _fehler = e.toString(); _laedt = false; });
    }
  }

  void _nachUnten() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  Future<void> _senden() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    setState(() => _sendet = true);
    try {
      await Api.i.post('nachrichten/gruppe/${widget.gruppeId}', {'text': t});
      _text.clear();
      await _laden();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _sendet = false);
    }
  }

  Future<void> _info() async {
    final weg = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => GruppeInfoScreen(gruppeId: widget.gruppeId, gruppe: _gruppe, mitglieder: _mitglieder)),
    );
    if (!mounted) return;
    if (weg == true) {
      Navigator.pop(context);
    } else {
      _laden();
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = str(_gruppe['name'], widget.name);
    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: _gruppe.isEmpty ? null : _info,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.toUpperCase(), overflow: TextOverflow.ellipsis),
            if (_mitglieder.isNotEmpty)
              Text(
                _mitglieder.map((m) => str(m['name']).split(' ').first).join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Pdl.muted),
              ),
          ]),
        ),
        actions: [IconButton(tooltip: 'Gruppeninfo', icon: const Icon(Icons.info_outline), onPressed: _gruppe.isEmpty ? null : _info)],
      ),
      body: Column(children: [
        Expanded(
          child: _laedt
              ? const Center(child: CircularProgressIndicator(color: Pdl.gold))
              : (_fehler != null
                  ? ErrorView(message: _fehler!, onRetry: _laden)
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(12),
                      itemCount: _msgs.length,
                      itemBuilder: (c, i) => _msgs[i]['system'] == true ? _SystemZeile(m: _msgs[i]) : _GruppenBlase(m: _msgs[i]),
                    )),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: const BoxDecoration(color: Color(0xF50C0C0E), border: Border(top: BorderSide(color: Pdl.line2))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 5000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: deko('Nachricht an die Gruppe …').copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Pdl.gold, foregroundColor: const Color(0xFF1A1205)),
                onPressed: _sendet || _fehler != null ? null : _senden,
                icon: _sendet ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _SystemZeile extends StatelessWidget {
  const _SystemZeile({required this.m});
  final Json m;
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: Pdl.panel2, borderRadius: BorderRadius.circular(999)),
          child: Text(str(m['text']), textAlign: TextAlign.center, style: const TextStyle(color: Pdl.muted, fontSize: 12)),
        ),
      );
}

class _GruppenBlase extends StatelessWidget {
  const _GruppenBlase({required this.m});
  final Json m;
  @override
  Widget build(BuildContext context) {
    final mein = m['von_mir'] == true;
    return Align(
      alignment: mein ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
          decoration: BoxDecoration(
            color: mein ? const Color(0xFF2E2614) : Pdl.panel2,
            border: Border.all(color: mein ? Pdl.lineGold : Pdl.line2),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(mein ? 14 : 4),
              bottomRight: Radius.circular(mein ? 4 : 14),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!mein) Text(str(m['von']), style: const TextStyle(color: Pdl.goldHi, fontSize: 12.5, fontWeight: FontWeight.w700)),
            SelectableText(str(m['text']), style: const TextStyle(height: 1.35)),
            const SizedBox(height: 3),
            Align(alignment: Alignment.centerRight, child: Text(terminText(m['zeit']), style: const TextStyle(color: Pdl.muted, fontSize: 11))),
          ]),
        ),
      ),
    );
  }
}

/// Gruppeninfo: Mitglieder, Stummschalten, Bearbeiten, Verlassen, Löschen.
class GruppeInfoScreen extends StatefulWidget {
  const GruppeInfoScreen({super.key, required this.gruppeId, required this.gruppe, required this.mitglieder});
  final int gruppeId;
  final Json gruppe;
  final List<Json> mitglieder;
  @override
  State<GruppeInfoScreen> createState() => _GruppeInfoScreenState();
}

class _GruppeInfoScreenState extends State<GruppeInfoScreen> {
  late bool _stumm = widget.gruppe['stumm'] == true;
  bool _busy = false;

  Future<bool> _frage(String titel, String text, String ok) async {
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

  Future<void> _aktion(String aktion, {Map<String, dynamic>? body, bool schliessen = false}) async {
    setState(() => _busy = true);
    try {
      final r = obj(await Api.i.post('nachrichten/gruppe/${widget.gruppeId}/$aktion', body ?? {}));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Erledigt.'));
      if (schliessen) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.gruppe['admin'] == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('GRUPPENINFO'),
        actions: [
          if (admin)
            IconButton(
              tooltip: 'Bearbeiten',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final r = await Navigator.push<int>(
                  context,
                  MaterialPageRoute(builder: (_) => GruppeFormScreen(gruppeId: widget.gruppeId, gruppe: widget.gruppe, mitglieder: widget.mitglieder)),
                );
                if (r != null && mounted) Navigator.pop(context, false);
              },
            ),
        ],
      ),
      body: PageList(children: [
        ContentWidth(
          max: 720,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PdlCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const CircleAvatar(radius: 26, backgroundColor: Pdl.panel3, child: Icon(Icons.groups, color: Pdl.gold)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(str(widget.gruppe['name']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                ]),
                if (str(widget.gruppe['beschreibung']).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(str(widget.gruppe['beschreibung']), style: const TextStyle(color: Pdl.text2)),
                ],
              ]),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              value: !_stumm,
              activeColor: Pdl.gold,
              title: const Text('Push-Benachrichtigungen'),
              subtitle: const Text('Für neue Nachrichten in dieser Gruppe', style: TextStyle(color: Pdl.muted)),
              onChanged: _busy
                  ? null
                  : (v) {
                      setState(() => _stumm = !v);
                      _aktion('stumm', body: {'stumm': !v});
                    },
            ),
            const SizedBox(height: 8),
            Text('${widget.mitglieder.length} MITGLIEDER', style: const TextStyle(color: Pdl.muted, fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final m in widget.mitglieder)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: CircleAvatar(backgroundColor: Pdl.panel3, child: Text(initialen(str(m['name'])), style: const TextStyle(color: Pdl.text2, fontSize: 13))),
                title: Text(str(m['name'])),
                subtitle: Text(str(m['info']), style: const TextStyle(color: Pdl.muted)),
                trailing: m['admin'] == true ? const StatusBadge('Admin', color: Pdl.gold) : null,
              ),
            const SizedBox(height: 18),
            GoldButton(
              label: 'Gruppe verlassen',
              icon: Icons.logout,
              ghost: true,
              expand: true,
              onPressed: _busy
                  ? null
                  : () async {
                      if (await _frage('Gruppe verlassen?', 'Du erhältst danach keine Nachrichten mehr aus „${widget.gruppe['name']}“.', 'Verlassen')) {
                        await _aktion('verlassen', schliessen: true);
                      }
                    },
            ),
            if (admin) ...[
              const SizedBox(height: 10),
              GoldButton(
                label: 'Gruppe löschen',
                icon: Icons.delete_outline,
                ghost: true,
                expand: true,
                onPressed: _busy
                    ? null
                    : () async {
                        if (await _frage('Gruppe löschen?', 'Die Gruppe wird mit allen Nachrichten für alle Mitglieder endgültig gelöscht. Das kann nicht rückgängig gemacht werden.', 'Löschen')) {
                          await _aktion('loeschen', schliessen: true);
                        }
                      },
              ),
            ],
            const SizedBox(height: 24),
          ]),
        ),
      ]),
    );
  }
}

/// Gruppe anlegen oder bearbeiten. Gibt die Gruppen-ID zurück.
class GruppeFormScreen extends StatefulWidget {
  const GruppeFormScreen({super.key, this.gruppeId, this.gruppe, this.mitglieder = const []});
  final int? gruppeId;
  final Json? gruppe;
  final List<Json> mitglieder;
  @override
  State<GruppeFormScreen> createState() => _GruppeFormScreenState();
}

class _GruppeFormScreenState extends State<GruppeFormScreen> {
  late final _name = TextEditingController(text: str(widget.gruppe?['name']));
  late final _beschr = TextEditingController(text: str(widget.gruppe?['beschreibung']));
  late final Set<int> _sel = {...widget.mitglieder.map((m) => toInt(m['id']))};
  late final Set<int> _admins = {...widget.mitglieder.where((m) => m['admin'] == true).map((m) => toInt(m['id']))};
  int _ich = 0;
  List<Json> _personen = [];
  bool _laedt = true;
  bool _busy = false;
  String _q = '';
  String? _fehler;

  bool get _bearbeiten => widget.gruppeId != null;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _name.dispose();
    _beschr.dispose();
    super.dispose();
  }

  Future<void> _laden() async {
    try {
      final d = obj(await Api.i.get('nachrichten/kontakte'));
      final me = obj(await Api.i.get('auth/me'));
      final liste = objs(d['kontakte']);
      final ids = liste.map((k) => toInt(k['id'])).toSet();
      _ich = toInt(me['id']);
      // bisherige Mitglieder immer anzeigen (auch wenn sie nicht in der Kontaktliste stehen)
      for (final m in widget.mitglieder) {
        if (!ids.contains(toInt(m['id'])) && toInt(m['id']) != _ich) liste.add(m);
      }
      liste.sort((a, b) => str(a['name']).compareTo(str(b['name'])));
      if (mounted) setState(() { _personen = liste.where((k) => toInt(k['id']) != _ich).toList(); _laedt = false; });
    } catch (e) {
      if (mounted) setState(() { _fehler = e.toString(); _laedt = false; });
    }
  }

  Future<void> _speichern() async {
    if (_name.text.trim().isEmpty) {
      meldung(context, 'Bitte einen Gruppennamen angeben.', fehler: true);
      return;
    }
    final mitglieder = _sel.where((id) => id != _ich).toList();
    if (mitglieder.isEmpty) {
      meldung(context, 'Bitte mindestens ein Mitglied auswählen.', fehler: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final body = <String, dynamic>{'name': _name.text.trim(), 'beschreibung': _beschr.text.trim(), 'mitglieder': mitglieder};
      Json r;
      if (_bearbeiten) {
        body['admins'] = _admins.where((id) => _sel.contains(id) || id == _ich).toList();
        r = obj(await Api.i.post('nachrichten/gruppe/${widget.gruppeId}/bearbeiten', body));
      } else {
        r = obj(await Api.i.post('nachrichten/gruppe', body));
      }
      if (!mounted) return;
      meldung(context, str(r['message'], 'Gespeichert.'));
      Navigator.pop(context, toInt(r['id']));
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final liste = q.isEmpty ? _personen : _personen.where((k) => '${k['name']} ${k['info']}'.toLowerCase().contains(q)).toList();
    final anzahl = _sel.where((id) => id != _ich).length;
    return Scaffold(
      appBar: AppBar(title: Text(_bearbeiten ? 'GRUPPE BEARBEITEN' : 'NEUE GRUPPE')),
      body: _laedt
          ? const Center(child: CircularProgressIndicator(color: Pdl.gold))
          : (_fehler != null
              ? ErrorView(message: _fehler!, onRetry: _laden)
              : Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
                      TextField(controller: _name, maxLength: 100, textCapitalization: TextCapitalization.sentences, decoration: deko('Name der Gruppe *', hint: 'z. B. Kapitäne B-Liga').copyWith(counterText: '')),
                      const SizedBox(height: 10),
                      TextField(controller: _beschr, maxLength: 255, textCapitalization: TextCapitalization.sentences, decoration: deko('Beschreibung (optional)').copyWith(counterText: '')),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(child: Text('MITGLIEDER ($anzahl + du)', style: const TextStyle(color: Pdl.muted, fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w700))),
                        TextButton(
                          onPressed: () => setState(() {
                            final alle = liste.every((k) => _sel.contains(toInt(k['id'])));
                            for (final k in liste) {
                              alle ? _sel.remove(toInt(k['id'])) : _sel.add(toInt(k['id']));
                            }
                          }),
                          child: const Text('Alle sichtbaren'),
                        ),
                      ]),
                      TextField(decoration: deko('Namen oder Team suchen', suffix: const Icon(Icons.search, color: Pdl.muted)), onChanged: (v) => setState(() => _q = v)),
                      const SizedBox(height: 8),
                      if (liste.isEmpty) const EmptyView('Keine passenden Personen.'),
                      for (final k in liste)
                        CheckboxListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          value: _sel.contains(toInt(k['id'])),
                          activeColor: Pdl.gold,
                          checkColor: const Color(0xFF1A1205),
                          title: Text(str(k['name'])),
                          subtitle: Text(str(k['info']), style: const TextStyle(color: Pdl.muted)),
                          secondary: _bearbeiten && _sel.contains(toInt(k['id']))
                              ? FilterChip(
                                  label: const Text('Admin', style: TextStyle(fontSize: 12)),
                                  selected: _admins.contains(toInt(k['id'])),
                                  selectedColor: const Color(0xFF2E2614),
                                  checkmarkColor: Pdl.gold,
                                  onSelected: (v) => setState(() => v ? _admins.add(toInt(k['id'])) : _admins.remove(toInt(k['id']))),
                                )
                              : null,
                          onChanged: (v) => setState(() => v == true ? _sel.add(toInt(k['id'])) : _sel.remove(toInt(k['id']))),
                        ),
                    ]),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: GoldButton(label: _bearbeiten ? 'Gruppe speichern' : 'Gruppe erstellen', icon: Icons.check, expand: true, busy: _busy, onPressed: _speichern),
                    ),
                  ),
                ])),
    );
  }
}
