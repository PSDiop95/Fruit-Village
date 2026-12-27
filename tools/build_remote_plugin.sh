#!/usr/bin/env bash
# Compile addons/fruit_remote/bin/FruitRemote.aar (Windows, Git Bash).
# À relancer seulement si addons/fruit_remote/android change.
# Rien n'est téléchargé : android.jar du SDK, godot-lib du modèle Gradle et
# Firebase Remote Config et play-services-tasks du cache Gradle (présents après
# un premier build Android avec le module activé).
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/android_common.sh
SRC=addons/fruit_remote/android
OUT=addons/fruit_remote/bin/FruitRemote.aar
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT
ANDROID_JAR="$(ls -d "$ANDROID_TOOLS"/sdk/platforms/android-*/android.jar | sort -V | tail -1)"
CACHE="$HOME/.gradle/caches/modules-2/files-2.1"
# STUBS : dossier de classes d'essai, pour vérifier le code sans le vrai SDK
# (dans ce cas, aucun AAR n'est écrit).
if [ -n "${STUBS:-}" ]; then
	FIREBASE_CP="$(cygpath -w "$STUBS")"
else
	# CONFIG_AAR : autre emplacement du SDK (premier passage, cache encore vide).
	CONFIG="${CONFIG_AAR:-$(ls "$CACHE"/com.google.firebase/firebase-config/*/*/firebase-config-*.aar 2>/dev/null | sort -V | tail -1 || true)}"
	[ -n "$CONFIG" ] || { echo "firebase-config absent du cache Gradle : lancer d'abord tools/build_android.sh admob"; exit 1; }
	unzip -oq "$CONFIG" classes.jar -d "$W/config"
	FIREBASE_CP="$(cygpath -w "$W/config/classes.jar")"
fi
TASKS="$(ls "$CACHE"/com.google.android.gms/play-services-tasks/*/*/play-services-tasks-*.aar | sort -V | tail -1)"
unzip -oq android/build/libs/release/godot-lib.template_release.aar classes.jar -d "$W/godot"
unzip -oq "$TASKS" classes.jar -d "$W/tasks"
mkdir -p "$W/classes" "$W/aar"
BIN="$(dirname "$JAVA")"
CP="$(cygpath -w "$ANDROID_JAR");$(cygpath -w "$W/godot/classes.jar");$(cygpath -w "$W/tasks/classes.jar");$FIREBASE_CP"
"$BIN/javac" -encoding UTF-8 -source 11 -target 11 -Xlint:-options -proc:none \
	-cp "$CP" -d "$(cygpath -w "$W/classes")" $SRC/src/com/fruitvillage/remote/*.java
[ -z "${STUBS:-}" ] || { echo "Compilation d'essai : OK"; exit 0; }
"$BIN/jar" --create --file "$(cygpath -w "$W/aar/classes.jar")" --date=2026-01-01T00:00:00Z -C "$(cygpath -w "$W/classes")" .
cp $SRC/AndroidManifest.xml "$W/aar/"
: > "$W/aar/R.txt"
"$BIN/jar" --create --no-manifest --file "$(cygpath -w "$W/out.aar")" --date=2026-01-01T00:00:00Z -C "$(cygpath -w "$W/aar")" .
mkdir -p "$(dirname "$OUT")"
cp "$W/out.aar" "$OUT"
ls -l "$OUT"
