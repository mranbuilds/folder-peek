import Foundation

struct FolderStatistics {
    let totalSize: Int64
    let fileCount: Int
    let folderCount: Int
    let typeBreakdown: [String: Int]
    let isPartial: Bool

    static let empty = FolderStatistics(
        totalSize: 0, fileCount: 0, folderCount: 0, typeBreakdown: [:], isPartial: false
    )

    var formattedTotalSize: String {
        (isPartial ? "≥ " : "") + FileItem.formattedSize(totalSize)
    }

    var totalItemCount: Int {
        fileCount + folderCount
    }

    var topTypes: [(extension: String, count: Int)] {
        typeBreakdown
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(8)
            .map { (extension: $0.key.isEmpty ? "No extension" : ".\($0.key)", count: $0.value) }
    }
}

struct ScanResult {
    let items: [FileItem]
    let statistics: FolderStatistics
    let readError: Bool
}
