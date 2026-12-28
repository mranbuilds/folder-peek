import SwiftUI
import AppKit

struct EPUBContentView: View {
    let book: EPUBBook
    let fileName: String

    @State private var showFullDescription = false

    private var cover: NSImage? {
        book.coverImage.flatMap(NSImage.init(data:))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 24) {
                    coverView
                    VStack(alignment: .leading, spacing: 10) {
                        titleBlock
                        badges
                        metadataGrid
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                statsRow

                if let description = book.description, !description.isEmpty {
                    section("Description") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(description)
                                .font(.body)
                                .lineSpacing(2)
                                .lineLimit(showFullDescription ? nil : 8)
                                .textSelection(.enabled)
                            if description.count > 600 {
                                Button(showFullDescription ? "Show less" : "Show more") {
                                    showFullDescription.toggle()
                                }
                                .buttonStyle(.link)
                                .font(.caption)
                            }
                        }
                    }
                }

                if !book.toc.isEmpty {
                    section("Contents") {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(book.toc.prefix(400)) { item in
                                HStack(spacing: 0) {
                                    Spacer().frame(width: CGFloat(min(item.depth, 6)) * 18)
                                    Text(item.title)
                                        .font(item.depth == 0 ? .body : .callout)
                                        .foregroundStyle(item.depth == 0 ? HierarchicalShapeStyle.primary : HierarchicalShapeStyle.secondary)
                                        .lineLimit(2)
                                    Spacer()
                                }
                                .padding(.vertical, 4)
                                .padding(.horizontal, 8)
                                .alternatingRowBackground(item.id)
                            }
                            if book.toc.count > 400 {
                                Text("\(book.toc.count - 400) more entries")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .padding(8)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    @ViewBuilder
    private var coverView: some View {
        if let cover {
            Image(nsImage: cover)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: 200, maxHeight: 300)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(LinearGradient(colors: [Color.indigo.opacity(0.75), Color.purple.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
                VStack(spacing: 10) {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 34))
                    Text(book.title)
                        .font(.system(.callout, design: .serif))
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)
                        .lineLimit(5)
                }
                .foregroundColor(.white)
                .padding(14)
            }
            .frame(width: 170, height: 250)
            .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(book.title)
                .font(.system(.title, design: .serif))
                .fontWeight(.semibold)
                .textSelection(.enabled)
            if let subtitle = book.subtitle {
                Text(subtitle)
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(.secondary)
            }
            if !book.authors.isEmpty {
                Text(book.authors.map(\.name).joined(separator: ", "))
                    .font(.title3)
            }
            if let series = book.series {
                Text(book.seriesIndex.map { "\(series), book \(Self.trimIndex($0))" } ?? series)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var badges: some View {
        HStack(spacing: 6) {
            if !book.version.isEmpty { badge("EPUB \(book.version)", symbol: "book") }
            ForEach(book.languages.prefix(3), id: \.self) { language in
                badge(Self.languageName(language), symbol: "globe")
            }
            if book.isFixedLayout { badge("Fixed layout", symbol: "rectangle.portrait") }
            if book.isProtected { badge("DRM protected", symbol: "lock.fill", tint: .orange) }
        }
    }

    private func badge(_ text: String, symbol: String, tint: Color = .accentColor) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.12))
            .clipShape(Capsule())
    }

    private var metadataRows: [(String, String)] {
        var rows: [(String, String)] = []
        if let publisher = book.publisher { rows.append(("Publisher", publisher)) }
        if let date = book.date { rows.append(("Published", Self.formatDate(date))) }
        if let isbn = book.isbn { rows.append(("ISBN", isbn)) } else if let identifier = book.identifier { rows.append(("Identifier", identifier)) }
        let others = Dictionary(grouping: book.otherContributors) { $0.roleDescription ?? "Contributor" }
        for role in others.keys.sorted() {
            rows.append((role, others[role]!.map(\.name).joined(separator: ", ")))
        }
        if !book.subjects.isEmpty { rows.append(("Subjects", book.subjects.prefix(8).joined(separator: " · "))) }
        if let rights = book.rights { rows.append(("Rights", rights)) }
        return rows
    }

    private var metadataGrid: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 5) {
            ForEach(Array(metadataRows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    Text(row.0)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .gridColumnAlignment(.trailing)
                    Text(row.1)
                        .font(.callout)
                        .lineLimit(3)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.top, 4)
    }

    private var statsRow: some View {
        HStack(spacing: 24) {
            StatBadge(icon: "list.number", value: "\(book.chapterCount)", label: "Spine items", tint: .indigo)
            if book.wordCount > 0 {
                StatBadge(icon: "text.word.spacing", value: (book.wordCountIsPartial ? "≥ " : "") + book.wordCount.formatted(), label: "Words", tint: .indigo)
                StatBadge(icon: "clock", value: Self.formatMinutes(book.readingMinutes), label: "Reading time", tint: .indigo)
            }
            StatBadge(icon: "photo", value: "\(book.imageCount)", label: "Images", tint: .indigo)
            if book.fontCount > 0 {
                StatBadge(icon: "textformat", value: "\(book.fontCount)", label: "Fonts", tint: .indigo)
            }
            StatBadge(icon: "internaldrive", value: FileItem.formattedSize(book.fileSize), label: "File size", tint: .indigo)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            content()
        }
    }

    static func trimIndex(_ value: String) -> String {
        if let number = Double(value), number == number.rounded() { return String(Int(number)) }
        return value
    }

    static func languageName(_ code: String) -> String {
        Locale.current.localizedString(forIdentifier: code) ?? code
    }

    static func formatDate(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        let formats = ["yyyy-MM-dd'T'HH:mm:ssZ", "yyyy-MM-dd'T'HH:mm:ss'Z'", "yyyy-MM-dd", "yyyy-MM", "yyyy"]
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        for format in formats {
            parser.dateFormat = format
            if let date = parser.date(from: trimmed) {
                let output = DateFormatter()
                switch format {
                case "yyyy": return trimmed
                case "yyyy-MM": output.setLocalizedDateFormatFromTemplate("MMMM yyyy")
                default: output.dateStyle = .long
                }
                return output.string(from: date)
            }
        }
        return trimmed
    }

    static func formatMinutes(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }
}
