import 'package:flutter/material.dart';

import '../api.dart';
import '../push.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'mein_bereich.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _mail = TextEditingController();
  final _pw = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _zeigen = false;
  bool _busy = false;
  String? _fehler;

  @override
  void dispose() {
    _mail.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _fehler = null;
    });
    try {
      await session.anmelden(_mail.text, _pw.text);
      await Push.i.registrieren();
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MeinBereichScreen()));
    } on ApiException catch (e) {
      setState(() => _fehler = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LOGIN')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        ContentWidth(
          max: 480,
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: ClipOval(child: Image.asset('assets/img/logo.jpg', width: 140, height: 140))),
                const SizedBox(height: 18),
                const Eyebrow('Geschützter Bereich'),
                const SizedBox(height: 6),
                const GoldTitle('Willkommen zurück', size: 30),
                const SizedBox(height: 6),
                const Text('Für Kapitäne, Co-Kapitäne, Ligaleitung und Redaktion.', style: TextStyle(color: Pdl.text2)),
                const SizedBox(height: 20),
                if (_fehler != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Pdl.redTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: Pdl.redHi)),
                    child: Text(_fehler!, style: const TextStyle(color: Color(0xFFFFC2CB))),
                  ),
                TextFormField(
                  controller: _mail,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email, AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  decoration: deko('E-Mail-Adresse'),
                  validator: (v) => (v ?? '').contains('@') ? null : 'Bitte eine gültige E-Mail-Adresse eingeben.',
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _pw,
                  obscureText: !_zeigen,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _login(),
                  decoration: deko('Passwort',
                      suffix: IconButton(
                        icon: Icon(_zeigen ? Icons.visibility_off : Icons.visibility, color: Pdl.muted),
                        onPressed: () => setState(() => _zeigen = !_zeigen),
                      )),
                  validator: (v) => (v ?? '').isEmpty ? 'Bitte das Passwort eingeben.' : null,
                ),
                const SizedBox(height: 20),
                GoldButton(label: 'Anmelden', icon: Icons.login, expand: true, busy: _busy, onPressed: _login),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  TextButton(onPressed: () => oeffnen(context, '$apiBase/passwort-vergessen.php'), child: const Text('Passwort vergessen?')),
                  TextButton(onPressed: () => oeffnen(context, '$apiBase/registrieren.php'), child: const Text('Zugang beantragen →')),
                ]),
                const SizedBox(height: 6),
                const Text(
                  'Neue Kapitän-Zugänge werden über die Website beantragt und von der Ligaleitung freigeschaltet.',
                  style: TextStyle(color: Pdl.muted, fontSize: 12.5),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
