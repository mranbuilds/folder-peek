import SwiftUI

struct ArchiveContentView: View {
    let archiveName: String
    let listing: ArchiveListing
    let tree: ArchiveTree

    @State private var showTree = true
    @State private var expanded: Set<String>
    @State private var searchText = ""

    private let visibleEntries: [ArchiveEntry]
    private let encryptedCount: Int

    init(archiveName: String, listing: ArchiveListing) {
        self.archiveName = archiveName
        self.listing = listing
        let visible = listing.visibleEntries
        self.visibleEntries = visible
        self.encryptedCount = visible.filter(\.isEncrypted).count
        let tree = ArchiveTree(entries: visible)
        self.tree = tree
        _expanded = State(initialValue: tree.defaultExpanded)
    }

    private var savings: Double? {
        let isPlainTar = listing.format.name == ArchiveFormat.tar.name && listing.format.detail == nil
        guard tree.totalSize > 0, listing.sizeIsExact, !listing.isTruncated, !isPlainTar else { return nil }
        let ratio = 1.0 - Double(listing.fileSize) / Double(tree.totalSize)
        return max(0, ratio)
    }

    private var sizePrefix: String {
        listing.sizeIsExact && !listing.isTruncated ? "" : "≥ "
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            statsBar
            Divider()
            notices
            toolbar
            Divider()
            if visibleEntries.isEmpty {
                PreviewMessageView(symbol: "archivebox", title: "This archive is empty")
            } else if showTree && searchText.isEmpty {
                treeView
            } else {
                flatView
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            Image(systemName: listing.format.symbol)
                .font(.title2)
                .foregroundColor(.orange)

            VStack(alignment: .leading, spacing: 1) {
                Text(archiveName)
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text([listing.format.name, listing.format.detail].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 1) {
                Text(sizePrefix + FileItem.formattedSize(tree.totalSize))
                    .font(.headline)
                    .foregroundColor(.orange)
                Text("uncompressed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var statsBar: some View {
        HStack(spacing: 24) {
            StatBadge(icon: "doc.fill", value: "\(tree.fileCount)", label: "Files", tint: .orange)
            StatBadge(icon: "folder.fill", value: "\(tree.folderCount)", label: "Folders", tint: .orange)
            StatBadge(icon: "internaldrive", value: FileItem.formattedSize(listing.fileSize), label: "Archive Size", tint: .orange)
            if let savings {
                StatBadge(icon: "arrow.down.right.and.arrow.up.left", value: String(format: "%.0f%%", savings * 100), label: "Space Saved", tint: .orange)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private var notices: some View {
        let messages = noticeMessages
        if !messages.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(messages) { message in
                    Label(message.text, systemImage: message.symbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Color.orange.opacity(0.08))
            Divider()
        }
    }

    private var noticeMessages: [ArchiveNotice] {
        var messages: [ArchiveNotice] = []
        if listing.isTruncated {
            messages.append(ArchiveNotice(symbol: "exclamationmark.triangle", text: "Showing the first \(listing.entries.count) entries. The archive is larger than Quick Look can list quickly."))
        }
        if encryptedCount > 0 {
            messages.append(ArchiveNotice(symbol: "lock.fill", text: encryptedCount == 1 ? "1 entry is encrypted." : "\(encryptedCount) entries are encrypted."))
        }
        if listing.hiddenMetadataCount > 0 {
            messages.append(ArchiveNotice(symbol: "eye.slash", text: "\(listing.hiddenMetadataCount) macOS metadata entries (__MACOSX, .DS_Store) are hidden."))
        }
        if let comment = listing.comment?.trimmingCharacters(in: .whitespacesAndNewlines), !comment.isEmpty {
            messages.append(ArchiveNotice(symbol: "text.bubble", text: comment))
        }
        return messages
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Picker("", selection: $showTree) {
                Label("Tree", systemImage: "list.triangle").tag(true)
                Label("Flat", systemImage: "list.bullet").tag(false)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 140)

            if showTree && searchText.isEmpty && tree.folderCount > 0 {
                Button(expanded.isEmpty ? "Expand All" : "Collapse All") {
                    expanded = expanded.isEmpty ? tree.allFolderIDs() : []
                }
                .buttonStyle(.link)
                .font(.caption)
            }

            Spacer()

            Text("\(visibleEntries.count) entries")
                .font(.caption)
                .foregroundStyle(.secondary)

            FilterField(text: $searchText)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var treeView: some View {
        let rows = tree.visibleRows(expanded: expanded)
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    treeRow(row)
                        .alternatingRowBackground(index)
                }
            }
        }
    }

    private func treeRow(_ row: ArchiveTreeRow) -> some View {
        let node = row.node
        let isOpen = expanded.contains(node.id)
        return HStack(spacing: 6) {
            Spacer().frame(width: CGFloat(row.depth) * 16)

            Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 10)
                .opacity(node.isDirectory && !node.children.isEmpty ? 1 : 0)

            Image(systemName: icon(for: node))
                .font(.caption)
                .foregroundColor(node.isDirectory ? .blue : .secondary)
                .frame(width: 16)

            Text(node.name)
                .lineLimit(1)
                .truncationMode(.middle)

            if let target = node.entry?.linkTarget {
                Text("→ \(target)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            if node.entry?.isEncrypted == true {
                Image(systemName: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if node.isDirectory {
                Text("\(node.fileCount) files")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Text(FileItem.formattedSize(node.totalSize))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(node.isDirectory ? HierarchicalShapeStyle.tertiary : HierarchicalShapeStyle.secondary)
                .frame(width: 80, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            guard node.isDirectory else { return }
            if isOpen { expanded.remove(node.id) } else { expanded.insert(node.id) }
        }
    }

    private func icon(for node: ArchiveNode) -> String {
        if node.entry?.isSymlink == true { return "arrow.turn.up.right" }
        let ext = (node.name as NSString).pathExtension.lowercased()
        return FileItem.iconSystemName(forExtension: ext, isDirectory: node.isDirectory)
    }

    private var flatEntries: [ArchiveEntry] {
        let files = visibleEntries.filter { !$0.isDirectory }
        let filtered = searchText.isEmpty ? files : files.filter { $0.path.localizedCaseInsensitiveContains(searchText) }
        return filtered.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    private var flatView: some View {
        let entries = flatEntries
        return Group {
            if entries.isEmpty {
                PreviewMessageView(symbol: "magnifyingglass", title: "No matching files")
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            HStack(spacing: 8) {
                                Image(systemName: FileItem.iconSystemName(forExtension: entry.fileExtension, isDirectory: false))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .frame(width: 16)

                                Text(entry.path)
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                if entry.isEncrypted {
                                    Image(systemName: "lock.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if let date = entry.modificationDate {
                                    Text(FileItem.formattedDate(date))
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                        .frame(width: 130, alignment: .trailing)
                                }

                                Text(FileItem.formattedSize(entry.uncompressedSize))
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 80, alignment: .trailing)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 4)
                            .alternatingRowBackground(index)
                        }
                    }
                }
            }
        }
    }
}

struct ArchiveNotice: Identifiable {
    let symbol: String
    let text: String
    var id: String { text }
}
