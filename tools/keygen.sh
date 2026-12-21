#!/bin/zsh
# Crea la clave de firma de actualizaciones y la guarda en el Llavero (solo una vez).
# Imprime la clave pública, que va en Updater.swift (Updater.publicKeyBase64).
set -e
cd "$(dirname "$0")/.."
SERVICE=despierto-update-key
if security find-generic-password -s $SERVICE >/dev/null 2>&1; then
  echo "Ya existe una clave en el Llavero ($SERVICE). No se crea otra." >&2
  exit 1
fi
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
swiftc -O tools/firma/main.swift -o "$TMP/firma"
KEY=$("$TMP/firma" genkey)
# Por stdin de `security -i`, para que la clave no aparezca en la lista de procesos.
# -T /usr/bin/security: release.sh puede leerla sin que el Llavero pregunte cada vez.
print -r -- "add-generic-password -s $SERVICE -a despierto -l \"Despierto update signing key\" -T /usr/bin/security -w $KEY" | security -i >/dev/null
security find-generic-password -s $SERVICE >/dev/null
echo "Clave guardada en el Llavero como \"$SERVICE\"."
echo "Clave pública (para Updater.swift):"
print -r -- "$KEY" | "$TMP/firma" pubkey
