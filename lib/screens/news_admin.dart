import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class NewsAdminScreen extends StatefulWidget {
  const NewsAdminScreen({super.key});
  @override
  State<NewsAdminScreen> createState() => _NewsAdminScreenState();
}

class _NewsAdminScreenState extends State<NewsAdminScreen> {
  final _key = GlobalKey<DataViewState<List<Json>>>();

  Future<void> _oeffnen([Json? n]) async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => NewsEditor(news: n)));
    if (ok == true) _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NEWS VERWALTEN')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Pdl.gold,
        foregroundColor: const Color(0xFF1A1205),
        onPressed: () => _oeffnen(),
        icon: const Icon(Icons.add),
        label: const Text('Neuer Beitrag', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: DataView<List<Json>>(
        key: _key,
        load: () async => objs(await Api.i.get('admin/news')),
        builder: (context, liste, reload) => PageList(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
          if (liste.isEmpty) const EmptyView('Noch keine Beiträge.', icon: Icons.article_outlined),
          for (final n in liste)
            PdlCard(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              onTap: () => _oeffnen(n),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 64,
                    height: 48,
                    child: n['bild'] != null
                        ? Image.network(str(n['bild']), fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Pdl.panel3))
                        : Container(color: Pdl.panel3, child: const Icon(Icons.article_outlined, color: Pdl.muted)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(str(n['titel']), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('${datum(n['datum'])}${str(n['kategorie']).isNotEmpty ? ' · ${n['kategorie']}' : ''}', style: const TextStyle(color: Pdl.muted, fontSize: 12.5)),
                  ]),
                ),
                const SizedBox(width: 6),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  StatusBadge(n['status'] == 'veroeffentlicht' ? 'online' : 'Entwurf', color: n['status'] == 'veroeffentlicht' ? Pdl.ok : Pdl.muted),
                  if (n['angepinnt'] == true) const Padding(padding: EdgeInsets.only(top: 4), child: Icon(Icons.push_pin, size: 16, color: Pdl.gold)),
                ]),
              ]),
            ),
        ]),
      ),
    );
  }
}

class NewsEditor extends StatefulWidget {
  const NewsEditor({super.key, this.news});
  final Json? news;
  @override
  State<NewsEditor> createState() => _NewsEditorState();
}

class _NewsEditorState extends State<NewsEditor> {
  late final _titel = TextEditingController(text: str(widget.news?['titel']));
  late final _teaser = TextEditingController(text: str(widget.news?['teaser_roh']));
  late final _inhalt = TextEditingController(text: str(widget.news?['inhalt']));
  late final _kategorie = TextEditingController(text: str(widget.news?['kategorie']));
  late bool _online = widget.news == null ? true : widget.news!['status'] == 'veroeffentlicht';
  late bool _pin = widget.news?['angepinnt'] == true;
  String? _bildPfad;
  bool _bildEntfernen = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_titel, _teaser, _inhalt, _kategorie]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _bildWaehlen() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
      if (x != null) {
        setState(() {
          _bildPfad = x.path;
          _bildEntfernen = false;
        });
      }
    } catch (_) {
      if (mounted) meldung(context, 'Das Bild konnte nicht geladen werden.', fehler: true);
    }
  }

  Future<void> _speichern() async {
    if (_titel.text.trim().isEmpty || _inhalt.text.trim().isEmpty) {
      meldung(context, 'Bitte Titel und Text eingeben.', fehler: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = obj(await Api.i.postMultipart('admin/news', {
        if (widget.news != null) 'id': '${widget.news!['id']}',
        'titel': _titel.text,
        'teaser': _teaser.text,
        'inhalt': _inhalt.text,
        'kategorie': _kategorie.text,
        'status': _online ? 'veroeffentlicht' : 'entwurf',
        'angepinnt': _pin ? '1' : '0',
        if (_bildEntfernen) 'bild_entfernen': '1',
      }, fileField: _bildPfad == null ? null : 'bild', filePath: _bildPfad));
      if (!mounted) return;
      meldung(context, str(r['message'], 'Gespeichert.'));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      meldung(context, e.message, fehler: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loeschen() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pdl.panel2,
        title: const Text('Beitrag löschen?'),
        content: Text('„${widget.news!['titel']}“ wird endgültig gelöscht. Das kann nicht rückgängig gemacht werden.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = obj(await Api.i.post('admin/news-loeschen/${widget.news!['id']}'));
      if (!mounted) return;
      meldung(context, str(r['message']));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      meldung(context, e.message, fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final altesBild = widget.news?['bild'];
    Widget? vorschau;
    if (_bildPfad != null) {
      vorschau = const Row(children: [Icon(Icons.image, color: Pdl.gold), SizedBox(width: 8), Expanded(child: Text('Neues Bild ausgewählt'))]);
    } else if (altesBild != null && !_bildEntfernen) {
      vorschau = ClipRRect(borderRadius: BorderRadius.circular(10), child: AspectRatio(aspectRatio: 16 / 9, child: Image.network(str(altesBild), fit: BoxFit.cover)));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.news == null ? 'NEUER BEITRAG' : 'BEITRAG BEARBEITEN'),
        actions: [if (widget.news != null) IconButton(tooltip: 'Löschen', icon: const Icon(Icons.delete_outline), onPressed: _loeschen)],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ContentWidth(
          max: 760,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _titel, maxLength: 200, decoration: deko('Titel *')),
            const SizedBox(height: 8),
            TextField(controller: _kategorie, maxLength: 60, decoration: deko('Kategorie (optional)', hint: 'z. B. Spielbetrieb, Verein, Turnier')),
            const SizedBox(height: 8),
            TextField(controller: _teaser, maxLines: 2, maxLength: 400, decoration: deko('Kurztext (optional)', helper: 'Leer = Anfang des Textes')),
            const SizedBox(height: 8),
            TextField(
              controller: _inhalt,
              minLines: 8,
              maxLines: 20,
              decoration: deko('Text *', helper: 'Absätze durch Leerzeilen · ## Überschrift · - Liste · **fett** · [Text](URL)'),
            ),
            const SizedBox(height: 14),
            if (vorschau != null) ...[vorschau, const SizedBox(height: 8)],
            Wrap(spacing: 8, runSpacing: 8, children: [
              GoldButton(label: _bildPfad == null && altesBild == null ? 'Bild hinzufügen' : 'Bild ändern', icon: Icons.photo_library_outlined, ghost: true, onPressed: _bildWaehlen),
              if (_bildPfad != null || (altesBild != null && !_bildEntfernen))
                GoldButton(
                  label: 'Bild entfernen',
                  ghost: true,
                  onPressed: () => setState(() {
                    if (_bildPfad != null) {
                      _bildPfad = null;
                    } else {
                      _bildEntfernen = true;
                    }
                  }),
                ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _online,
              activeColor: Pdl.gold,
              title: const Text('Veröffentlichen'),
              subtitle: const Text('Beim ersten Veröffentlichen erhalten App-Nutzer mit News-Benachrichtigung eine Push-Meldung.', style: TextStyle(color: Pdl.muted)),
              onChanged: (v) => setState(() => _online = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _pin,
              activeColor: Pdl.gold,
              title: const Text('Oben anpinnen'),
              onChanged: (v) => setState(() => _pin = v),
            ),
            const SizedBox(height: 12),
            GoldButton(label: 'Speichern', icon: Icons.check, expand: true, busy: _busy, onPressed: _speichern),
          ]),
        ),
      ]),
    );
  }
}
