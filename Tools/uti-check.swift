import Foundation
import UniformTypeIdentifiers

let extensions = ["tex", "ltx", "sty", "cls", "bib", "md", "markdown", "epub", "app", "zip", "jar", "ipa", "apk", "xpi", "whl", "tar", "gz", "tgz", "xz", "txz", "bz2", "toml", "swift", "py", "ts", "go", "rs", "json", "yaml"]
for ext in extensions {
    let type = UTType(filenameExtension: ext)
    let chain = type.map { t in t.supertypes.map(\.identifier).sorted().prefix(6).joined(separator: ", ") } ?? ""
    print(ext.padding(toLength: 9, withPad: " ", startingAt: 0), type?.identifier ?? "-", "  [", chain, "]")
}
