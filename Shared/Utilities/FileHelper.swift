import Foundation

struct ScanBudget {
    var maxItems: Int = 250_000
    var maxDuration: TimeInterval = 3

    static let standard = ScanBudget()
}

final class FolderScanner {

    private static let keys: Set<URLResourceKey> = [
        .fileSizeKey, .isDirectoryKey, .isSymbolicLinkKey,
        .contentModificationDateKey, .typeIdentifierKey
    ]

    func scan(url: URL, budget: ScanBudget = .standard) -> ScanResult {
        let fm = FileManager.default
        let keyList = Array(Self.keys)

        guard let children = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keyList,
            options: [.skipsHiddenFiles]
        ) else {
            return ScanResult(items: [], statistics: .empty, readError: true)
        }

        var childSizes: [String: Int64] = [:]
        var totalSize: Int64 = 0
        var fileCount = 0
        var folderCount = 0
        var typeBreakdown: [String: Int] = [:]
        var partial = false
        let rootComponents = url.standardizedFileURL.resolvingSymlinksInPath().pathComponents.count
        let deadline = Date().addingTimeInterval(budget.maxDuration)
        var visited = 0

        if let enumerator = fm.enumerator(
            at: url.standardizedFileURL.resolvingSymlinksInPath(),
            includingPropertiesForKeys: keyList,
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) {
            while let fileURL = enumerator.nextObject() as? URL {
                visited += 1
                if visited % 512 == 0, Date() > deadline || visited > budget.maxItems {
                    partial = true
                    break
                }
                let res = try? fileURL.resourceValues(forKeys: Self.keys)
                if res?.isDirectory == true, res?.isSymbolicLink != true {
                    folderCount += 1
                    continue
                }
                fileCount += 1
                let size = Int64(res?.fileSize ?? 0)
                totalSize += size
                typeBreakdown[fileURL.pathExtension.lowercased(), default: 0] += 1
                let components = fileURL.pathComponents
                if components.count > rootComponents {
                    childSizes[components[rootComponents], default: 0] += size
                }
            }
        }

        let items = children.map { child -> FileItem in
            let res = try? child.resourceValues(forKeys: Self.keys)
            let isDir = res?.isDirectory == true && res?.isSymbolicLink != true
            let size = isDir ? (childSizes[child.lastPathComponent] ?? 0) : Int64(res?.fileSize ?? 0)
            return FileItem(
                name: child.lastPathComponent,
                url: child,
                isDirectory: isDir,
                size: size,
                modificationDate: res?.contentModificationDate ?? .distantPast,
                typeIdentifier: res?.typeIdentifier ?? "public.item"
            )
        }

        let stats = FolderStatistics(
            totalSize: totalSize,
            fileCount: fileCount,
            folderCount: folderCount,
            typeBreakdown: typeBreakdown,
            isPartial: partial
        )
        return ScanResult(items: items, statistics: stats, readError: false)
    }

    static func directorySize(at url: URL, budget: ScanBudget = .standard) -> (size: Int64, fileCount: Int, isPartial: Bool) {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isDirectoryKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else { return (0, 0, false) }

        let deadline = Date().addingTimeInterval(budget.maxDuration)
        var size: Int64 = 0
        var files = 0
        var visited = 0
        while let fileURL = enumerator.nextObject() as? URL {
            visited += 1
            if visited % 512 == 0, Date() > deadline || visited > budget.maxItems {
                return (size, files, true)
            }
            if let res = try? fileURL.resourceValues(forKeys: keys), res.isDirectory != true {
                size += Int64(res.fileSize ?? 0)
                files += 1
            }
        }
        return (size, files, false)
    }
}
