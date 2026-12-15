#!/bin/bash
# Prepare local assets only. Never publish from this script or put the key in CI.
set -euo pipefail
cd "$(dirname "$0")/.."
source Scripts/sparkle.sh
key="${CLIPT_SIGNING_KEY_FILE:-$(git rev-parse --git-path clipt-private/ed25519.key)}"
[[ -f "$key" ]] || { echo 'Set CLIPT_SIGNING_KEY_FILE to the existing Sparkle private key file.' >&2; exit 1; }
zip=dist/Clipt-macOS-universal.zip
stage="$(mktemp -d "$PWD/.build/release.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
(cd dist && shasum -a 256 -c SHA256SUMS)
ditto -x -k "$zip" "$stage/unpacked"
app="$stage/unpacked/拾贴.app"
bash Scripts/verify_app.sh "$app"
cmp Resources/Info.plist "$app/Contents/Info.plist"
extract_sparkle "$stage/sparkle"
sign=("$stage/sparkle/bin/sign_update" --ed-key-file "$key")
sig="$("${sign[@]}" -p "$zip")"
"${sign[@]}" --verify "$zip" "$sig"
feed="$stage/appcast.xml"
python3 - "$zip" "$sig" "$feed" <<'PY'
import email.utils, plistlib, sys, xml.etree.ElementTree as ET
from pathlib import Path
archive, signature, output = sys.argv[1:]
info = plistlib.loads(Path('Resources/Info.plist').read_bytes())
version = info['CFBundleShortVersionString']
root = 'https://github.com/henwanla/clipt/releases'
if info['SUFeedURL'] != root + '/latest/download/appcast.xml':
    raise SystemExit('Unexpected feed URL')
rss = ET.Element('rss', version='2.0', attrib={'xmlns:sparkle': 'http://www.andymatuschak.org/xml-namespaces/sparkle'})
channel = ET.SubElement(rss, 'channel')
ET.SubElement(channel, 'title').text = 'Clipt'
ET.SubElement(channel, 'sparkle:bundleIdentifier').text = info['CFBundleIdentifier']
item = ET.SubElement(channel, 'item')
ET.SubElement(item, 'title').text = f'Clipt {version}'
ET.SubElement(item, 'pubDate').text = email.utils.formatdate(usegmt=True)
ET.SubElement(item, 'link').text = f'{root}/tag/v{version}'
for tag, key in [('version', 'CFBundleVersion'), ('shortVersionString', 'CFBundleShortVersionString'),
                 ('minimumSystemVersion', 'LSMinimumSystemVersion')]:
    ET.SubElement(item, 'sparkle:' + tag).text = info[key]
ET.SubElement(item, 'enclosure', {'url': f'{root}/download/v{version}/{Path(archive).name}',
              'length': str(Path(archive).stat().st_size), 'type': 'application/octet-stream', 'sparkle:edSignature': signature})
ET.indent(rss)
ET.ElementTree(rss).write(output, encoding='utf-8', xml_declaration=True)
PY
"${sign[@]}" "$feed"
"${sign[@]}" --verify "$feed"
xcrun swift -module-cache-path "$PWD/.build/modules" Scripts/verify_update.swift "$zip" "$feed"
mv "$feed" dist/appcast.xml
echo 'Ready to publish: dist/Clipt-macOS-universal.zip dist/SHA256SUMS dist/appcast.xml'
