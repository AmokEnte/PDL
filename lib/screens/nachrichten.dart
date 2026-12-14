import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'gruppen.dart';

/// Postfach: Gespräche (Direktnachrichten), Rundnachrichten, gesendete Rundnachrichten und Kontaktanfragen.
class NachrichtenScreen extends StatefulWidget {
  const NachrichtenScreen({super.key, this.startTab = 0});
  final int startTab;
  @override
  State<NachrichtenScreen> createState() => _NachrichtenScreenState();
}

class _NachrichtenScreenState extends State<NachrichtenScreen> {
  Json? _d;
  String? _fehler;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    try {
      final d = obj(await Api.i.get('nachrichten'));
      if (mounted) setState(() { _d = d; _fehler = null; });
    } catch (e) {
      if (mounted) setState(() => _fehler = e.toString());
    }
  }

  Future<void> _oeffne(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    _laden();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (_fehler != null && d == null) {
      return Scaffold(appBar: AppBar(title: const Text('NACHRICHTEN')), body: ErrorView(message: _fehler!, onRetry: _laden));
    }
    if (d == null) {
      return Scaffold(appBar: AppBar(title: const Text('NACHRICHTEN')), body: const Center(child: CircularProgressIndicator(color: Pdl.gold)));
    }
    final darfRund = d['darf_rund'] == true;
    final darfKontakt = d['darf_kontakt'] == true;
    final tabs = <Tab>[
      Tab(text: _mitZahl('Gespräche', objs(d['gespraeche']).fold<int>(0, (s, g) => s + toInt(g['ungelesen'])))),
      Tab(text: _mitZahl('Gruppen', objs(d['gruppen']).fold<int>(0, (s, g) => s + toInt(g['ungelesen'])))),
      Tab(text: _mitZahl('Rund', objs(d['rund']).where((n) => n['gelesen'] != true).length)),
      if (darfRund) const Tab(text: 'Gesendet'),
      if (darfKontakt) Tab(text: _mitZahl('Kontakt', toInt(d['kontakt_offen']))),
    ];
    final views = <Widget>[
      _gespraeche(objs(d['gespraeche'])),
      _gruppen(objs(d['gruppen'])),
      _rund(objs(d['rund'])),
      if (darfRund) _gesendet(objs(d['gesendet'])),
      if (darfKontakt) KontaktanfragenView(onGeaendert: _laden),
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: widget.startTab.clamp(0, tabs.length - 1).toInt(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('NACHRICHTEN'),
          actions: [IconButton(tooltip: 'Aktualisieren', icon: const Icon(Icons.refresh), onPressed: _laden)],
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, indicatorColor: Pdl.gold, labelColor: Pdl.goldHi, unselectedLabelColor: Pdl.muted, tabs: tabs),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: Pdl.gold,
          foregroundColor: const Color(0xFF1A1205),
          icon: const Icon(Icons.edit),
          label: const Text('Schreiben', style: TextStyle(fontWeight: FontWeight.w800)),
          onPressed: () => _schreiben(darfRund),
        ),
        body: TabBarView(children: views),
      ),
    );
  }

  String _mitZahl(String t, int n) => n > 0 ? '$t ($n)' : t;

  Future<void> _schreiben(bool darfRund) async {
    final wahl = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Pdl.panel2,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.chat_bubble_outline, color: Pdl.gold), title: const Text('Direktnachricht'), subtitle: const Text('An eine Person', style: TextStyle(color: Pdl.muted)), onTap: () => Navigator.pop(c, 'direkt')),
          ListTile(leading: const Icon(Icons.groups_outlined, color: Pdl.gold), title: const Text('Neue Gruppe'), subtitle: const Text('Gruppen-Chat mit mehreren Personen', style: TextStyle(color: Pdl.muted)), onTap: () => Navigator.pop(c, 'gruppe')),
          if (darfRund) ListTile(leading: const Icon(Icons.campaign_outlined, color: Pdl.gold), title: const Text('Rundnachricht'), subtitle: const Text('An Kapitäne, eine Liga, ein Team oder alle', style: TextStyle(color: Pdl.muted)), onTap: () => Navigator.pop(c, 'rund')),
        ]),
      ),
    );
    if (wahl == 'direkt') await _oeffne(const NeueNachrichtScreen());
    if (wahl == 'rund') await _oeffne(const RundSchreibenScreen());
    if (wahl == 'gruppe' && mounted) {
      final gid = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const GruppeFormScreen()));
      if (gid != null && gid > 0) await _oeffne(GruppeScreen(gruppeId: gid));
      _laden();
    }
  }

  Widget _gespraeche(List<Json> liste) {
    return RefreshIndicator(
      color: Pdl.gold,
      onRefresh: _laden,
      child: PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
        if (liste.isEmpty) const EmptyView('Noch keine Gespräche. Über „Schreiben“ erreichst du die Ligaleitung oder andere Kapitäne.', icon: Icons.forum_outlined),
        for (final g in liste)
          _Zeile(
            titel: str(obj(g['partner'])['name']),
            unter: str(obj(g['partner'])['info']),
            vorschau: '${g['von_mir'] == true ? 'Du: ' : ''}${str(g['text'])}',
            zeit: g['zeit'],
            neu: toInt(g['ungelesen']),
            icon: Icons.person_outline,
            onTap: () => _oeffne(GespraechScreen(partnerId: toInt(obj(g['partner'])['id']), name: str(obj(g['partner'])['name']))),
          ),
      ]),
    );
  }

  Widget _gruppen(List<Json> liste) {
    return RefreshIndicator(
      color: Pdl.gold,
      onRefresh: _laden,
      child: PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
        if (liste.isEmpty) const EmptyView('Noch keine Gruppen. Über „Schreiben“ → „Neue Gruppe“ legst du z. B. eine Gruppe für deine Liga oder das Turnier-Team an.', icon: Icons.groups_outlined),
        for (final g in liste)
          _Zeile(
            titel: str(g['name']),
            unter: '${g['anzahl']} Mitglieder${g['stumm'] == true ? ' · stumm' : ''}',
            vorschau: str(g['text']),
            zeit: g['zeit'],
            neu: toInt(g['ungelesen']),
            icon: Icons.groups_outlined,
            onTap: () => _oeffne(GruppeScreen(gruppeId: toInt(g['id']), name: str(g['name']))),
          ),
      ]),
    );
  }

  Widget _rund(List<Json> liste) {
    return RefreshIndicator(
      color: Pdl.gold,
      onRefresh: _laden,
      child: PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
        if (liste.isEmpty) const EmptyView('Keine Rundnachrichten.', icon: Icons.campaign_outlined),
        for (final n in liste)
          _Zeile(
            titel: str(n['betreff']),
            unter: 'von ${str(n['von'])}',
            vorschau: str(n['text']),
            zeit: n['zeit'],
            neu: n['gelesen'] == true ? 0 : 1,
            icon: Icons.campaign_outlined,
            onTap: () => _oeffne(RundnachrichtScreen(id: toInt(n['id']))),
          ),
      ]),
    );
  }

  Widget _gesendet(List<Json> liste) {
    return RefreshIndicator(
      color: Pdl.gold,
      onRefresh: _laden,
      child: PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
        if (liste.isEmpty) const EmptyView('Noch keine Rundnachrichten gesendet.', icon: Icons.outbox_outlined),
        for (final n in liste)
          _Zeile(
            titel: str(n['betreff']),
            unter: '${str(n['ziel'])} · ${n['gelesen']}/${n['anzahl']} gelesen',
            vorschau: str(n['text']),
            zeit: n['zeit'],
            neu: 0,
            icon: Icons.outbox_outlined,
            onTap: () => _oeffne(RundnachrichtScreen(id: toInt(n['id']))),
          ),
      ]),
    );
  }
}

class _Zeile extends StatelessWidget {
  const _Zeile({required this.titel, required this.unter, required this.vorschau, required this.zeit, required this.neu, required this.icon, required this.onTap});
  final String titel;
  final String unter;
  final String vorschau;
  final dynamic zeit;
  final int neu;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PdlCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      color: neu > 0 ? const Color(0xFF22161A) : null,
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(backgroundColor: neu > 0 ? Pdl.red : Pdl.panel3, child: Icon(icon, color: Colors.white, size: 20)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(titel, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: neu > 0 ? FontWeight.w800 : FontWeight.w600))),
              Text(datum(zeit), style: const TextStyle(color: Pdl.muted, fontSize: 12)),
            ]),
            if (unter.isNotEmpty) Text(unter, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
            const SizedBox(height: 3),
            Text(vorschau, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pdl.text2, fontSize: 13.5)),
          ]),
        ),
        if (neu > 0) ...[const SizedBox(width: 8), StatusBadge(neu > 1 ? '$neu neu' : 'neu', color: Pdl.red)],
      ]),
    );
  }
}

/// Gesprächsverlauf mit einer Person.
class GespraechScreen extends StatefulWidget {
  const GespraechScreen({super.key, required this.partnerId, this.name = ''});
  final int partnerId;
  final String name;
  @override
  State<GespraechScreen> createState() => _GespraechScreenState();
}

class _GespraechScreenState extends State<GespraechScreen> {
  List<Json> _msgs = [];
  Json _partner = {};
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
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _laden(still: true));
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
      final d = obj(await Api.i.get('nachrichten/direkt/${widget.partnerId}', null, still));
      if (!mounted) return;
      final neu = objs(d['nachrichten']);
      final mehr = neu.length != _msgs.length;
      setState(() {
        _partner = obj(d['partner']);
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
      await Api.i.post('nachrichten/direkt/${widget.partnerId}', {'text': t});
      _text.clear();
      await _laden();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _sendet = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = str(_partner['name'], widget.name);
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name.toUpperCase(), overflow: TextOverflow.ellipsis),
          if (str(_partner['info']).isNotEmpty) Text(str(_partner['info']), style: const TextStyle(fontSize: 12, color: Pdl.muted, fontFamily: null)),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: _laedt
              ? const Center(child: CircularProgressIndicator(color: Pdl.gold))
              : (_fehler != null
                  ? ErrorView(message: _fehler!, onRetry: _laden)
                  : (_msgs.isEmpty
                      ? const EmptyView('Noch keine Nachrichten – schreib die erste.', icon: Icons.forum_outlined)
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          itemCount: _msgs.length,
                          itemBuilder: (c, i) => _Blase(m: _msgs[i]),
                        ))),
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
                  decoration: deko('Nachricht schreiben …').copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Pdl.gold, foregroundColor: const Color(0xFF1A1205)),
                onPressed: _sendet ? null : _senden,
                icon: _sendet ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Blase extends StatelessWidget {
  const _Blase({required this.m});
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
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SelectableText(str(m['text']), style: const TextStyle(height: 1.35)),
            const SizedBox(height: 3),
            Text(terminText(m['zeit']), style: const TextStyle(color: Pdl.muted, fontSize: 11)),
          ]),
        ),
      ),
    );
  }
}

/// Rundnachricht lesen.
class RundnachrichtScreen extends StatelessWidget {
  const RundnachrichtScreen({super.key, required this.id});
  final int id;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('RUNDNACHRICHT')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('nachrichten/rund/$id')),
        builder: (context, n, reload) => PageList(children: [
          ContentWidth(
            max: 760,
            child: PdlCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(terminText(n['zeit']), style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                Text(str(n['betreff']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
                const SizedBox(height: 4),
                Text('Von ${str(n['von'])} · an ${str(n['ziel'])}', style: const TextStyle(color: Pdl.text2)),
                const Divider(height: 26, color: Pdl.line2),
                SelectableText(str(n['text']), style: const TextStyle(height: 1.45, fontSize: 15)),
                if (n['eigene'] != true && n['absender_id'] != null) ...[
                  const SizedBox(height: 18),
                  GoldButton(
                    label: 'Dem Absender antworten',
                    icon: Icons.reply,
                    onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GespraechScreen(partnerId: toInt(n['absender_id']), name: str(n['von'])))),
                  ),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Neue Direktnachricht: Empfänger wählen.
class NeueNachrichtScreen extends StatefulWidget {
  const NeueNachrichtScreen({super.key});
  @override
  State<NeueNachrichtScreen> createState() => _NeueNachrichtScreenState();
}

class _NeueNachrichtScreenState extends State<NeueNachrichtScreen> {
  String _suche = '';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NEUE NACHRICHT')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('nachrichten/kontakte')),
        builder: (context, d, reload) {
          final alle = objs(d['kontakte']);
          final q = _suche.toLowerCase();
          final liste = q.isEmpty ? alle : alle.where((k) => '${k['name']} ${k['info']}'.toLowerCase().contains(q)).toList();
          return PageList(children: [
            TextField(decoration: deko('Suchen', suffix: const Icon(Icons.search, color: Pdl.muted)), onChanged: (v) => setState(() => _suche = v)),
            const SizedBox(height: 12),
            if (liste.isEmpty) const EmptyView('Keine passenden Empfänger.'),
            for (final k in liste)
              PdlCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GespraechScreen(partnerId: toInt(k['id']), name: str(k['name'])))),
                child: Row(children: [
                  CircleAvatar(backgroundColor: Pdl.panel3, child: Text(initialen(str(k['name'])), style: const TextStyle(color: Pdl.text2, fontSize: 13))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(str(k['name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(str(k['info']), style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: Pdl.muted),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

/// Rundnachricht schreiben (Ligaleitung).
class RundSchreibenScreen extends StatefulWidget {
  const RundSchreibenScreen({super.key});
  @override
  State<RundSchreibenScreen> createState() => _RundSchreibenScreenState();
}

class _RundSchreibenScreenState extends State<RundSchreibenScreen> {
  String? _ziel = 'kapitaene';
  final _betreff = TextEditingController();
  final _text = TextEditingController();
  bool _mail = false;
  bool _busy = false;

  @override
  void dispose() {
    _betreff.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _senden() async {
    if (_betreff.text.trim().isEmpty || _text.text.trim().isEmpty || _ziel == null) {
      meldung(context, 'Bitte Empfänger, Betreff und Text angeben.', fehler: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = obj(await Api.i.post('nachrichten/rund', {'ziel': _ziel, 'betreff': _betreff.text, 'text': _text.text, 'mail': _mail}));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Gesendet.'));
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
      appBar: AppBar(title: const Text('RUNDNACHRICHT')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('nachrichten/kontakte')),
        builder: (context, d, reload) {
          final ziele = objs(d['ziele']);
          return PageList(children: [
            ContentWidth(
              max: 720,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Kommt als Push-Nachricht aufs Handy und landet im Postfach der Empfänger (App & Webseite).', style: TextStyle(color: Pdl.muted)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: ziele.any((z) => z['wert'] == _ziel) ? _ziel : null,
                  isExpanded: true,
                  dropdownColor: Pdl.panel2,
                  decoration: deko('Empfänger'),
                  items: [for (final z in ziele) DropdownMenuItem(value: str(z['wert']), child: Text(str(z['text']), overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() => _ziel = v),
                ),
                const SizedBox(height: 12),
                TextField(controller: _betreff, maxLength: 200, decoration: deko('Betreff')),
                const SizedBox(height: 6),
                TextField(controller: _text, minLines: 6, maxLines: 14, maxLength: 5000, textCapitalization: TextCapitalization.sentences, decoration: deko('Nachricht')),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _mail,
                  activeColor: Pdl.gold,
                  title: const Text('Zusätzlich per E-Mail senden'),
                  onChanged: (v) => setState(() => _mail = v),
                ),
                const SizedBox(height: 8),
                GoldButton(label: 'Rundnachricht senden', icon: Icons.campaign, expand: true, busy: _busy, onPressed: _senden),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

/// Kontaktanfragen aus dem Kontaktformular der Webseite (Ligaleitung).
class KontaktanfragenView extends StatefulWidget {
  const KontaktanfragenView({super.key, this.onGeaendert});
  final VoidCallback? onGeaendert;
  @override
  State<KontaktanfragenView> createState() => _KontaktanfragenViewState();
}

class _KontaktanfragenViewState extends State<KontaktanfragenView> {
  final _key = GlobalKey<DataViewState<List<Json>>>();

  Future<void> _aktion(String route, [Map<String, dynamic>? body]) async {
    try {
      final r = obj(await Api.i.post(route, body));
      if (mounted) meldung(context, str(r['message'], 'Erledigt.'));
      _key.currentState?.reload();
      widget.onGeaendert?.call();
    } on ApiException catch (e) {
      if (mounted) meldung(context, e.message, fehler: true);
    }
  }

  Future<void> _antworten(Json k) async {
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: Text('Antwort an ${k['name']}'),
        content: SizedBox(
          width: 480,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Wird per E-Mail an ${k['email']} gesendet.', style: const TextStyle(color: Pdl.muted)),
            const SizedBox(height: 10),
            TextField(controller: t, minLines: 5, maxLines: 10, autofocus: true, textCapitalization: TextCapitalization.sentences, decoration: deko('Antwort')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Senden')),
        ],
      ),
    );
    if (ok == true) await _aktion('kontaktanfrage/${k['id']}/antworten', {'text': t.text});
  }

  Future<void> _loeschen(Json k) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: const Text('Anfrage löschen?'),
        content: const Text('Die Anfrage wird endgültig gelöscht. Das kann nicht rückgängig gemacht werden.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok == true) await _aktion('kontaktanfrage/${k['id']}/loeschen');
  }

  @override
  Widget build(BuildContext context) {
    return DataView<List<Json>>(
      key: _key,
      load: () async => objs(await Api.i.get('kontaktanfragen')),
      builder: (context, liste, reload) => PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
        if (liste.isEmpty) const EmptyView('Keine Kontaktanfragen.', icon: Icons.mail_outline),
        for (final k in liste)
          PdlCard(
            color: k['gelesen'] == true ? null : const Color(0xFF22161A),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(str(k['betreff']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                if (k['antwort'] != null) const StatusBadge('beantwortet', color: Pdl.ok) else if (k['gelesen'] != true) const StatusBadge('neu', color: Pdl.red),
              ]),
              Text('${k['name']} · ${terminText(k['zeit'])}', style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: str(k['email'])));
                  meldung(context, 'E-Mail-Adresse kopiert.');
                },
                child: Text(str(k['email']), style: const TextStyle(color: Pdl.goldHi)),
              ),
              const SizedBox(height: 8),
              SelectableText(str(k['nachricht']), style: const TextStyle(color: Pdl.text2, height: 1.4)),
              if (k['antwort'] != null)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Pdl.goldTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: Pdl.lineGold)),
                  child: Text('Antwort vom ${terminText(k['beantwortet_am'])}:\n${k['antwort']}', style: const TextStyle(color: Pdl.text2)),
                ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (k['antwort'] == null) GoldButton(label: 'Antworten', icon: Icons.reply, onPressed: () => _antworten(k)),
                GoldButton(
                  label: k['gelesen'] == true ? 'Als ungelesen markieren' : 'Als gelesen markieren',
                  ghost: true,
                  onPressed: () => _aktion('kontaktanfrage/${k['id']}/gelesen', {'gelesen': k['gelesen'] != true}),
                ),
                GoldButton(label: 'Löschen', ghost: true, onPressed: () => _loeschen(k)),
              ]),
            ]),
          ),
      ]),
    );
  }
}
