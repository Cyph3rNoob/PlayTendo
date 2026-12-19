#!/bin/zsh
# librashader (shaders « slang » de RetroArch hors de RetroArch), partie Metal seulement, en bibliothèque statique :
#   libs/librashader/ios/librashader.a   (iPhone, iOS 18)
#   libs/librashader/sim/librashader.a   (simulateur arm64)
#   libs/librashader/mac/librashader.a   (Mac, macOS 14)
#   libs/librashader/include/            (en-têtes C : librashader.h)
# Usage : zsh scripts/build_librashader.sh [ios|sim|mac …]   (sans argument : les trois)
# Demande Rust (rustup, cibles aarch64-apple-ios et aarch64-apple-ios-sim) dans ~/.cargo. Licence MPL-2.0 ou GPL-3.0.
set -euo pipefail

ROOT=${0:A:h:h}
VERSION=0.12.1
SHA256=dfa1098ac5bda745bf0e0fc4797b0af441baaaae4b3c7f2982503d468cec9548
SRC=$ROOT/sources/librashader
OUT=$ROOT/libs/librashader
CARGO=$HOME/.cargo/bin/cargo
[[ -x $CARGO ]] || { echo "Rust manque (~/.cargo/bin/cargo) : installer rustup" >&2; exit 1 }

# Code source à la version figée, archive vérifiée.
if [[ ! -f $SRC/Cargo.toml ]]; then
  TMP=$(mktemp -d)
  curl -fsSL "https://github.com/SnowflakePowered/librashader/archive/refs/tags/librashader-v$VERSION.tar.gz" -o "$TMP/l.tar.gz"
  [[ $(shasum -a 256 "$TMP/l.tar.gz" | awk '{print $1}') == $SHA256 ]] || { echo "Empreinte SHA-256 inattendue" >&2; exit 1 }
  mkdir -p "$SRC" && tar -xzf "$TMP/l.tar.gz" -C "$SRC" --strip-components 1
  rm -rf "${TMP:?}"
fi
grep -q "^version = \"$VERSION\"" "$SRC/librashader-capi/Cargo.toml" || { echo "sources/librashader n'est pas la $VERSION" >&2; exit 1 }
python3 "$ROOT/scripts/patch_librashader.py" "$SRC"

targets=(${@:-ios sim mac})
for t in $targets; do
  case $t in
    ios) triple=aarch64-apple-ios;     export IPHONEOS_DEPLOYMENT_TARGET=18.0 ;;
    sim) triple=aarch64-apple-ios-sim; export IPHONEOS_DEPLOYMENT_TARGET=18.0 ;;
    mac) triple=aarch64-apple-darwin;  export MACOSX_DEPLOYMENT_TARGET=14.0 ;;
    *) echo "Cible inconnue : $t (ios, sim ou mac)" >&2; exit 1 ;;
  esac
  echo ">>> librashader $VERSION pour $t ($triple)…"
  (cd "$SRC" && "$CARGO" build --locked -p librashader-capi --profile optimized --target $triple \
     --no-default-features --features runtime-metal)
  mkdir -p "$OUT/$t"
  cp "$SRC/target/$triple/optimized/liblibrashader_capi.a" "$OUT/$t/librashader.a"
  strip -S -x "$OUT/$t/librashader.a" 2>/dev/null || true
  echo "    $(stat -f %z "$OUT/$t/librashader.a" | awk '{printf "%.1f Mo", $1/1048576}') → libs/librashader/$t/librashader.a"
done
mkdir -p "$OUT/include" && cp "$SRC"/include/*.h "$OUT/include/"
echo "=== OK : librashader $VERSION ($targets) ==="
