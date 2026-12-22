#!/bin/zsh
# Compile la version App Store de PlayTendo et fabrique PlayTendo-AppStore.ipa (signature locale, pour l'essayer par
# AltServer avant la publication). « zsh scripts/build_appstore.sh sim » : version Debug installée sur le simulateur ;
# « zsh scripts/build_appstore.sh envoi » : version signée envoyée à App Store Connect. Réglage PLAYTENDO_APPSTORE : sans PS2, GameCube, Wii ni PS Vita (moteurs qui
# exigent le JIT, interdit sur l'App Store) et sans aucun code du mode turbo (StikDebug, débogueur) ; PSP et 3DS sur
# leurs interpréteurs. L'app normale (scripts/build_app.sh, PlayTendo.ipa) n'est pas touchée : compilation à part
# dans build/xcode-appstore.
set -e
set -o pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/build/xcode-appstore"
LOG="$ROOT/build/logs/appstore.log"
mkdir -p "$ROOT/build/logs"

APPSTORE_SETTINGS=('PLAYTENDO_APPSTORE_CONDITION=PLAYTENDO_APPSTORE' 'PLAYTENDO_APPSTORE_DEFINE=PLAYTENDO_APPSTORE=1'
                   'PLAYTENDO_VITA_CONDITION=' 'PLAYTENDO_VITA_DEFINE=PLAYTENDO_VITA=0')

echo ">>> Version App Store : sans PS2, GameCube, Wii, PS Vita ni mode turbo ; pubs AdMob"

# Kits de Google (pubs, consentement RGPD) : bibliothèques statiques, liées seulement dans cette version.
GADS="$ROOT/libs/googleads"
for kit in GoogleMobileAds UserMessagingPlatform; do
  if [ ! -d "$GADS/$kit.xcframework" ]; then
    echo "!!! $kit absent : lance d'abord zsh scripts/fetch_googleads.sh"
    exit 1
  fi
done
# Shaders slang (librashader) : bibliothèques statiques liées par le projet (iPhone et simulateur).
for t in ios sim; do
  if [ ! -f "$ROOT/libs/librashader/$t/librashader.a" ]; then
    echo "!!! librashader ($t) absent : lance d'abord zsh scripts/build_librashader.sh"
    exit 1
  fi
done
if [ ! -d "$ROOT/cores/assets/Shaders/libretro" ]; then
  echo "!!! Pack de shaders absent : lance d'abord python3 -I scripts/fetch_shaders.py"
  exit 1
fi
# Réglages de compilation des kits pour une partie de l'xcframework (ios-arm64 ou ios-arm64_x86_64-simulator).
ads_settings() {
  echo "FRAMEWORK_SEARCH_PATHS=\$(inherited) $GADS/GoogleMobileAds.xcframework/$1 $GADS/UserMessagingPlatform.xcframework/$1"
  echo "OTHER_LDFLAGS=\$(inherited) -ObjC -framework GoogleMobileAds -framework UserMessagingPlatform"
}
# Clés de l'Info.plist pour les pubs (app/AppStore-Info.plist), ajoutées à l'app compilée.
add_ads_keys() {
  for key in GADApplicationIdentifier NSUserTrackingUsageDescription SKAdNetworkItems; do
    /usr/libexec/PlistBuddy -c "Delete :$key" "$1/Info.plist" 2>/dev/null || true
  done
  /usr/libexec/PlistBuddy -c "Merge $ROOT/app/AppStore-Info.plist" "$1/Info.plist" > /dev/null
}
# Fichiers propres à la version App Store, posés dans l'app compilée ($1 = app, $2 = partie des xcframeworks) :
# manifeste de confidentialité de l'app, textes des questions du système (en, fr, es, pt-BR, de, it .lproj), et les manifestes des
# kits de Google (bibliothèques statiques : leur PrivacyInfo.xcprivacy n'entre pas seul dans l'app, il lui faut un
# paquet de ressources, comme le fait le Swift Package Manager).
add_appstore_resources() {
  cp "$ROOT/app/AppStore/PrivacyInfo.xcprivacy" "$1/"
  for lang in en fr es pt-BR de it; do
    mkdir -p "$1/$lang.lproj"
    cp "$ROOT/app/AppStore/$lang.lproj/InfoPlist.strings" "$1/$lang.lproj/"
  done
  for kit in GoogleMobileAds UserMessagingPlatform; do
    local bundle="$1/${kit}Resources.bundle"
    rm -rf "${bundle:?}"
    mkdir -p "$bundle"
    cp "$GADS/$kit.xcframework/$2/$kit.framework/PrivacyInfo.xcprivacy" "$bundle/"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string com.playtendo.app.$kit-resources" \
      -c "Add :CFBundleName string ${kit}Resources" -c "Add :CFBundlePackageType string BNDL" \
      -c "Add :CFBundleInfoDictionaryVersion string 6.0" "$bundle/Info.plist" > /dev/null
  done
}

# Contrôle final de l'app compilée ($1) : aucun texte ni fichier de la version complète (StikDebug, JIT, PS2,
# GameCube, Wii, PS Vita… : scripts/check_appstore_text.py). Sinon, arrêt : rien n'est installé ni envoyé.
check_app() {
  if ! python3 -I "$ROOT/scripts/check_appstore_text.py" "$1"; then
    echo "!!! Textes de la version complète dans l'app App Store : arrêt (rien n'est installé ni envoyé)"
    exit 1
  fi
}

# « sim » : version Debug pour le simulateur, installée sur le simulateur ouvert (par-dessus PlayTendo, données
# gardées). L'achat « Retirer les pubs » y passe par une boutique d'essai (rien n'est payé).
if [ "${1:-}" = "sim" ]; then
  SIMAPP="$ROOT/build/xcode-appstore-sim/Debug-iphonesimulator/PlayTendo.app"
  rm -rf "${SIMAPP:?}"
  echo ">>> Compilation pour le simulateur…"
  if ! xcodebuild -project "$ROOT/app/PlayTendo.xcodeproj" -target PlayTendo -configuration Debug -sdk iphonesimulator \
      -arch arm64 SYMROOT="$ROOT/build/xcode-appstore-sim" OBJROOT="$ROOT/build/xcode-appstore-sim/obj" \
      CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= "${APPSTORE_SETTINGS[@]}" \
      "${(f)$(ads_settings ios-arm64_x86_64-simulator)}" \
      build > "$LOG" 2>&1; then
    echo "!!! ECHEC — erreurs :"
    grep -E "error:" "$LOG" | sort -u | head -40
    exit 1
  fi
  grep -E "warning:" "$LOG" | grep "/app/PlayTendo/" | sort -u | head -20 || true
  add_ads_keys "$SIMAPP"
  # Simulateur (Debug) : identifiant d'application d'essai de Google, comme les blocs d'essai d'Ads.swift.
  /usr/libexec/PlistBuddy -c "Set :GADApplicationIdentifier ca-app-pub-3940256099942544~1458002511" "$SIMAPP/Info.plist"
  add_appstore_resources "$SIMAPP" ios-arm64_x86_64-simulator
  python3 -I "$ROOT/scripts/appstore_plist.py" "$SIMAPP/Info.plist"
  check_app "$SIMAPP"
  codesign --force --sign - --timestamp=none "$SIMAPP" >> "$LOG" 2>&1
  # PlayTendo encore ouvert dans le simulateur : l'installation attend sa fermeture, qui ne vient jamais quand le
  # simulateur l'a mise en veille (état « T » : même kill -9 n'y fait rien ; vu le 2026-12-16). On l'arrête d'abord ;
  # si elle tient encore après 5 s, le simulateur est redémarré (jeux et sauvegardes restent en place).
  SIMPID=$(xcrun simctl spawn booted launchctl list 2>/dev/null | awk '/UIKitApplication:com\.playtendo\.app/ { print $1 }' | head -1 || true)
  if [[ "$SIMPID" == <-> ]]; then
    kill -9 "$SIMPID" 2>/dev/null || true
    for _ in {1..10}; do kill -0 "$SIMPID" 2>/dev/null || break; sleep 0.5; done
    if kill -0 "$SIMPID" 2>/dev/null; then
      SIMUDID=$(xcrun simctl list devices booted | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}' | head -1 || true)
      echo ">>> PlayTendo ne se ferme pas dans le simulateur : redémarrage du simulateur…"
      xcrun simctl shutdown "$SIMUDID" && xcrun simctl boot "$SIMUDID" || true
    fi
  fi
  if ! xcrun simctl install booted "$SIMAPP"; then
    echo "!!! Aucun simulateur ouvert : ouvre l'app Simulator, puis relance cette commande"
    exit 1
  fi
  echo "=== OK : version App Store installée sur le simulateur ==="
  exit 0
fi

# « envoi » : version signée pour la distribution, envoyée à App Store Connect (onglet TestFlight de la fiche
# PlayTendo). Signature automatique par la clé API App Store Connect (secrets/AuthKey_<Key ID>.p8, secrets/asc_api.txt :
# Key ID puis Issuer ID) : Apple crée lui-même le certificat de distribution et le profil. Tout ce que la version
# App Store ajoute (Info.plist des pubs, manifestes de confidentialité, textes) est posé AVANT la signature.
# Numéro de version : celui du projet (MARKETING_VERSION de project.pbxproj, toutes les configurations identiques),
# sinon MARKETING_VERSION=x.y devant la commande ; numéro de compilation = date et heure (unique à chaque envoi).
if [ "${1:-}" = "envoi" ]; then
  TEAM="6M9B4PZKJ9"
  KEY_ID="$(sed -n 1p "$ROOT/secrets/asc_api.txt" 2>/dev/null)"; ISSUER="$(sed -n 2p "$ROOT/secrets/asc_api.txt" 2>/dev/null)"
  KEY="$ROOT/secrets/AuthKey_$KEY_ID.p8"
  if [ -z "$KEY_ID" ] || [ -z "$ISSUER" ] || [ ! -s "$KEY" ]; then
    echo "!!! Clé API absente : secrets/asc_api.txt (Key ID, Issuer ID) et secrets/AuthKey_<Key ID>.p8"
    exit 1
  fi
  for f in admob_app_id admob_banner admob_interstitial; do
    [ -s "$ROOT/secrets/$f" ] || { echo "!!! secrets/$f absent : l'envoi exige les vrais identifiants AdMob"; exit 1; }
  done
  ENVOI="$ROOT/build/appstore-envoi"
  rm -rf "${ENVOI:?}"; mkdir -p "$ENVOI/res"
  # Info.plist de cette version : celui de l'app, sans StikDebug ni formats des consoles absentes, avec les clés des
  # pubs et les identifiants AdMob.
  cp "$ROOT/app/Info.plist" "$ENVOI/Info.plist"
  python3 -I "$ROOT/scripts/appstore_plist.py" "$ENVOI/Info.plist"
  add_ads_keys "$ENVOI"
  /usr/libexec/PlistBuddy -c "Set :GADApplicationIdentifier $(cat "$ROOT/secrets/admob_app_id")" \
    -c "Add :PTAdMobBanner string $(cat "$ROOT/secrets/admob_banner")" \
    -c "Add :PTAdMobInterstitial string $(cat "$ROOT/secrets/admob_interstitial")" "$ENVOI/Info.plist"
  add_appstore_resources "$ENVOI/res" ios-arm64
  if [ -z "${MARKETING_VERSION:-}" ]; then
    VERSIONS="$(sed -n 's/^[[:space:]]*MARKETING_VERSION = \([0-9.]*\);/\1/p' "$ROOT/app/PlayTendo.xcodeproj/project.pbxproj" | sort -u)"
    if [ -z "$VERSIONS" ] || [ "$(printf '%s\n' "$VERSIONS" | wc -l | tr -d ' ')" != "1" ]; then
      echo "!!! Version du projet illisible ou différente selon les configurations : ${VERSIONS:-aucune}"
      echo "    Relance avec MARKETING_VERSION=x.y devant la commande."
      exit 1
    fi
  fi
  VERSION="${MARKETING_VERSION:-$VERSIONS}"; NUMERO="$(date +%Y%m%d%H%M)"
  echo ">>> Envoi de la version $VERSION (compilation $NUMERO)"
  AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$KEY" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ISSUER")
  echo ">>> Archive signée (version $VERSION, compilation $NUMERO)…"
  if ! xcodebuild -project "$ROOT/app/PlayTendo.xcodeproj" -scheme PlayTendo -configuration Release \
      -destination 'generic/platform=iOS' -archivePath "$ENVOI/PlayTendo.xcarchive" \
      -derivedDataPath "$ROOT/build/appstore-envoi-dd" "${AUTH[@]}" \
      DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_ENTITLEMENTS="$ROOT/app/PlayTendo-AppStore.entitlements" \
      INFOPLIST_FILE="$ENVOI/Info.plist" PLAYTENDO_EXTRA_RESOURCES="$ENVOI/res" PLAYTENDO_STRIP_CORES=YES \
      MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$NUMERO" "${APPSTORE_SETTINGS[@]}" \
      "${(f)$(ads_settings ios-arm64)}" \
      archive > "$LOG" 2>&1; then
    echo "!!! ECHEC de l'archive — erreurs :"
    grep -E "error:|error :" "$LOG" | sort -u | head -40
    exit 1
  fi
  ARCH_APP="$ENVOI/PlayTendo.xcarchive/Products/Applications/PlayTendo.app"
  for fw in PS2Core DolphinCore VitaCore; do
    [ -d "$ARCH_APP/Frameworks/$fw.framework" ] && { echo "!!! $fw.framework dans l'app : envoi annulé"; exit 1; }
  done
  if grep -aq "stikdebug" "$ARCH_APP/Info.plist" || grep -aq "stikdebug://" "$ARCH_APP/PlayTendo"; then
    echo "!!! L'adresse « stikdebug » est encore dans l'app : envoi annulé"; exit 1
  fi
  [ -f "$ARCH_APP/PrivacyInfo.xcprivacy" ] || { echo "!!! Manifeste de confidentialité absent de l'app : envoi annulé"; exit 1; }
  check_app "$ARCH_APP"
  cat > "$ENVOI/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key><string>app-store-connect</string>
	<key>destination</key><string>upload</string>
	<key>teamID</key><string>$TEAM</string>
	<key>signingStyle</key><string>automatic</string>
	<key>uploadSymbols</key><true/>
	<key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLIST
  echo ">>> Signature pour la distribution et envoi à App Store Connect…"
  if ! xcodebuild -exportArchive -archivePath "$ENVOI/PlayTendo.xcarchive" -exportOptionsPlist "$ENVOI/ExportOptions.plist" \
      -exportPath "$ENVOI/export" "${AUTH[@]}" >> "$LOG" 2>&1; then
    echo "!!! ECHEC de l'envoi — erreurs :"
    grep -iE "error|refus|invalid|missing" "$LOG" | grep -v "^ *$" | sort -u | tail -40
    exit 1
  fi
  echo "=== OK : PlayTendo $VERSION ($NUMERO) envoyé à App Store Connect ==="
  echo "    Apple le vérifie (quelques minutes à une heure) ; il apparaîtra ensuite dans la fiche, onglet TestFlight."
  exit 0
fi

APP="$BUILD/Release-iphoneos/PlayTendo.app"
# Repart d'une app vide (Xcode ne retire pas les fichiers d'une ancienne compilation).
rm -rf "${APP:?}"

echo ">>> Compilation de l'app…"
if ! xcodebuild -project "$ROOT/app/PlayTendo.xcodeproj" -target PlayTendo -configuration Release -sdk iphoneos \
    SYMROOT="$BUILD" OBJROOT="$BUILD/obj" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" "${APPSTORE_SETTINGS[@]}" \
    "${(f)$(ads_settings ios-arm64)}" \
    build > "$LOG" 2>&1; then
  echo "!!! ECHEC — erreurs :"
  grep -E "error:" "$LOG" | sort -u | head -40
  exit 1
fi
grep -E "warning:" "$LOG" | grep "/app/PlayTendo/" | sort -u | head -20 || true

# Vérifications : aucun moteur interdit ni lien vers StikDebug dans l'app.
for fw in PS2Core DolphinCore VitaCore; do
  if [ -d "$APP/Frameworks/$fw.framework" ]; then
    echo "!!! $fw.framework se trouve dans l'app : version App Store refusée"
    exit 1
  fi
done

echo ">>> Fabrication du fichier d'installation…"
rm -rf "${ROOT:?}/build/ipa-appstore"
mkdir -p "$ROOT/build/ipa-appstore/Payload"
cp -R "$APP" "$ROOT/build/ipa-appstore/Payload/"
PAYLOAD_APP="$ROOT/build/ipa-appstore/Payload/PlayTendo.app"
# L'app n'ouvre plus StikDebug : adresse « stikdebug » et formats des consoles absentes retirés de l'Info.plist.
python3 -I "$ROOT/scripts/appstore_plist.py" "$PAYLOAD_APP/Info.plist"
add_ads_keys "$PAYLOAD_APP"
add_appstore_resources "$PAYLOAD_APP" ios-arm64
# Identifiants du compte AdMob (secrets/, hors du dépôt, jamais affichés) ; sans eux, l'app garde les pubs d'essai.
if [ -s "$ROOT/secrets/admob_app_id" ] && [ -s "$ROOT/secrets/admob_banner" ] && [ -s "$ROOT/secrets/admob_interstitial" ]; then
  /usr/libexec/PlistBuddy -c "Set :GADApplicationIdentifier $(cat "$ROOT/secrets/admob_app_id")" \
    -c "Add :PTAdMobBanner string $(cat "$ROOT/secrets/admob_banner")" \
    -c "Add :PTAdMobInterstitial string $(cat "$ROOT/secrets/admob_interstitial")" "$PAYLOAD_APP/Info.plist"
  echo ">>> Identifiants AdMob du compte embarqués (vraies pubs)"
else
  echo "!!! Pas d'identifiants AdMob (secrets/admob_app_id, admob_banner, admob_interstitial) : pubs d'essai de Google"
fi
# (« stikdebug:// » seulement : la traduction anglaise d'un texte d'aide contient le nom du site.)
if grep -aq "stikdebug" "$PAYLOAD_APP/Info.plist" || grep -aq "stikdebug://" "$PAYLOAD_APP/PlayTendo"; then
  echo "!!! L'adresse « stikdebug » est encore dans l'app : version App Store refusée"
  exit 1
fi
check_app "$PAYLOAD_APP"
strip -x "$PAYLOAD_APP/PlayTendo" >> "$LOG" 2>&1
for fw in "$PAYLOAD_APP"/Frameworks/*.framework; do
  strip -x "$fw/$(basename "$fw" .framework)" >> "$LOG" 2>&1
done
for fw in "$PAYLOAD_APP"/Frameworks/*.framework; do
  codesign --force --sign - --timestamp=none "$fw" >> "$LOG" 2>&1
done
codesign --force --sign - --timestamp=none --entitlements "$ROOT/app/PlayTendo-AppStore.entitlements" "$PAYLOAD_APP" >> "$LOG" 2>&1
rm -f "$ROOT/PlayTendo-AppStore.ipa"
(cd "$ROOT/build/ipa-appstore" && zip -qry -9 "$ROOT/PlayTendo-AppStore.ipa" Payload)
echo "=== OK : $ROOT/PlayTendo-AppStore.ipa ($(( $(stat -f %z "$ROOT/PlayTendo-AppStore.ipa") / 1000000 )) Mo) ==="
