#!/bin/bash
# 📦 packs the extension into a .vsix and installs it in VS Code
# (a .vsix is just a zip with a manifest)
set -e
cd "$(dirname "$0")"

VERSION=$(grep '"version"' package.json | head -1 | sed 's/.*"\([0-9.]*\)".*/\1/')
BUILD=$(mktemp -d)
mkdir -p "$BUILD/extension"
cp package.json extension.js "$BUILD/extension/"

# manifest VS Code reads
cat > "$BUILD/extension.vsixmanifest" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata>
    <Identity Language="en-US" Id="desktoppet" Version="$VERSION" Publisher="local" />
    <DisplayName>Desktop Pet</DisplayName>
    <Description xml:space="preserve">Lets your desktop pet react to errors and failing tasks.</Description>
    <Categories>Other</Categories>
    <Properties>
      <Property Id="Microsoft.VisualStudio.Code.Engine" Value="^1.70.0" />
    </Properties>
  </Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation>
  <Dependencies/>
  <Assets>
    <Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true" />
  </Assets>
</PackageManifest>
EOF

# file types inside the zip
cat > "$BUILD/[Content_Types].xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension=".json" ContentType="application/json"/>
  <Default Extension=".js" ContentType="application/javascript"/>
  <Default Extension=".vsixmanifest" ContentType="text/xml"/>
</Types>
EOF

OUT="$PWD/desktoppet-$VERSION.vsix"
rm -f "$OUT"
(cd "$BUILD" && zip -qr "$OUT" "[Content_Types].xml" extension.vsixmanifest extension)
rm -rf "$BUILD"

code --install-extension "$OUT" --force
echo "✅ installed — reload VS Code (Cmd+Shift+P → Developer: Reload Window)"
