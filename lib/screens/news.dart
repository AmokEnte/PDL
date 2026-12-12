import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.n});
  final Json n;
  @override
  Widget build(BuildContext context) {
    final bild = n['bild']?.toString();
    return PdlCard(
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NewsDetailScreen(id: toInt(n['id'])))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: bild != null && bild.isNotEmpty
                ? Image.network(bild, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const _Platzhalter())
                : const _Platzhalter(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (n['angepinnt'] == true) const StatusBadge('Wichtig', color: Pdl.red),
              if (str(n['kategorie']).isNotEmpty) StatusBadge(str(n['kategorie'])),
              Text(datum(n['datum']), style: const TextStyle(color: Pdl.muted, fontSize: 12)),
            ]),
            const SizedBox(height: 6),
            Text(str(n['titel']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 4),
            Text(str(n['teaser']), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pdl.text2)),
          ]),
        ),
      ]),
    );
  }
}

class _Platzhalter extends StatelessWidget {
  const _Platzhalter();
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment(.4, -.4), radius: 1.1, colors: [Color(0x59C8152F), Color(0xFF0F0F12)]),
      ),
      alignment: Alignment.center,
      child: FractionallySizedBox(heightFactor: .62, child: ClipOval(child: Image.asset('assets/img/logo.jpg'))),
    );
  }
}

class NewsListScreen extends StatefulWidget {
  const NewsListScreen({super.key});
  @override
  State<NewsListScreen> createState() => _NewsListScreenState();
}

class _NewsListScreenState extends State<NewsListScreen> {
  final List<Json> _items = [];
  int _seite = 0;
  int _seiten = 1;
  bool _laedt = false;

  Future<List<Json>> _erste() async {
    _items.clear();
    _seite = 0;
    await _mehr();
    return _items;
  }

  Future<void> _mehr() async {
    if (_laedt) return;
    _laedt = true;
    try {
      final d = obj(await Api.i.get('news', {'seite': '${_seite + 1}'}));
      _seite = toInt(d['seite'], 1);
      _seiten = toInt(d['seiten'], 1);
      _items.addAll(objs(d['items']));
    } finally {
      _laedt = false;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NEWS')),
      body: DataView<List<Json>>(
        load: _erste,
        builder: (context, items, reload) => PageList(children: [
          if (items.isEmpty) const EmptyView('Noch keine Neuigkeiten veröffentlicht.'),
          ResponsiveGrid(minBreite: 340, children: [for (final n in items) NewsCard(n: n)]),
          if (_seite < _seiten) ...[
            const SizedBox(height: 16),
            Center(child: GoldButton(label: 'Weitere News laden', ghost: true, busy: _laedt, onPressed: _mehr)),
          ],
        ]),
      ),
    );
  }
}

class NewsDetailScreen extends StatelessWidget {
  const NewsDetailScreen({super.key, required this.id});
  final int id;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NEWS')),
      body: DataView<Json>(
        load: () async => obj(await Api.i.get('news/$id')),
        builder: (context, n, reload) {
          final bild = n['bild']?.toString();
          return PageList(children: [
            ContentWidth(
              max: 760,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Eyebrow('${datumLang(n['datum'])}${str(n['kategorie']).isNotEmpty ? ' · ${n['kategorie']}' : ''}'),
                const SizedBox(height: 8),
                GoldTitle(str(n['titel']), size: 30),
                if (str(n['teaser_roh']).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(str(n['teaser_roh']), style: const TextStyle(fontSize: 17, color: Pdl.text2, height: 1.4)),
                ],
                if (n['status'] != 'veroeffentlicht') const Padding(padding: EdgeInsets.only(top: 8), child: StatusBadge('Entwurf', color: Pdl.red)),
                if (bild != null && bild.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(bild, fit: BoxFit.cover)),
                ],
                const SizedBox(height: 16),
                FormatText(str(n['inhalt'])),
                const SizedBox(height: 18),
                Text([if (str(n['autor']).isNotEmpty) 'Von ${n['autor']}', datum(n['datum'])].join(' · '), style: const TextStyle(color: Pdl.muted, fontSize: 13)),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

/// Darstellung der News-Formatierung: Absätze, ## Überschrift, - Liste, **fett**, *kursiv*, [Text](URL)
class FormatText extends StatelessWidget {
  const FormatText(this.text, {super.key});
  final String text;

  List<InlineSpan> _inline(BuildContext context, String s) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*|\[([^\]]+)\]\(([^)\s]+)\)');
    var pos = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > pos) spans.add(TextSpan(text: s.substring(pos, m.start)));
      if (m.group(1) != null) {
        spans.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)));
      } else if (m.group(2) != null) {
        spans.add(TextSpan(text: m.group(2), style: const TextStyle(fontStyle: FontStyle.italic)));
      } else {
        var url = m.group(4)!;
        if (url.startsWith('/')) url = '$apiBase$url';
        spans.add(TextSpan(
          text: m.group(3),
          style: const TextStyle(color: Pdl.goldHi, decoration: TextDecoration.underline),
          recognizer: TapGestureRecognizer()..onTap = () => oeffnen(context, url),
        ));
      }
      pos = m.end;
    }
    if (pos < s.length) spans.add(TextSpan(text: s.substring(pos)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    const basis = TextStyle(fontSize: 16, height: 1.55, color: Pdl.text2);
    final bloecke = text.replaceAll('\r\n', '\n').trim().split(RegExp(r'\n{2,}'));
    final out = <Widget>[];
    for (final b in bloecke) {
      final zeilen = b.split('\n');
      if (b.startsWith('## ')) {
        out.add(Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(zeilen.first.substring(3), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
        ));
        final rest = zeilen.skip(1).join('\n').trim();
        if (rest.isNotEmpty) out.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: Text.rich(TextSpan(style: basis, children: _inline(context, rest)))));
      } else if (zeilen.every((z) => RegExp(r'^\s*[-•]\s+').hasMatch(z))) {
        for (final z in zeilen) {
          out.add(Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 7, right: 10), child: Icon(Icons.circle, size: 7, color: Pdl.red)),
              Expanded(child: Text.rich(TextSpan(style: basis, children: _inline(context, z.replaceFirst(RegExp(r'^\s*[-•]\s+'), ''))))),
            ]),
          ));
        }
        out.add(const SizedBox(height: 6));
      } else {
        out.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: Text.rich(TextSpan(style: basis, children: _inline(context, b)))));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: out);
  }
}
