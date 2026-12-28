import Foundation

final class ArchiveNode: Identifiable {
    let id: String
    let name: String
    var isDirectory: Bool
    var entry: ArchiveEntry?
    var children: [ArchiveNode] = []
    var totalSize: Int64 = 0
    var fileCount: Int = 0
    fileprivate var childIndex: [String: ArchiveNode] = [:]

    init(id: String, name: String, isDirectory: Bool) {
        self.id = id
        self.name = name
        self.isDirectory = isDirectory
    }
}

struct ArchiveTreeRow: Identifiable {
    let node: ArchiveNode
    let depth: Int
    var id: String { node.id }
}

struct ArchiveTree {
    let root: ArchiveNode
    let fileCount: Int
    let folderCount: Int
    let totalSize: Int64

    init(entries: [ArchiveEntry]) {
        let root = ArchiveNode(id: "", name: "", isDirectory: true)
        var folders = 0

        for entry in entries {
            let components = entry.path.split(separator: "/").map(String.init).filter { $0 != "." && !$0.isEmpty }
            guard !components.isEmpty else { continue }
            var node = root
            var path = ""
            for (position, component) in components.enumerated() {
                path = path.isEmpty ? component : path + "/" + component
                let isLast = position == components.count - 1
                if let existing = node.childIndex[component] {
                    node = existing
                    if !isLast, !existing.isDirectory {
                        existing.isDirectory = true
                        folders += 1
                    }
                    if isLast {
                        if entry.isDirectory, !existing.isDirectory {
                            existing.isDirectory = true
                            folders += 1
                        }
                        existing.entry = entry
                    }
                } else {
                    let isDirectory = isLast ? entry.isDirectory : true
                    let child = ArchiveNode(id: path, name: component, isDirectory: isDirectory)
                    if isLast { child.entry = entry }
                    if isDirectory { folders += 1 }
                    node.childIndex[component] = child
                    node.children.append(child)
                    node = child
                }
            }
        }

        ArchiveTree.finalize(root)
        self.root = root
        self.folderCount = folders
        self.fileCount = root.fileCount
        self.totalSize = root.totalSize
    }

    private static func finalize(_ root: ArchiveNode) {
        var stack: [(ArchiveNode, Bool)] = [(root, false)]
        while let item = stack.popLast() {
            let (node, visited) = item
            if visited {
                if node.isDirectory {
                    node.totalSize = node.children.reduce(0) { $0 + $1.totalSize }
                    node.fileCount = node.children.reduce(0) { $0 + $1.fileCount }
                    node.children.sort(by: ArchiveTree.order)
                } else {
                    node.totalSize = node.entry?.uncompressedSize ?? 0
                    node.fileCount = 1
                }
                node.childIndex = [:]
            } else {
                stack.append((node, true))
                for child in node.children { stack.append((child, false)) }
            }
        }
    }

    static func order(_ a: ArchiveNode, _ b: ArchiveNode) -> Bool {
        if a.isDirectory != b.isDirectory { return a.isDirectory }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }

    var defaultExpanded: Set<String> {
        var expanded: Set<String> = []
        var level = root.children
        while level.count == 1, let only = level.first, only.isDirectory {
            expanded.insert(only.id)
            level = only.children
        }
        return expanded
    }

    func visibleRows(expanded: Set<String>) -> [ArchiveTreeRow] {
        var rows: [ArchiveTreeRow] = []
        var stack: [(ArchiveNode, Int)] = root.children.reversed().map { ($0, 0) }
        while let item = stack.popLast() {
            let (node, depth) = item
            rows.append(ArchiveTreeRow(node: node, depth: depth))
            if node.isDirectory, expanded.contains(node.id) {
                for child in node.children.reversed() { stack.append((child, depth + 1)) }
            }
        }
        return rows
    }

    func allFolderIDs() -> Set<String> {
        var ids: Set<String> = []
        var stack = root.children
        while let node = stack.popLast(), ids.count < 20_000 {
            if node.isDirectory {
                ids.insert(node.id)
                stack.append(contentsOf: node.children)
            }
        }
        return ids
    }
}
