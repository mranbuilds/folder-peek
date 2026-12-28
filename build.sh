#!/bin/bash
cd "$(dirname "$0")" || exit 1
REPORT="BuildReports"
mkdir -p "$REPORT"
DERIVED="$HOME/Library/Developer/Xcode/DerivedData/FolderPeek-cli"
APP="$DERIVED/Build/Products/Debug/FolderPeek.app"

{
  echo "FolderPeek build report $(date)"
  sw_vers 2>/dev/null
  xcodebuild -version 2>/dev/null | head -2
} > "$REPORT/summary.txt"

if ! command -v xcodegen >/dev/null 2>&1; then
  for candidate in /opt/homebrew/bin/xcodegen /usr/local/bin/xcodegen; do
    [ -x "$candidate" ] && PATH="$(dirname "$candidate"):$PATH"
  done
fi
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "XcodeGen is not installed. Install it with: brew install xcodegen" | tee -a "$REPORT/summary.txt"
  exit 1
fi

echo "Generating Xcode project..."
xcodegen generate > "$REPORT/xcodegen.log" 2>&1 || { echo "xcodegen failed, see $REPORT/xcodegen.log" | tee -a "$REPORT/summary.txt"; exit 1; }

echo "Building (this takes a minute)..."
xcodebuild -project FolderPeek.xcodeproj -scheme FolderPeek -configuration Debug -derivedDataPath "$DERIVED" build > "$REPORT/build.log" 2>&1
STATUS=$?
grep -E "error:|warning: .*(deprecated|unused|never)|BUILD (SUCCEEDED|FAILED)" "$REPORT/build.log" | sort -u > "$REPORT/errors.txt"
echo "xcodebuild exit status: $STATUS" >> "$REPORT/summary.txt"
cat "$REPORT/errors.txt" >> "$REPORT/summary.txt"

xcrun swift Tools/uti-check.swift > "$REPORT/uti.txt" 2>&1

if [ $STATUS -eq 0 ]; then
  echo "Build succeeded." | tee -a "$REPORT/summary.txt"
  if [ "$1" == "--install" ]; then
    LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    pluginkit -m -v -p com.apple.quicklook.preview 2>/dev/null | grep -i "com.folderpeek" | grep -o "/.*\.appex" | while read -r EXT; do
      case "$EXT" in
        /Applications/FolderPeek.app/*) ;;
        *)
          echo "Unregistering older copy: $EXT" | tee -a "$REPORT/summary.txt"
          pluginkit -r "$EXT" 2>/dev/null
          "$LSREG" -u "${EXT%%.app/*}.app" 2>/dev/null
          ;;
      esac
    done
    osascript -e 'quit app "FolderPeek"' >/dev/null 2>&1
    sleep 1
    rm -rf /Applications/FolderPeek.app
    cp -R "$APP" /Applications/FolderPeek.app
    open /Applications/FolderPeek.app
    sleep 2
    qlmanage -r >/dev/null 2>&1
    qlmanage -r cache >/dev/null 2>&1
    "$LSREG" -f /Applications/FolderPeek.app 2>/dev/null
    killall Dock 2>/dev/null
    pluginkit -m -v -p com.apple.quicklook.preview 2>/dev/null | grep -i folderpeek >> "$REPORT/summary.txt"
    ./cleanup-duplicates.sh >/dev/null 2>&1
    echo "Installed to /Applications and reset Quick Look." | tee -a "$REPORT/summary.txt"
  else
    echo "Run ./build.sh --install to copy it to /Applications and reset Quick Look."
  fi
else
  echo "Build failed. Details are in $REPORT/errors.txt" | tee -a "$REPORT/summary.txt"
fi
