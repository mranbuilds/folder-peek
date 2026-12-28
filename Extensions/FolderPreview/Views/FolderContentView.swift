import SwiftUI

enum SortField: String, CaseIterable {
    case name = "Name"
    case size = "Size"
    case date = "Date"
    case kind = "Kind"
}

enum SortDirection {
    case ascending, descending
    mutating func toggle() {
        self = (self == .ascending) ? .descending : .ascending
    }
}

struct FolderContentView: View {
    let folderName: String
    let folderURL: URL
    let items: [FileItem]
    let statistics: FolderStatistics

    @State private var sortField: SortField = .name
    @State private var sortDirection: SortDirection = .ascending
    @State private var searchText: String = ""

    private var filteredItems: [FileItem] {
        let base = searchText.isEmpty
            ? items
            : items.filter { $0.name.localizedCaseInsensitiveContains(searchText) }

        return base.sorted { a, b in
            let result: Bool
            switch sortField {
            case .name:
                result = a.name.localizedStandardCompare(b.name) == .orderedAscending
            case .size:
                if a.size == b.size { return a.name.localizedStandardCompare(b.name) == .orderedAscending }
                result = a.size < b.size
            case .date:
                if a.modificationDate == b.modificationDate { return a.name.localizedStandardCompare(b.name) == .orderedAscending }
                result = a.modificationDate < b.modificationDate
            case .kind:
                let order = a.kindDescription.localizedStandardCompare(b.kindDescription)
                if order == .orderedSame { return a.name.localizedStandardCompare(b.name) == .orderedAscending }
                result = order == .orderedAscending
            }
            return sortDirection == .ascending ? result : !result
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerBar

            Divider()

            // Statistics bar
            StatisticsBarView(statistics: statistics)

            Divider()

            // Sort & search bar
            sortSearchBar

            Divider()

            // File listing
            if filteredItems.isEmpty {
                emptyState
            } else {
                fileList
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "folder.fill")
                .font(.title2)
                .foregroundColor(.blue)

            VStack(alignment: .leading, spacing: 1) {
                Text(folderName)
                    .font(.headline)
                    .lineLimit(1)
                Text(folderURL.deletingLastPathComponent().path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 1) {
                Text(statistics.formattedTotalSize)
                    .font(.headline)
                    .foregroundColor(.blue)
                Text("\(statistics.totalItemCount) items")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Sort & Search

    private var sortSearchBar: some View {
        HStack(spacing: 8) {
            ForEach(SortField.allCases, id: \.self) { field in
                Button(action: {
                    if sortField == field {
                        sortDirection.toggle()
                    } else {
                        sortField = field
                        sortDirection = .ascending
                    }
                }) {
                    HStack(spacing: 3) {
                        Text(field.rawValue)
                            .font(.caption)
                        if sortField == field {
                            Image(systemName: sortDirection == .ascending
                                  ? "chevron.up" : "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(sortField == field ? Color.accentColor.opacity(0.15) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }

            Spacer()

            FilterField(text: $searchText, width: 120)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - File list

    private var fileList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                    FileRowView(item: item)
                        .alternatingRowBackground(index)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: "folder")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text(searchText.isEmpty ? "Empty folder" : "No matching files")
                .font(.title3)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
