#!/bin/zsh
# Publica una release en GitHub con la versión que pone build.sh:
# compila, comprime, firma con la clave del Llavero y sube Despierto.zip + Despierto.zip.sig.
# Uso: ./release.sh            (pide confirmación antes de publicar)
set -e
cd "$(dirname "$0")"
VERSION=$(sed -n 's#.*CFBundleShortVersionString</key><string>\([^<]*\)</string>.*#\1#p' build.sh)
TAG=v$VERSION
[[ -n $VERSION ]] || { echo "No encuentro la versión en build.sh" >&2; exit 1; }

# La release se crea sobre el último commit subido, así que todo debe estar confirmado y subido.
[[ -z $(git status --porcelain) ]] || { echo "Hay cambios sin confirmar." >&2; exit 1; }
git fetch -q
[[ $(git rev-parse HEAD) == $(git rev-parse @{u}) ]] || { echo "Haz push antes de publicar." >&2; exit 1; }
if gh release view $TAG >/dev/null 2>&1; then echo "La release $TAG ya existe." >&2; exit 1; fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
./build.sh
# --norsrc --noextattr: sin archivos ._*, que romperían la firma al descomprimir con unzip.
ditto -c -k --norsrc --noextattr --keepParent Despierto.app "$TMP/Despierto.zip"

swiftc -O tools/firma/main.swift -o "$TMP/firma"
security find-generic-password -s despierto-update-key -w | "$TMP/firma" sign "$TMP/Despierto.zip" > "$TMP/Despierto.zip.sig"
# Comprueba la firma con la clave pública que lleva la app, para no publicar una que la app rechace.
PUB=$(sed -n 's/.*publicKeyBase64 = "\([^"]*\)".*/\1/p' Updater.swift)
"$TMP/firma" verify "$TMP/Despierto.zip" "$(cat "$TMP/Despierto.zip.sig")" "$PUB"

read "?¿Publicar Despierto $VERSION ($TAG) en GitHub? [s/N] " ANSWER
[[ $ANSWER == [sSyY]* ]] || { echo "Cancelado."; exit 1; }
gh release create $TAG "$TMP/Despierto.zip" "$TMP/Despierto.zip.sig" \
  --title "Despierto $VERSION" --generate-notes
