import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';
import 'util.dart';

/// Lädt Daten, zeigt Ladeanzeige/Fehler mit „Erneut versuchen“ und unterstützt Pull-to-Refresh.
class DataView<T> extends StatefulWidget {
  const DataView({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<DataView<T>> createState() => DataViewState<T>();
}

class DataViewState<T> extends State<DataView<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
      if (_data != null) meldung(context, e.toString(), fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Pdl.gold));
    if (_data == null) {
      return ErrorView(message: _error?.toString() ?? 'Unbekannter Fehler', onRetry: reload);
    }
    return RefreshIndicator(color: Pdl.gold, backgroundColor: Pdl.panel2, onRefresh: reload, child: widget.builder(context, _data as T, reload));
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.wifi_off_rounded, color: Pdl.red, size: 44),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Pdl.text2)),
          const SizedBox(height: 18),
          GoldButton(label: 'Erneut versuchen', icon: Icons.refresh, onPressed: onRetry),
        ]),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.text, {super.key, this.icon = Icons.sports_score});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(border: Border.all(color: Pdl.line2), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        Icon(icon, color: Pdl.red, size: 30),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Pdl.muted)),
      ]),
    );
  }
}

/// Begrenzt die Inhaltsbreite auf Tablets.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.max = 1040});
  final Widget child;
  final double max;
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: max), child: child));
}

/// Standard-Liste mit Abstand und Breitenbegrenzung (für Pull-to-Refresh immer scrollbar).
class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 32)});
  final List<Widget> children;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: padding,
      children: [ContentWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
    );
  }
}

class PdlCard extends StatelessWidget {
  const PdlCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.margin = const EdgeInsets.only(bottom: 12), this.color});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: margin,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: color == null ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Pdl.panel2, Pdl.panel]) : null,
            color: color,
            borderRadius: radius,
            border: Border.all(color: Pdl.line),
          ),
          child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.eyebrow, this.action, this.onAction});
  final String title;
  final String? eyebrow;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (eyebrow != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Eyebrow(eyebrow!)),
            GoldTitle(title, size: 26),
          ]),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text('$action →', style: const TextStyle(color: Pdl.goldHi, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

class BlockTitle extends StatelessWidget {
  const BlockTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Row(children: [
        Text(text.toUpperCase(), style: const TextStyle(fontFamily: 'Anton', fontSize: 17, letterSpacing: .8, color: Pdl.goldHi)),
        const SizedBox(width: 10),
        Expanded(child: Container(height: 1, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Pdl.lineGold, Colors.transparent])))),
      ]),
    );
  }
}

class TeamBadge extends StatelessWidget {
  const TeamBadge({super.key, required this.name, this.kurz, this.size = 36});
  final String name;
  final String? kurz;
  final double size;
  @override
  Widget build(BuildContext context) {
    final label = (kurz != null && kurz!.trim().isNotEmpty ? kurz! : initialen(name));
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(gradient: Pdl.goldButton, borderRadius: BorderRadius.circular(size * .27)),
      child: Text(label.length > 3 ? label.substring(0, 3) : label,
          style: TextStyle(fontFamily: 'Anton', fontSize: size * .38, color: const Color(0xFF1A1205))),
    );
  }
}

/// Pulsierendes „LIVE“-Abzeichen.
class LiveBadge extends StatefulWidget {
  const LiveBadge({super.key, this.text = 'LIVE'});
  final String text;
  @override
  State<LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<LiveBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: const Color(0x33C8152F), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xB3E8304A))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        FadeTransition(
          opacity: Tween<double>(begin: .35, end: 1).animate(_a),
          child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFFF3B55), shape: BoxShape.circle)),
        ),
        const SizedBox(width: 6),
        Text(widget.text, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
      ]),
    );
  }
}

class ScoreChip extends StatelessWidget {
  const ScoreChip({super.key, this.heim, this.gast, this.big = false, this.live = false});
  final int? heim;
  final int? gast;
  final bool big;
  final bool live;
  @override
  Widget build(BuildContext context) {
    final offen = heim == null || gast == null;
    final st = TextStyle(fontFamily: 'Anton', fontSize: big ? 44 : 20, color: offen ? Pdl.muted : (live ? Colors.white : Pdl.goldHi), height: 1.1);
    return Container(
      constraints: BoxConstraints(minWidth: big ? 0 : 74),
      padding: EdgeInsets.symmetric(horizontal: big ? 22 : 10, vertical: big ? 8 : 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C0E),
        borderRadius: BorderRadius.circular(big ? 18 : 10),
        border: Border.all(color: live ? const Color(0xC0E8304A) : Pdl.lineGold),
        boxShadow: live ? const [BoxShadow(color: Color(0x40C8152F), blurRadius: 18)] : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(offen ? '–' : '$heim', style: st),
        Text(' : ', style: st.copyWith(color: Pdl.muted)),
        Text(offen ? '–' : '$gast', style: st),
      ]),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.text, {super.key, this.color = Pdl.gold});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: color.withAlpha(36), borderRadius: BorderRadius.circular(99), border: Border.all(color: color.withAlpha(110))),
      child: Text(text, style: TextStyle(color: Color.lerp(color, Colors.white, .35), fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

Widget? begegnungStatus(Json b) {
  final s = str(b['status']);
  final e = str(b['ergebnis_status']);
  if (s == 'abgesagt') return const StatusBadge('abgesagt', color: Pdl.red);
  if (s == 'kampflos') return const StatusBadge('kampflos', color: Pdl.red);
  if (e == 'live') return b['live'] == true ? const LiveBadge() : const StatusBadge('Live unterbrochen', color: Pdl.muted);
  if (e == 'gemeldet') return const StatusBadge('Bestätigung ausstehend', color: Pdl.muted);
  if (s == 'verlegt') return const StatusBadge('verlegt');
  return null;
}

/// Eine Begegnung als Zeile (Termin, Heim, Ergebnis, Gast).
class MatchTile extends StatelessWidget {
  const MatchTile({super.key, required this.b, this.onTap, this.zeigeLiga = false, this.trailing});
  final Json b;
  final VoidCallback? onTap;
  final bool zeigeLiga;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final heim = obj(b['heim']);
    final gast = obj(b['gast']);
    final sh = intOrNull(b['spiele_heim']);
    final sg = intOrNull(b['spiele_gast']);
    final status = begegnungStatus(b);
    final meinTeam = session.meinTeamId;
    final mein = meinTeam != null && (heim['id'] == meinTeam || gast['id'] == meinTeam);
    Widget team(Json t, bool links, bool sieg) => Expanded(
          child: Column(children: [
            TeamBadge(name: str(t['name']), kurz: t['kurz']?.toString(), size: 34),
            const SizedBox(height: 6),
            Text(str(t['name']),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: sieg ? Pdl.goldHi : Pdl.text)),
          ]),
        );
    return PdlCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      color: mein ? const Color(0xFF1E1A10) : null,
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(terminText(b['termin']), style: const TextStyle(fontSize: 12.5, color: Pdl.text2, fontWeight: FontWeight.w600))),
          if (zeigeLiga) Text(str(b['liga']), style: const TextStyle(fontSize: 12, color: Pdl.muted)),
          if (trailing != null) trailing!,
        ]),
        const Divider(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          team(heim, true, sh != null && sg != null && sh > sg),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: ScoreChip(heim: sh, gast: sg, live: str(b['ergebnis_status']) == 'live')),
          team(gast, false, sh != null && sg != null && sg > sh),
        ]),
        if (str(b['ort']).isNotEmpty || status != null) ...[
          const SizedBox(height: 8),
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 4, children: [
            if (str(b['ort']).isNotEmpty)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.place_outlined, size: 14, color: Pdl.muted),
                const SizedBox(width: 3),
                Text(str(b['ort']), style: const TextStyle(fontSize: 12, color: Pdl.muted)),
              ]),
            if (status != null) status,
          ]),
        ],
      ]),
    );
  }
}

class GoldButton extends StatelessWidget {
  const GoldButton({super.key, required this.label, this.onPressed, this.icon, this.red = false, this.ghost = false, this.expand = false, this.busy = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool red;
  final bool ghost;
  final bool expand;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final fg = ghost ? Pdl.goldHi : (red ? Colors.white : const Color(0xFF1A1205));
    final radius = BorderRadius.circular(99);
    final enabled = onPressed != null && !busy;
    final child = Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (busy)
        SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
      else if (icon != null)
        Icon(icon, size: 18, color: fg),
      if (busy || icon != null) const SizedBox(width: 8),
      Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 14.5))),
    ]);
    return Opacity(
      opacity: enabled ? 1 : .55,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: ghost ? null : (red ? Pdl.redGradient : Pdl.goldButton),
            color: ghost ? Pdl.goldTint : null,
            borderRadius: radius,
            border: Border.all(color: ghost ? Pdl.lineGold : (red ? Pdl.redHi : const Color(0xFFF5D98A))),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? onPressed : null,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12), child: child),
          ),
        ),
      ),
    );
  }
}

/// Einheitliche Eingabefeld-Dekoration.
InputDecoration deko(String label, {String? hint, Widget? suffix, String? helper}) => InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      helperMaxLines: 3,
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFF0E0E10),
      labelStyle: const TextStyle(color: Pdl.text2),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Pdl.line2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Pdl.line2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Pdl.gold, width: 1.6)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );

/// Kennzahl-Kachel (z. B. Dashboard, Statistik)
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.label, required this.value, this.onTap, this.warn = false, this.sub});
  final String label;
  final String value;
  final String? sub;
  final VoidCallback? onTap;
  final bool warn;
  @override
  Widget build(BuildContext context) {
    return PdlCard(
      onTap: onTap,
      margin: EdgeInsets.zero,
      color: warn ? const Color(0xFF2A1216) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.4, color: Pdl.muted)),
        const SizedBox(height: 4),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Anton', fontSize: 30, color: warn ? const Color(0xFFFF8B9B) : Pdl.goldHi)),
        if (sub != null) Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Pdl.muted)),
      ]),
    );
  }
}

/// Raster mit responsiver Spaltenzahl.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, this.minBreite = 300, this.abstand = 12});
  final List<Widget> children;
  final double minBreite;
  final double abstand;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final n = (c.maxWidth / minBreite).floor().clamp(1, 4).toInt();
      final w = (c.maxWidth - abstand * (n - 1)) / n;
      return Wrap(spacing: abstand, runSpacing: abstand, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
    });
  }
}

/// Auswahl der Liga (Ligen der aktuellen Saison) als Chips.
class LigaChips extends StatelessWidget {
  const LigaChips({super.key, required this.ligen, required this.aktiv, required this.onChanged});
  final List<Json> ligen;
  final int? aktiv;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    if (ligen.length < 2) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final l in ligen)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(str(l['name'])),
              selected: toInt(l['id']) == aktiv,
              onSelected: (_) => onChanged(toInt(l['id'])),
              selectedColor: Pdl.gold,
              backgroundColor: Pdl.panel,
              labelStyle: TextStyle(color: toInt(l['id']) == aktiv ? const Color(0xFF1A1205) : Pdl.text2, fontWeight: FontWeight.w700),
              side: const BorderSide(color: Pdl.line2),
              showCheckmark: false,
            ),
          ),
      ]),
    );
  }
}
