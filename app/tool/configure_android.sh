#!/usr/bin/env bash
# Applies HopHop settings to the generated Android project. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.."
M=android/app/src/main/AndroidManifest.xml
# flutter create adds a sample test that does not fit this app
rm -f test/widget_test.dart
sed -i 's#android:label="[^"]*"#android:label="HopHop"#' "$M"
for perm in INTERNET ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION; do
  grep -q "android.permission.$perm\"" "$M" || sed -i "s#<application#<uses-permission android:name=\"android.permission.$perm\"/>\n    <application#" "$M"
done
# Apps that links open: web/WhatsApp, phone dialer (112, call driver), SMS (SOS)
if ! grep -q 'android:scheme="tel"' "$M"; then
  Q='        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>\n        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent>\n        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="sms"/></intent>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="sms"/></intent>'
  if grep -q '</queries>' "$M"; then
    sed -i "s#</queries>#$Q\n    </queries>#" "$M"
  else
    sed -i "s#</manifest>#    <queries>\n$Q\n    </queries>\n</manifest>#" "$M"
  fi
fi
GP=android/gradle.properties
if [ -f "$GP" ]; then
  sed -i 's/^org.gradle.jvmargs=.*/org.gradle.jvmargs=-Xmx4G -XX:MaxMetaspaceSize=1G -XX:+HeapDumpOnOutOfMemoryError/' "$GP"
  grep -q '^kotlin.daemon.jvmargs' "$GP" || echo 'kotlin.daemon.jvmargs=-Xmx2G' >> "$GP"
fi
# Skip Android lint during release builds (lint crashes on some plugin sources)
for BG in android/build.gradle.kts android/build.gradle; do
  if [ -f "$BG" ] && ! grep -q 'lintVital' "$BG"; then
    printf '\nsubprojects {\n    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }\n}\n' >> "$BG"
  fi
done
# App icon (logo: rider + passenger dots)
for d in mdpi hdpi xhdpi xxhdpi xxxhdpi; do
  cp "assets/icon/mipmap-$d.png" "android/app/src/main/res/mipmap-$d/ic_launcher.png"
done
# Green launch background, same as the animated splash
for f in android/app/src/main/res/drawable/launch_background.xml android/app/src/main/res/drawable-v21/launch_background.xml; do
  if [ -f "$f" ]; then
    cat > "$f" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item><color android:color="#087A55"/></item>
</layer-list>
XML
  fi
done
grep -n 'android:label\|permission\|scheme' "$M"
