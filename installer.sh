#!/bin/zsh
# Compile TrackPanel, la signe, l'installe dans Applications et la relance.
# Utilisation : ./installer.sh
set -e
cd "${0:A:h}"

CERTIFICAT="TrackPanel Local"     # facultatif, voir le README
APP="/Applications/TrackPanel.app"
PROVISOIRE="/Applications/.TrackPanel-nouvelle.app"
CONSTRUCTION=$(mktemp -d)
trap 'rm -rf "$CONSTRUCTION" "$PROVISOIRE"' EXIT

echo "Compilation…"
xcodebuild -project TrackPanel.xcodeproj -scheme TrackPanel -configuration Release \
    -derivedDataPath "$CONSTRUCTION" -destination 'platform=macOS,arch=arm64' -quiet build
NOUVELLE="$CONSTRUCTION/Build/Products/Release/TrackPanel.app"

# Avec un certificat, la signature ne change jamais : macOS garde la permission Accessibilité.
EMPREINTE=$(security find-certificate -c "$CERTIFICAT" -Z 2>/dev/null | awk '/SHA-1/{print $NF; exit}' || true)
if [[ -n "$EMPREINTE" ]]; then
    codesign --force --options runtime -s "$EMPREINTE" "$NOUVELLE"
else
    echo "Pas de certificat « $CERTIFICAT » : signature simple."
    echo "La permission Accessibilité sera à redonner après chaque compilation (voir le README)."
    codesign --force --options runtime -s - "$NOUVELLE"
fi
codesign --verify --strict "$NOUVELLE"

# La copie se fait à côté : l'ancienne version n'est touchée que si tout a réussi.
rm -rf "$PROVISOIRE"
ditto "$NOUVELLE" "$PROVISOIRE"

pkill -x TrackPanel || true
for _ in {1..20}; do pgrep -x TrackPanel >/dev/null || break; sleep 0.2; done
# Si l'ancienne version ne répond pas, on la force à s'arrêter.
pkill -9 -x TrackPanel || true
rm -rf "$APP"
mv "$PROVISOIRE" "$APP"
open "$APP"
echo "TrackPanel est installée et lancée."
