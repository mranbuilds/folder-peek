import SwiftUI

struct ContentView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                headerSection
                Divider().padding(.horizontal, 32)
                extensionsSection
                Divider().padding(.horizontal, 32)
                setupSection
            }
            .padding(.bottom, 32)
        }
        .frame(width: 640, height: 760)
        .background(.background)
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "eye.fill")
                .font(.system(size: 56))
                .foregroundStyle(.linearGradient(
                    colors: [.blue, .purple],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .padding(.top, 40)

            Text("FolderPeek")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("Quick Look previews for folders, archives, code, Markdown, LaTeX, books & apps")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 32)
    }

    // MARK: - Extensions

    private var extensionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Included Extensions")
                .font(.title2)
                .fontWeight(.semibold)
                .padding(.top, 24)

            extensionRow(
                icon: "folder.fill",
                color: .blue,
                title: "Folder Preview",
                description: "Folder contents, sizes, and a file type breakdown, even for very large folders."
            )
            extensionRow(
                icon: "doc.zipper",
                color: .orange,
                title: "Archive Preview",
                description: "Browse ZIP (including ZIP64, JAR, IPA, APK), TAR, tar.gz, tar.xz, gzip and xz files without extracting."
            )
            extensionRow(
                icon: "chevron.left.forwardslash.chevron.right",
                color: .green,
                title: "Code Preview",
                description: "Syntax highlighting for 190+ languages, with light and dark themes."
            )
            extensionRow(
                icon: "doc.richtext",
                color: .purple,
                title: "Markdown Preview",
                description: "Rendered Markdown with highlighted code blocks, math, tables and front matter."
            )
            extensionRow(
                icon: "function",
                color: .teal,
                title: "LaTeX & BibTeX Preview",
                description: "A readable rendering of .tex documents with typeset math, plus searchable .bib libraries."
            )
            extensionRow(
                icon: "book.closed.fill",
                color: .indigo,
                title: "EPUB Preview",
                description: "Cover, metadata, table of contents, word count and reading time for e-books."
            )
            extensionRow(
                icon: "app.badge.checkmark",
                color: .pink,
                title: "App Bundle Preview",
                description: "Version, architectures, code signing, entitlements, privacy permissions and embedded frameworks."
            )
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 24)
    }

    private func extensionRow(icon: String, color: Color, title: String, description: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Setup

    private var setupSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("How to Enable")
                .font(.title2)
                .fontWeight(.semibold)
                .padding(.top, 24)

            setupStep(number: 1, text: "Open **System Settings** on your Mac")
            setupStep(number: 2, text: "Navigate to **General → Login Items & Extensions**")
            setupStep(number: 3, text: "Click **Quick Look** under Extensions")
            setupStep(number: 4, text: "Toggle on each FolderPeek extension you want")
            setupStep(number: 5, text: "Select any folder or file in Finder and press **Space**")

            HStack {
                Spacer()
                Button("Open System Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                Spacer()
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 24)
    }

    private func setupStep(number: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Color.accentColor)
                .clipShape(Circle())

            Text(LocalizedStringKey(text))
                .font(.body)

            Spacer()
        }
    }
}

#Preview {
    ContentView()
}
