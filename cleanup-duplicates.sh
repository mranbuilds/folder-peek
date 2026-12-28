#!/bin/bash
cd "$(dirname "$0")" || exit 1
mkdir -p BuildReports
REPORT="BuildReports/cleanup.txt"
LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
KEEP="/Applications/FolderPeek.app"

echo "FolderPeek cleanup $(date)" > "$REPORT"

{
  "$LSREG" -dump 2>/dev/null | grep -E "^path:.*FolderPeek\.app" | sed -E 's/^path:[[:space:]]+//; s/ \(0x[0-9a-f]+\)$//'
  mdfind "kMDItemCFBundleIdentifier == 'com.folderpeek.app'" 2>/dev/null
  ls -d "$HOME"/Library/Developer/Xcode/DerivedData/*/Build/Products/*/FolderPeek.app 2>/dev/null
} | grep -E "FolderPeek\.app$" | sort -u > /tmp/folderpeek-copies.txt

echo "Copies found:" >> "$REPORT"
cat /tmp/folderpeek-copies.txt >> "$REPORT"

while read -r APPPATH; do
  [ "$APPPATH" == "$KEEP" ] && continue
  for EXT in "$APPPATH"/Contents/PlugIns/*.appex; do
    [ -d "$EXT" ] && pluginkit -r "$EXT" 2>/dev/null
  done
  "$LSREG" -u "$APPPATH" 2>/dev/null
  case "$APPPATH" in
    "$HOME"/Library/Developer/Xcode/DerivedData/*)
      rm -rf "$APPPATH"
      echo "Unregistered and removed build copy: $APPPATH" | tee -a "$REPORT"
      ;;
    *)
      if [ -d "$APPPATH" ]; then
        echo "Unregistered, still on disk: $APPPATH" | tee -a "$REPORT"
      else
        echo "Unregistered stale entry: $APPPATH" | tee -a "$REPORT"
      fi
      ;;
  esac
done < /tmp/folderpeek-copies.txt

"$LSREG" -f "$KEEP" 2>/dev/null
qlmanage -r >/dev/null 2>&1
echo "Registered extensions now:" >> "$REPORT"
pluginkit -m -A -v -p com.apple.quicklook.preview 2>/dev/null | grep -i folderpeek >> "$REPORT"
echo "Done. Close and reopen System Settings to see the result."
