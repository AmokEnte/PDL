#!/usr/bin/env bash
# Erzeugt die nativen Projektordner (android/, ios/) und passt sie für die
# Pfalz Dart Liga an. Einmal im App-Ordner ausführen:   bash tool/setup_android.sh
# Wird auch von der GitHub-Action automatisch aufgerufen.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d android ]; then
  flutter create --org de.pfalzdartliga --project-name pfalz_dart_liga --platforms android,ios . >/dev/null
  rm -rf test   # Beispieltest der Vorlage passt nicht zur App
fi

MANIFEST=android/app/src/main/AndroidManifest.xml

python3 - "$MANIFEST" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
# Internet-Zugriff (fehlt in der Release-Vorlage)
if 'android.permission.INTERNET' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
if 'android.permission.POST_NOTIFICATIONS' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application', 1)
# App-Name
s = re.sub(r'android:label="[^"]*"', 'android:label="Pfalz Dart Liga"', s, count=1)
# Benachrichtigungs-Icon + Farbe für Firebase
if 'default_notification_icon' not in s:
    meta = ('\n        <meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_notification"/>'
            '\n        <meta-data android:name="com.google.firebase.messaging.default_notification_color" android:resource="@color/pdl_gold"/>'
            '\n        <meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="pdl_allgemein"/>')
    s = re.sub(r'(<application[^>]*>)', r'\1' + meta, s, count=1)
# Links (https, Mail, Telefon, Karten) öffnen dürfen – nötig ab Android 11
if '<queries>' in s and 'android.intent.action.VIEW' not in s.split('<queries>')[1]:
    s = s.replace('<queries>', '<queries>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>'
                  '\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="webcal"/></intent>'
                  '\n        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="mailto"/></intent>'
                  '\n        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>', 1)
elif '<queries>' not in s:
    s = s.replace('</manifest>', '    <queries>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>'
                  '\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="webcal"/></intent>'
                  '\n        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="mailto"/></intent>'
                  '\n        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>\n    </queries>\n</manifest>')
open(p, 'w', encoding='utf-8').write(s)
PY

# Benachrichtigungs-Icon und Farbe
mkdir -p android/app/src/main/res/drawable android/app/src/main/res/values
cp assets/img/notification_icon.png android/app/src/main/res/drawable/ic_notification.png
cat > android/app/src/main/res/values/pdl_colors.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="pdl_gold">#D6A940</color>
</resources>
XML

# minSdk 23 (Firebase) und optionale Release-Signatur über android/key.properties
python3 - <<'PY'
import os, re
for p in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if not os.path.exists(p):
        continue
    s = open(p, encoding='utf-8').read()
    kts = p.endswith('.kts')
    s = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23', s)
    s = re.sub(r'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion 23', s)
    if kts and 'key.properties' not in s:
        # Imports ganz oben, Variablen erst nach dem plugins-Block (Gradle-Regel)
        s = 'import java.util.Properties\nimport java.io.FileInputStream\n\n' + s
        lade = ('val keystoreProperties = Properties()\n'
                'val keystorePropertiesFile = rootProject.file("key.properties")\n'
                'if (keystorePropertiesFile.exists()) {\n    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n}\n\n')
        s = s.replace('\nandroid {', '\n' + lade + 'android {', 1)
        s = s.replace('    buildTypes {',
            '    signingConfigs {\n'
            '        if (keystorePropertiesFile.exists()) {\n'
            '            create("release") {\n'
            '                keyAlias = keystoreProperties["keyAlias"] as String\n'
            '                keyPassword = keystoreProperties["keyPassword"] as String\n'
            '                storeFile = file(keystoreProperties["storeFile"] as String)\n'
            '                storePassword = keystoreProperties["storePassword"] as String\n'
            '            }\n'
            '        }\n'
            '    }\n\n    buildTypes {', 1)
        s = s.replace('signingConfig = signingConfigs.getByName("debug")',
            'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
    open(p, 'w', encoding='utf-8').write(s)
PY

# Lint-Prüfung der Plugins beim Release-Build abschalten (Lint-Absturz in image_picker)
python3 - <<'PY'
import os
for p, block in (('android/build.gradle.kts',
                  '\n// PDL: Lint-Prüfung der Plugins im Release-Build überspringen\nsubprojects {\n    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }\n}\n'),
                 ('android/build.gradle',
                  '\n// PDL: Lint-Prüfung der Plugins im Release-Build überspringen\nsubprojects {\n    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }\n}\n')):
    if os.path.exists(p):
        s = open(p, encoding='utf-8').read()
        if 'PDL: Lint' not in s:
            open(p, 'a', encoding='utf-8').write(block)
PY

# Plugins mit veraltetem compileSdk (z. B. file_picker: android-34) auf mind. 36 anheben.
# Der Block muss VOR "evaluationDependsOn" stehen, sonst darf Gradle afterEvaluate nicht mehr setzen.
python3 - <<'PY'
import os
kts = ('\n// PDL: compileSdk der Plugins auf mindestens 36 anheben\n'
       'subprojects {\n'
       '    val pdlSdk: Project.() -> Unit = {\n'
       '        val ext = extensions.findByName("android")\n'
       '        if (name != "app" && ext != null) {\n'
       '            val lesen = ext.javaClass.methods.firstOrNull { it.name == "getCompileSdk" && it.parameterCount == 0 }\n'
       '            val setzen = ext.javaClass.methods.firstOrNull { it.name == "setCompileSdk" && it.parameterCount == 1 }\n'
       '            val aktuell = (lesen?.invoke(ext) as? Int) ?: 0\n'
       '            if (aktuell < 36) setzen?.invoke(ext, 36)\n'
       '        }\n'
       '    }\n'
       '    if (state.executed) pdlSdk() else afterEvaluate { pdlSdk() }\n'
       '}\n\n')
groovy = ('\n// PDL: compileSdk der Plugins auf mindestens 36 anheben\n'
          'subprojects { sp ->\n'
          '    def pdlSdk = {\n'
          '        if (sp.name != "app" && sp.extensions.findByName("android") != null) {\n'
          '            def v = (sp.android.compileSdkVersion ?: "android-0").replace("android-", "").tokenize(".")[0]\n'
          '            if ((v.isInteger() ? v.toInteger() : 0) < 36) sp.android.compileSdkVersion 36\n'
          '        }\n'
          '    }\n'
          '    if (sp.state.executed) pdlSdk() else sp.afterEvaluate { pdlSdk() }\n'
          '}\n\n')
for p, block in (('android/build.gradle.kts', kts), ('android/build.gradle', groovy)):
    if not os.path.exists(p):
        continue
    s = open(p, encoding='utf-8').read()
    if 'PDL: compileSdk' in s:
        continue
    i = s.find('subprojects')
    s = s[:i] + block.lstrip('\n') + s[i:] if i >= 0 else s + block
    open(p, 'w', encoding='utf-8').write(s)
PY

flutter pub get
dart run flutter_launcher_icons
echo "Fertig: android/ ist vorbereitet. APK bauen mit:  flutter build apk --release"
