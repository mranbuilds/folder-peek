# FolderPeek

![FolderPeek: press Space on a file in Finder to preview it](demo.gif)

*A drawing that shows how it works, not a screen recording.*

Quick Look previews on macOS for things Finder can't show well: folders, archives, code, Markdown, LaTeX, e-books and app bundles. Select a file in Finder and press **Space**.

## What it previews

| Extension | What you see |
|---|---|
| Folder | Contents, sizes and a breakdown by file type |
| Archive | ZIP (including ZIP64, JAR, IPA, APK), TAR, tar.gz, tar.xz, gzip and xz, browsed without extracting |
| Code | Syntax highlighting with light and dark themes |
| Markdown | Rendered text with highlighted code, math, tables and front matter |
| LaTeX and BibTeX | Readable `.tex` documents with typeset math, and searchable `.bib` libraries |
| EPUB | Cover, metadata, table of contents, word count and reading time |
| App bundle | Version, architectures, code signing, entitlements, privacy permissions and frameworks |

## Requirements

- macOS 15 or later
- Xcode 16 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Build and install

```bash
git clone https://github.com/mranbuilds/folder-peek.git
cd folder-peek
./build.sh --install
```

`--install` replaces `/Applications/FolderPeek.app`, unregisters other copies of the extensions, resets Quick Look and restarts the Dock. It also runs `cleanup-duplicates.sh`, which deletes FolderPeek builds in Xcode's DerivedData folder. Run `./build.sh` without the flag to build only.

## Turn on the extensions

1. Open **System Settings → General → Login Items & Extensions**.
2. Click **Quick Look**.
3. Turn on the FolderPeek extensions you want.

## Bundled libraries

[highlight.js](https://highlightjs.org), [marked](https://marked.js.org) and [KaTeX](https://katex.org).
