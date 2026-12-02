#!/bin/zsh
# Renders the desktop widget offscreen (small/medium/large, dark and light) with live quotes:
#   scripts/store-media/render_widget.sh <out dir>
# Wrapped in a minimal .app because SwiftUI needs a bundle to run.
set -e
here=${0:A:h}
src=$here/../../Quote-Droplet-Widget
build=${TMPDIR:-/tmp}/QuoteDropletWidgetRender.app
mkdir -p $build/Contents/MacOS "$1"
cat > $build/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.daggerpov.quotedroplet.widgetrender</string>
<key>CFBundleExecutable</key><string>render</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
tmp=$(mktemp -d)
# Drop the widget's @main so the renderer's main.swift is the entry point
sed 's/^@main$//' $src/QuoteDropletWidget.swift > $tmp/Widget.swift
swiftc -target arm64-apple-macos14.0 -o $build/Contents/MacOS/render $tmp/Widget.swift $here/WidgetRenderer/main.swift
codesign -s - --force $build >/dev/null 2>&1
$build/Contents/MacOS/render "${1:A}"
