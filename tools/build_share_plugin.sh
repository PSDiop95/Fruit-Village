#!/usr/bin/env bash
# Compile addons/fruit_share/bin/FruitShare.aar (Windows, Git Bash).
# À relancer seulement si addons/fruit_share/android change.
# Rien n'est téléchargé : android.jar du SDK, godot-lib du modèle Gradle et
# androidx.core du cache Gradle (présents après un premier build Android).
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/android_common.sh
SRC=addons/fruit_share/android
OUT=addons/fruit_share/bin/FruitShare.aar
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT
ANDROID_JAR="$(ls -d "$ANDROID_TOOLS"/sdk/platforms/android-*/android.jar | sort -V | tail -1)"
CORE="$(ls "$HOME"/.gradle/caches/modules-2/files-2.1/androidx.core/core/*/*/core-*.aar | sort -V | tail -1)"
unzip -oq android/build/libs/release/godot-lib.template_release.aar classes.jar -d "$W/godot"
unzip -oq "$CORE" classes.jar -d "$W/core"
mkdir -p "$W/classes" "$W/aar"
BIN="$(dirname "$JAVA")"
CP="$(cygpath -w "$ANDROID_JAR");$(cygpath -w "$W/godot/classes.jar");$(cygpath -w "$W/core/classes.jar")"
"$BIN/javac" -encoding UTF-8 -source 11 -target 11 -Xlint:-options -proc:none \
	-cp "$CP" -d "$(cygpath -w "$W/classes")" $SRC/src/com/fruitvillage/share/*.java
"$BIN/jar" --create --file "$(cygpath -w "$W/aar/classes.jar")" --date=2026-01-01T00:00:00Z -C "$(cygpath -w "$W/classes")" .
cp $SRC/AndroidManifest.xml "$W/aar/"
: > "$W/aar/R.txt"
"$BIN/jar" --create --no-manifest --file "$(cygpath -w "$W/out.aar")" --date=2026-01-01T00:00:00Z -C "$(cygpath -w "$W/aar")" .
mkdir -p "$(dirname "$OUT")"
cp "$W/out.aar" "$OUT"
ls -l "$OUT"
