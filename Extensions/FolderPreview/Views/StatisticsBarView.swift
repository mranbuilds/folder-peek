import SwiftUI

struct StatisticsBarView: View {
    let statistics: FolderStatistics

    var body: some View {
        HStack(spacing: 24) {
            StatBadge(icon: "doc.fill", value: count(statistics.fileCount), label: "Files")
            StatBadge(icon: "folder.fill", value: count(statistics.folderCount), label: "Folders")
            StatBadge(icon: "internaldrive", value: statistics.formattedTotalSize, label: "Total Size")

            Spacer()

            let types = Array(statistics.topTypes.prefix(5))
            if !types.isEmpty {
                HStack(spacing: 4) {
                    ForEach(types.indices, id: \.self) { index in
                        typePill(ext: types[index].extension, count: types[index].count)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
        .help(statistics.isPartial ? "This folder is large, so the totals cover only part of it." : "")
    }

    private func count(_ value: Int) -> String {
        statistics.isPartial ? "≥ \(value)" : "\(value)"
    }

    private func typePill(ext: String, count: Int) -> some View {
        Text("\(ext) (\(count))")
            .font(.system(size: 9, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.accentColor.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}
