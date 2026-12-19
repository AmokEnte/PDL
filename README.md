# Pfalz Dart Liga – App (Android · später iOS)

Native Flutter-App für Handy und Tablet. Sie greift über die neue Schnittstelle
`api/` direkt auf die Daten der Webseite zu – alles, was im Backend gepflegt wird,
erscheint sofort auch in der App.

**Für alle:** Start/News, Tabelle (je Liga), Spielplan, Spielberichte, Statistiken
(Average, 180er, High Finishes …), Mannschaften mit Kader, Locations mit Navigation,
Turniere & Ligen, Verein & Vorstand, Downloads. „Mein Team“ merken.

**Kapitän / Co-Kapitän (nach Anmeldung):** Ergebnis erfassen (Aufstellung, 16 Einzel in
4 Blöcken, 4 Doppel mit Doppel-Regel, Statistik), Spielerstamm pflegen, Spielverlegung
beantragen bzw. zurückziehen.

**Ligaleitung / Admin:** Ergebnisse freigeben und korrigieren, Verlegungen genehmigen oder
ablehnen, Zugangsanfragen freischalten, News schreiben (mit Foto aus der Galerie).

**Neu in 1.1.0 (braucht die Website ab SpielZentrale 1.15.1):**
- **Training** (Mein Bereich, für Kapitäne und Ligaleitung): Trainingsabende anlegen – einmalig, wöchentlich oder alle
  zwei Wochen –, Zu-/Absagen und Anwesenheit pflegen, absagen oder löschen, Link für die Spieler öffnen/kopieren/erneuern,
  Bestenlisten und Fortschritt je Spieler mit Verlaufsdiagramm.
- **Scoring am Board**: in der Ergebniserfassung oben rechts (QR-Symbol) – Link für die Schreiber und für die Anzeige am
  Board öffnen, kopieren oder erneuern.
- **Pokal**: Runden, Spiele, Freilose und Pokalsieger (Mehr → Pokal).

**Push-Benachrichtigungen (optional):** neue News, Ergebnisse (alle oder nur „mein Team“),
Verlegungen; die Ligaleitung zusätzlich bei neuen Zugangs- und Verlegungsanfragen.

Phone: untere Navigationsleiste. Tablet (ab ca. 7 Zoll): seitliche Navigation und mehrspaltige Ansichten.

---

## 1. Webseite vorbereiten (einmalig)

1. Die Dateien aus `Update_App_Schnittstelle.zip` per FTP auf den Server laden
   (Ordner zusammenführen, **nicht** ersetzen – `uploads/` und `config.php` bleiben).
2. In phpMyAdmin `sql/update_2026-12_app.sql` importieren (legt `pdl_api_tokens` und
   `pdl_push_geraete` an).
3. Test im Browser: `https://pfalz-dart-liga.de/api/?r=info` muss `{"ok":true,…}` zeigen.

## 2. APK bauen – ohne eigene Software (GitHub)

1. Kostenloses Konto auf github.com anlegen → **New repository** (privat genügt).
2. Den Inhalt dieses Ordners hochladen (auch den versteckten Ordner `.github`).
   Am einfachsten mit *GitHub Desktop* oder per „Add file → Upload files“.
3. Optional unter **Settings → Secrets and variables → Actions** anlegen:
   | Secret | Inhalt |
   |---|---|
   | `API_BASE` | Adresse der Webseite, Standard `https://pfalz-dart-liga.de` |
   | `FB_API_KEY`, `FB_APP_ID`, `FB_SENDER_ID`, `FB_PROJECT_ID` | nur für Push, siehe Abschnitt 4 |
4. **Actions → Android-App bauen → Run workflow.** Nach ca. 10 Minuten liegt unter dem Lauf
   das Paket **Pfalz-Dart-Liga-Android** mit
   - `Pfalz-Dart-Liga.apk` – direkt auf Android-Geräten installierbar
     (beim Öffnen „Installation aus unbekannten Quellen“ erlauben),
   - `Pfalz-Dart-Liga.aab` – für den Google Play Store.

## 3. Lokal bauen (alternativ)

Voraussetzung: Flutter SDK (stable) und Android Studio.

```bash
bash tool/setup_android.sh          # einmalig: erzeugt android/ und ios/
flutter run                          # auf angeschlossenem Handy/Emulator testen
flutter build apk --release --dart-define=API_BASE=https://pfalz-dart-liga.de
```

Zum Testen gegen eine Testinstallation einfach `API_BASE` anpassen.

## 4. Push-Benachrichtigungen einrichten (optional, kostenlos)

1. console.firebase.google.com → Projekt „Pfalz Dart Liga“ anlegen (Analytics nicht nötig).
2. **Android-App hinzufügen**, Paketname `de.pfalzdartliga.pfalz_dart_liga`.
   Die angebotene `google-services.json` wird **nicht** benötigt – daraus nur die Werte notieren:
   - `FB_API_KEY` = `current_key` · `FB_APP_ID` = `mobilesdk_app_id`
   - `FB_SENDER_ID` = `project_number` · `FB_PROJECT_ID` = `project_id`

   und als GitHub-Secrets eintragen (bzw. lokal per `--dart-define=…` übergeben).
3. **Server:** Projekteinstellungen → Dienstkonten → „Neuen privaten Schlüssel generieren“.
   Die JSON-Datei als `inc/firebase-dienstkonto.json` hochladen (der Ordner `inc/` ist
   per `.htaccess` gesperrt) und in `config.php` eintragen:
   ```php
   const FCM_SERVICE_ACCOUNT = 'inc/firebase-dienstkonto.json';
   ```
   Ohne diesen Eintrag funktioniert alles wie bisher, nur ohne Push.
4. APK neu bauen. In der App unter **Mehr → Einstellungen** lassen sich die Themen wählen.

## 5. Google Play Store (später)

- Einmalig ein Google-Play-Entwicklerkonto (25 $) anlegen. Als Verein ist ein
  Organisationskonto mit D-U-N-S-Nummer sinnvoll.
- Signaturschlüssel erzeugen:
  `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
  **Datei und Passwörter gut aufheben** – ohne sie sind keine Updates möglich.
- Als GitHub-Secrets hinterlegen: `ANDROID_KEYSTORE_BASE64` (`base64 -w0 upload-keystore.jks`),
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` (`upload`), `ANDROID_KEY_PASSWORD`.
  Danach ist die erzeugte `.aab` signiert und kann hochgeladen werden.
- Für jedes Update in `pubspec.yaml` die Version erhöhen, z. B. `1.0.1+2`.
- Datenschutzerklärung der Webseite um die App ergänzen (Anmeldung, Push-Token).

## 6. iOS (später)

Der Code ist bereits iOS-fähig. Benötigt werden ein Mac mit Xcode und ein Apple-Developer-Konto
(99 $/Jahr). Dann: `bash tool/setup_android.sh` (erzeugt auch `ios/`), in Xcode Signing einrichten,
für Push in Firebase eine iOS-App anlegen und den APNs-Schlüssel hinterlegen, `flutter build ipa`.

## Projektaufbau

```
lib/main.dart            App-Start, Navigation (Phone/Tablet), Push-Ziele
lib/api.dart             Schnittstelle, Anmeldung (Token), Einstellungen
lib/push.dart            Firebase Cloud Messaging
lib/theme.dart           Farben & Schrift (Schwarz · Gold · Rot, Anton)
lib/widgets.dart         gemeinsame Bausteine
lib/screens/…            alle Seiten
tool/setup_android.sh    erzeugt und konfiguriert das Android-Projekt
.github/workflows/       automatischer Build auf GitHub
```

Schriftart Anton: SIL Open Font License (`assets/fonts/OFL-Anton.txt`).
