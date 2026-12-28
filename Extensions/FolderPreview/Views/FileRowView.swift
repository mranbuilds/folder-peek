import SwiftUI
import AppKit

struct FileRowView: View {
    let item: FileItem

    var body: some View {
        HStack(spacing: 10) {
            fileIcon
                .frame(width: 20, height: 20)

            Text(item.name)
                .font(.system(.body, design: .default))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(item.kindDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 100, alignment: .trailing)
                .lineLimit(1)

            Text(FileItem.formattedDate(item.modificationDate))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 130, alignment: .trailing)

            Text(FileItem.formattedSize(item.size))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 80, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 5)
    }

    @ViewBuilder
    private var fileIcon: some View {
        if let url = item.url {
            NSWorkspaceIconView(url: url)
        } else {
            Image(systemName: item.iconSystemName)
                .foregroundColor(item.isDirectory ? .blue : .secondary)
        }
    }
}

struct NSWorkspaceIconView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> NSImageView {
        let imageView = NSImageView()
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.image = icon()
        return imageView
    }

    func updateNSView(_ nsView: NSImageView, context: Context) {
        nsView.image = icon()
    }

    private func icon() -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 20, height: 20)
        return icon
    }
}
