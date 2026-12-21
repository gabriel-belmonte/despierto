#!/bin/zsh
# Compila Despierto.app en esta misma carpeta.
set -e
cd "$(dirname "$0")"
APP=Despierto.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# Binario universal: Apple Silicon e Intel
TMP=$(mktemp -d)
for ARCH in arm64 x86_64; do
  swiftc -O main.swift owl.swift Updater.swift -target $ARCH-apple-macos13.0 -o "$TMP/Despierto-$ARCH" \
    -framework AppKit -framework IOKit -framework ServiceManagement
done
lipo -create "$TMP"/Despierto-* -output "$APP/Contents/MacOS/Despierto"
# Icono de la app (lo dibuja tools/icono)
swiftc owl.swift tools/icono/main.swift -o "$TMP/icono"
"$TMP/icono" "$TMP/AppIcon.iconset"
iconutil -c icns "$TMP/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$TMP"
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Despierto</string>
  <key>CFBundleDisplayName</key><string>Despierto</string>
  <key>CFBundleIdentifier</key><string>local.despierto</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>Despierto</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.2</string>
  <key>CFBundleVersion</key><string>3</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
EOF
codesign --force --sign - "$APP"
echo "Listo: $(pwd)/$APP"
