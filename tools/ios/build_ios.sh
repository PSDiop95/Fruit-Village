#!/usr/bin/env bash
# Build iOS de Fruit Village — macOS + Xcode 26 (GitHub Actions « macos-26 »
# ou un Mac). Voir docs/IOS_RELEASE.md.
#
#   tools/ios/build_ios.sh check    projet Xcode exporté en DEBUG (identifiants
#                                   de test) + compilation sans signature.
#                                   Aucun secret requis.
#   tools/ios/build_ios.sh upload   tests GUT -> export RELEASE -> archive signée
#                                   (signature automatique via la clé API App
#                                   Store Connect) -> envoi sur TestFlight.
#
# Variables (mode upload) :
#   APPLE_TEAM_ID        identifiant d'équipe Apple (10 caractères)
#   ASC_KEY_ID           ID de la clé API App Store Connect
#   ASC_ISSUER_ID        Issuer ID de la clé
#   ASC_KEY_PATH         chemin du fichier AuthKey_<ID>.p8
#   BUILD_NUMBER         numéro de build (CFBundleVersion), croissant
#   ads_ids.cfg (section [ios]) présent à la racine du projet.
# Firebase (Core, Analytics, Messaging) : le plugin godotx livre un SDK non
# signé, qu'Apple refuse (ITMS-91065). tools/ios/firebase_ios.py le remplace
# par le Firebase.zip officiel de la même version (signé par Google) et le lie
# en statique ; la signature Google est vérifiée avant l'export.
set -euo pipefail
cd "$(dirname "$0")/../.."
MODE="${1:-check}"
GODOT_VERSION="4.7.2"
WORK="${RUNNER_TEMP:-/tmp}/fv-ios"
PRESET="iOS Release"
OUT_DIR="build/ios"
PROJECT="$OUT_DIR/FruitVillage.xcodeproj"

# Binaires tiers épinglés (sources officielles, empreintes vérifiées).
GODOT_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}-stable"
GODOT_ZIP="Godot_v${GODOT_VERSION}-stable_macos.universal.zip"
GODOT_ZIP_SHA512="38aa16e5bba2083941fc5b3e54be0089bd4cc35e32415f5b9fd9a8a6a7b9818255d44532ea8ef94b5aef56c4b407c2d634fa4f657e4ebe681ebbf59b7bac69ca"
TEMPLATES_TPZ="Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
TEMPLATES_SHA512="ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079"
ADMOB_URL="https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/ios-template-v${GODOT_VERSION}.zip"
ADMOB_SHA256="6e7f1c807761f9c0ad45d335ac4c74acd4bba7a31f9e1c7cd16a5220010cce71"
FIREBASE_URL="https://github.com/godot-x/firebase/releases/download/3.1.0/godotx_firebase.zip"
FIREBASE_SHA256="da7273def2ff744efacaab70e2ad863d65a4225ec401f5335de40a19df8170c1"
# SDK iOS officiel, même version que celle du plugin godotx 3.1.0.
FIREBASE_SDK_URL="https://github.com/firebase/firebase-ios-sdk/releases/download/12.16.0/Firebase.zip"
FIREBASE_SDK_SHA256="f4c409ce42aa5c0506f12842bf524ce23ea1a2a6705bfdbc4b16e9e0845c13ba"

# Achats intégrés (StoreKit 2, V2-3). 0.4.0 = Godot 4.7 ; 0.5.0 exige Godot 4.8.
IAP_URL="https://github.com/hrk4649/godot_ios_plugin_iap/releases/download/0.4.0/ios-in-app-purchase-v0.4.0.zip"
IAP_SHA256="578800e79f2bcd8719eb00e4f80d036960518ec1b113c7b47626f95a8aeda87a"

die() { echo "ERREUR : $*" >&2; exit 1; }
# Firebase lié en statique : aucun framework Firebase / Google copié dans
# l'app (ils y seraient re-signés par nous : refus ITMS-91065), mais leurs
# manifestes de confidentialité présents (ITMS-91061) et le droit push.
check_app() {
	local app="$1"
	[ -d "$app" ] || die "app introuvable : $app"
	if ls "$app/Frameworks" 2>/dev/null | grep -qE "^(Firebase|GoogleUtilities|GoogleAppMeasurement|GoogleDataTransport|nanopb|FBLPromises|GoogleAdsOnDeviceConversion)"; then
		die "frameworks Firebase copiés dans l'app : ils doivent être liés en statique"
	fi
	for b in FirebaseCore FirebaseCoreInternal FirebaseInstallations FirebaseMessaging GoogleUtilities GoogleDataTransport nanopb FBLPromises; do
		[ -f "$app/${b}_Privacy.bundle/PrivacyInfo.xcprivacy" ] || die "manifeste de confidentialité absent : ${b}_Privacy.bundle"
	done
	grep -q "aps-environment" "$OUT_DIR/FruitVillage/FruitVillage.entitlements" || die "droit push (aps-environment) absent"
	echo "App : Firebase lié en statique, manifestes de confidentialité présents"
}
fetch() {  # fetch <url> <fichier> <algo> <empreinte>
	[ -f "$2" ] || curl -fsSL --retry 5 --retry-all-errors --retry-delay 10 -o "$2" "$1"
	echo "$4  $2" | shasum -a "$3" -c - > /dev/null || die "empreinte invalide : $2"
}
preset_set() {  # preset_set <option> <valeur brute> : section options du preset iOS
	local sec
	sec="$(awk -v name="name=\"$PRESET\"" '/^\[preset\.[0-9]+\]$/ { s=$0 } $0 == name { sub(/\]$/, ".options]", s); print s; exit }' export_presets.cfg)"
	awk -v sec="$sec" -v key="$1" -v val="$2" '
		/^\[/ { cur=$0 }
		cur == sec && index($0, key "=") == 1 { $0 = key "=" val }
		{ print }' export_presets.cfg > export_presets.cfg.tmp && mv export_presets.cfg.tmp export_presets.cfg
}

[ "$(uname -s)" = "Darwin" ] || die "macOS requis (Xcode)"
xcodebuild -version | sed -n 1p  # sed lit tout : pas de « broken pipe » (pipefail)
mkdir -p "$WORK" "$OUT_DIR"

# ---- Godot + modèles d'export iOS
GODOT="$WORK/Godot.app/Contents/MacOS/Godot"
if [ ! -x "$GODOT" ]; then
	fetch "$GODOT_URL/$GODOT_ZIP" "$WORK/$GODOT_ZIP" 512 "$GODOT_ZIP_SHA512"
	unzip -q -o "$WORK/$GODOT_ZIP" -d "$WORK"
fi
TPL_DIR="$HOME/Library/Application Support/Godot/export_templates/${GODOT_VERSION}.stable"
if [ ! -f "$TPL_DIR/ios.zip" ]; then
	fetch "$GODOT_URL/$TEMPLATES_TPZ" "$WORK/$TEMPLATES_TPZ" 512 "$TEMPLATES_SHA512"
	mkdir -p "$TPL_DIR"
	unzip -q -o -j "$WORK/$TEMPLATES_TPZ" "templates/ios.zip" "templates/version.txt" -d "$TPL_DIR"
fi

# ---- Bibliothèques iOS des plugins (non versionnées : trop lourdes)
if [ ! -d addons/admob/ios/bin/ads/libs ]; then
	fetch "$ADMOB_URL" "$WORK/admob-ios.zip" 256 "$ADMOB_SHA256"
	mkdir -p addons/admob/ios/bin
	unzip -q -o "$WORK/admob-ios.zip" -d addons/admob/ios/bin
fi
if [ ! -f ios/plugins/firebase_core/firebase_core.gdip ]; then
	fetch "$FIREBASE_URL" "$WORK/godotx_firebase.zip" 256 "$FIREBASE_SHA256"
	fetch "$FIREBASE_SDK_URL" "$WORK/Firebase.zip" 256 "$FIREBASE_SDK_SHA256"
	rm -rf "$WORK/fb" "$WORK/fbsdk"
	unzip -q -o "$WORK/godotx_firebase.zip" "godotx_firebase/ios/plugins/firebase_core/*" \
		"godotx_firebase/ios/plugins/firebase_analytics/*" \
		"godotx_firebase/ios/plugins/firebase_messaging/*" -d "$WORK/fb"
	unzip -q -o "$WORK/Firebase.zip" "Firebase/FirebaseAnalytics/*" "Firebase/FirebaseMessaging/*" -d "$WORK/fbsdk"
	mkdir -p ios/plugins
	cp -R "$WORK/fb/godotx_firebase/ios/plugins/." ios/plugins/
	python3 tools/ios/firebase_ios.py ios/plugins "$WORK/fbsdk/Firebase"
fi
if [ ! -f ios/plugins/ios-in-app-purchase/ios-in-app-purchase.gdip ]; then
	fetch "$IAP_URL" "$WORK/ios-iap.zip" 256 "$IAP_SHA256"
	unzip -q -o "$WORK/ios-iap.zip" "ios/plugins/ios-in-app-purchase/*" -d .
fi
# Module maison : feuille de partage et fermeture propre (addons/fruit_share/ios).
SHARE_SRC="addons/fruit_share/ios"
SHARE_DIR="ios/plugins/fruit_share"
rm -rf "$SHARE_DIR" "$WORK/fruit_share"
mkdir -p "$SHARE_DIR" "$WORK/fruit_share"
xcrun --sdk iphoneos clang++ -c -arch arm64 -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -O2 -Wall -Werror \
	"$SHARE_SRC/FruitShareIOS.mm" -o "$WORK/fruit_share/FruitShareIOS.o"
xcrun libtool -static -o "$WORK/fruit_share/libFruitShareIOS.a" "$WORK/fruit_share/FruitShareIOS.o"
xcodebuild -create-xcframework -library "$WORK/fruit_share/libFruitShareIOS.a" -output "$SHARE_DIR/FruitShareIOS.xcframework"
cp "$SHARE_SRC/FruitShareIOS.gdip" "$SHARE_DIR/"
# Chaque SDK Firebase / Google doit porter la signature de Google (ITMS-91065).
for xcf in ios/plugins/firebase_*/*.xcframework; do
	case "$(basename "$xcf")" in Godotx*) continue ;; esac
	codesign -v "$xcf" 2>/dev/null || die "SDK non signé : $xcf"
	codesign -dv --verbose=2 "$xcf" 2>&1 | grep -qE "Authority=.*Google LLC|TeamIdentifier=EQHXZ8M8AV" \
		|| die "SDK non signé par Google : $xcf"
done
echo "SDK Firebase : signés par Google"

# ---- Import (cache .godot) puis tests
"$GODOT" --headless --path . --import > "$OUT_DIR/import.log" 2>&1 || true
if [ "$MODE" = "upload" ]; then
	set +e
	"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gexit > "$OUT_DIR/tests.log" 2>&1
	code=$?
	set -e
	# perl : le sed de macOS ne comprend pas \x1b (couleurs ANSI de GUT).
	perl -pe 's/\e\[[0-9;]*m//g' "$OUT_DIR/tests.log" > "$OUT_DIR/tests.txt"
	grep -E "^(Tests|Passing Tests|Failing Tests)" "$OUT_DIR/tests.txt" || true
	# Code de sortie GUT + aucun test en échec (un test « en attente » n'est pas un échec).
	if [ $code -ne 0 ] || grep -qE "^Failing Tests +[1-9]" "$OUT_DIR/tests.txt"; then
		die "tests en échec : pas d'export"
	fi
fi

# ---- Export du projet Xcode
rm -rf "$OUT_DIR/FruitVillage" "$PROJECT"
if [ "$MODE" = "upload" ]; then
	: "${APPLE_TEAM_ID:?}" "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_KEY_PATH:?}" "${BUILD_NUMBER:?}"
	[ -f ads_ids.cfg ] || die "ads_ids.cfg absent"
	grep -q "^\[ios\]" ads_ids.cfg || die "ads_ids.cfg : section [ios] absente"
	preset_set application/app_store_team_id "\"$APPLE_TEAM_ID\""
	preset_set application/version "\"$BUILD_NUMBER\""
	"$GODOT" --headless --path . --export-release "$PRESET" "$OUT_DIR/FruitVillage.ipa" > "$OUT_DIR/export.log" 2>&1 || true
	grep -q "FV_RELEASE" "$OUT_DIR/export.log" && die "identifiants AdMob iOS de release invalides (export.log)"
else
	preset_set application/app_store_team_id '"0000000000"'
	"$GODOT" --headless --path . --export-debug "$PRESET" "$OUT_DIR/FruitVillage.ipa" > "$OUT_DIR/export.log" 2>&1 || true
fi
[ -d "$PROJECT" ] || { tail -40 "$OUT_DIR/export.log"; die "projet Xcode non produit"; }
if grep -q "^plugins/IOSInAppPurchase=true" export_presets.cfg; then
	grep -q "ios-in-app-purchase" "$PROJECT/project.pbxproj" || die "plugin d'achats absent du projet Xcode"
fi
grep -q "FruitShareIOS" "$PROJECT/project.pbxproj" || die "module de partage absent du projet Xcode"
# Godot recopie les xcframeworks sans leurs liens symboliques (tranches macOS :
# Versions/Current, Headers…) : la signature Google ne correspond plus et
# Xcode refuse la compilation. On remet les originaux à l'identique (cp -R de
# macOS garde les liens), puis on revérifie leur signature.
for xcf in ios/plugins/firebase_*/*.xcframework; do
	case "$(basename "$xcf")" in Godotx*) continue ;; esac
	dest="$OUT_DIR/FruitVillage/dylibs/$xcf"
	[ -d "$dest" ] || die "xcframework absent du projet exporté : $dest"
	rm -rf "$dest"
	cp -R "$xcf" "$dest"
	codesign -v "$dest" 2>/dev/null || die "signature invalide après copie : $dest"
done
echo "SDK Firebase : copies signées intactes dans le projet Xcode"
SCHEME="$(xcodebuild -list -json -project "$PROJECT" | python3 -c 'import json,sys; print(json.load(sys.stdin)["project"]["schemes"][0])')"
# Nom exact (un GoogleService-Info.plist peut aussi se trouver dans ce dossier).
PLIST="$OUT_DIR/FruitVillage/FruitVillage-Info.plist"
[ -f "$PLIST" ] || die "Info.plist du jeu introuvable : $PLIST"
grep -q "NSPhotoLibraryAddUsageDescription" "$PLIST" || die "texte d'accès aux photos absent (Enregistrer l'image)"
echo "Schéma Xcode : $SCHEME — Info.plist : $PLIST"

# ---- Droits : Game Center est activé sur l'app dans App Store Connect, Apple
# refuse le binaire sans com.apple.developer.game-center.
ENTITLEMENTS="$OUT_DIR/FruitVillage/FruitVillage.entitlements"
grep -q "com.apple.developer.game-center" "$ENTITLEMENTS" \
	|| die "droit Game Center absent de $ENTITLEMENTS"
echo "Droits : Game Center présent"

# ---- Contrôles de l'Info.plist et du .pck (identifiants pub, ATT, chiffrement)
find "$OUT_DIR" -maxdepth 3 -name "*.pck" -exec ls -la {} \;  # emplacement du .pck (journal)
python3 tools/ios/check_plist.py "$PLIST" "$MODE"

if [ "$MODE" != "upload" ]; then
	xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
		-destination "generic/platform=iOS" -derivedDataPath "$OUT_DIR/dd" CODE_SIGNING_ALLOWED=NO build \
		> "$OUT_DIR/xcodebuild.log" 2>&1 || { tail -60 "$OUT_DIR/xcodebuild.log"; die "compilation Xcode en échec"; }
	check_app "$(ls -d "$OUT_DIR"/dd/Build/Products/Debug-iphoneos/*.app)"
	echo "Compilation iOS (sans signature) : OK"
	exit 0
fi

# ---- Archive puis signature de distribution et envoi TestFlight
# L'archive est signée AD HOC (« - ») : une signature de développement
# exigerait un iPhone enregistré sur le compte, et une archive non signée
# laisse les frameworks embarqués (AdMob, Firebase) sans signature, ce
# qu'Apple refuse. La signature App Store (certificat + profil de
# distribution, créés dans le cloud par Xcode via la clé API) remplace la
# signature ad hoc de chaque binaire à l'export : aucun appareil requis.
AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$ASC_KEY_PATH"
	-authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
	-destination "generic/platform=iOS" -archivePath "$OUT_DIR/FruitVillage.xcarchive" archive \
	DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="-" \
	AD_HOC_CODE_SIGNING_ALLOWED=YES PROVISIONING_PROFILE_SPECIFIER="" PROVISIONING_PROFILE="" \
	> "$OUT_DIR/archive.log" 2>&1 || { tail -60 "$OUT_DIR/archive.log"; die "archive en échec"; }
ls "$(ls -d "$OUT_DIR"/FruitVillage.xcarchive/Products/Applications/*.app)/Frameworks" || true
check_app "$(ls -d "$OUT_DIR"/FruitVillage.xcarchive/Products/Applications/*.app)"
# Chaque binaire embarqué doit porter une signature avant l'export.
unsigned=0
for f in "$OUT_DIR"/FruitVillage.xcarchive/Products/Applications/*.app/Frameworks/*.framework; do
	codesign -v "$f" 2>/dev/null || { echo "non signé : $(basename "$f")"; unsigned=1; }
done
[ $unsigned -eq 0 ] || die "frameworks non signés dans l'archive"
cat > "$OUT_DIR/ExportOptions.plist" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key><string>app-store-connect</string>
	<key>destination</key><string>upload</string>
	<key>teamID</key><string>$APPLE_TEAM_ID</string>
	<key>signingStyle</key><string>automatic</string>
	<key>uploadSymbols</key><true/>
	<key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLISTEOF
xcodebuild -exportArchive -archivePath "$OUT_DIR/FruitVillage.xcarchive" \
	-exportOptionsPlist "$OUT_DIR/ExportOptions.plist" -exportPath "$OUT_DIR/export" "${AUTH[@]}" \
	> "$OUT_DIR/upload.log" 2>&1 || { tail -60 "$OUT_DIR/upload.log"; die "envoi App Store Connect en échec"; }
echo "Envoyé sur App Store Connect : build $BUILD_NUMBER (version $(sed -n 's/^application\/short_version="\(.*\)"/\1/p' export_presets.cfg)). Traitement Apple ≈ 15-30 min, puis TestFlight."
