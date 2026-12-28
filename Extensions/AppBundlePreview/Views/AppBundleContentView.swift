import SwiftUI
import AppKit

struct AppBundleContentView: View {
    let info: AppBundleInfo
    let url: URL

    @State private var showAllFrameworks = false

    private var icon: NSImage {
        let image = NSWorkspace.shared.icon(forFile: url.path)
        image.size = NSSize(width: 256, height: 256)
        return image
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16, alignment: .top), GridItem(.flexible(), spacing: 16, alignment: .top)], alignment: .leading, spacing: 16) {
                    card("General", symbol: "info.circle") { rows(generalRows) }
                    card("Code Signing", symbol: "checkmark.seal") { rows(signingRows) }
                }
                if !info.privacy.isEmpty {
                    card("Privacy Permissions", symbol: "hand.raised") {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(info.privacy) { item in
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title).font(.callout).fontWeight(.medium)
                                    if !item.explanation.isEmpty {
                                        Text(item.explanation)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(3)
                                            .textSelection(.enabled)
                                    }
                                }
                            }
                        }
                    }
                }
                if !info.signing.entitlements.isEmpty {
                    card("Entitlements", symbol: "key") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(entitlementRows.enumerated()), id: \.offset) { _, row in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(row.1)
                                        .font(.callout)
                                    Spacer(minLength: 12)
                                    Text(row.2)
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.trailing)
                                }
                                .help(row.0)
                            }
                        }
                    }
                }
                if !info.plugins.isEmpty || !info.helpers.isEmpty {
                    card("Extensions & Helpers", symbol: "puzzlepiece.extension") {
                        componentList(info.plugins + info.helpers, limit: 40)
                    }
                }
                if !info.frameworks.isEmpty {
                    card("Embedded Frameworks (\(info.frameworks.count))", symbol: "shippingbox") {
                        VStack(alignment: .leading, spacing: 6) {
                            componentList(info.frameworks, limit: showAllFrameworks ? 500 : 12)
                            if info.frameworks.count > 12 {
                                Button(showAllFrameworks ? "Show fewer" : "Show all \(info.frameworks.count)") {
                                    showAllFrameworks.toggle()
                                }
                                .buttonStyle(.link)
                                .font(.caption)
                            }
                        }
                    }
                }
                if !info.urlSchemes.isEmpty || !info.documentTypes.isEmpty || !info.localizations.isEmpty {
                    card("Integration", symbol: "link") { rows(integrationRows) }
                }
            }
            .padding(24)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 18) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 4) {
                Text(info.name)
                    .font(.largeTitle)
                    .fontWeight(.semibold)
                    .textSelection(.enabled)
                Text(versionLine)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                if let identifier = info.bundleIdentifier {
                    Text(identifier)
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                badges.padding(.top, 4)
            }
            Spacer()
        }
    }

    private var versionLine: String {
        switch (info.version, info.build) {
        case let (version?, build?) where version != build: return "Version \(version) (\(build))"
        case let (version?, _): return "Version \(version)"
        case let (nil, build?): return "Build \(build)"
        default: return info.isiOSApp ? "iOS app" : "Application"
        }
    }

    private var badges: some View {
        HStack(spacing: 6) {
            badge(AppBundleInspector.architectureSummary(info.architectures), symbol: "cpu")
            badge(info.signing.kind.rawValue, symbol: info.signing.kind == .unsigned ? "xmark.seal" : "checkmark.seal",
                  tint: [.unsigned, .adHoc].contains(info.signing.kind) ? .orange : .green)
            if info.signing.isSandboxed { badge("Sandboxed", symbol: "shield.lefthalf.filled") }
            if info.isAgent { badge("Menu bar / background", symbol: "menubar.rectangle") }
            if info.isiOSApp { badge("iPhone & iPad app", symbol: "ipad.and.iphone") }
            if info.isCatalyst { badge("Mac Catalyst", symbol: "ipad.and.iphone") }
            if let framework = info.framework { badge(framework, symbol: "square.stack.3d.up") }
        }
    }

    private func badge(_ text: String, symbol: String, tint: Color = .accentColor) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.13))
            .clipShape(Capsule())
    }

    private var generalRows: [(String, String)] {
        var rows: [(String, String)] = []
        if let category = info.category { rows.append(("Category", category)) }
        if let minimum = info.minimumSystem { rows.append(("Requires", minimum.hasPrefix("iOS") ? minimum : "macOS \(minimum)")) }
        if !info.architectures.isEmpty { rows.append(("Architectures", info.architectures.joined(separator: ", "))) }
        rows.append(("Size", (info.sizeIsPartial ? "≥ " : "") + FileItem.formattedSize(info.bundleSize) + " · \(info.fileCount.formatted()) files"))
        if let builtWith = info.builtWith { rows.append(("Built with", builtWith)) }
        if let sdk = info.sdk { rows.append(("SDK", sdk)) }
        if let updater = info.updater { rows.append(("Updates", updater)) }
        if let executable = info.executable { rows.append(("Executable", executable)) }
        if let copyright = info.copyright { rows.append(("Copyright", copyright)) }
        return rows
    }

    private var signingRows: [(String, String)] {
        let signing = info.signing
        var rows: [(String, String)] = [("Type", signing.kind.rawValue)]
        if let authority = signing.authority { rows.append(("Signed by", authority)) }
        if let team = signing.teamIdentifier { rows.append(("Team ID", team)) }
        if let identifier = signing.signingIdentifier { rows.append(("Identifier", identifier)) }
        if let date = signing.timestamp { rows.append(("Signed on", date.formatted(date: .abbreviated, time: .shortened))) }
        if signing.kind != .unsigned {
            rows.append(("Hardened runtime", signing.hardenedRuntime ? "Yes" : "No"))
            rows.append(("App Sandbox", signing.isSandboxed ? "Yes" : "No"))
        }
        return rows
    }

    private var integrationRows: [(String, String)] {
        var rows: [(String, String)] = []
        if !info.urlSchemes.isEmpty { rows.append(("URL schemes", info.urlSchemes.map { "\($0)://" }.joined(separator: ", "))) }
        if !info.documentTypes.isEmpty {
            let shown = info.documentTypes.prefix(10).joined(separator: ", ")
            rows.append(("Opens", info.documentTypes.count > 10 ? shown + " and \(info.documentTypes.count - 10) more" : shown))
        }
        if info.exportedTypes > 0 { rows.append(("Declares", "\(info.exportedTypes) file type\(info.exportedTypes == 1 ? "" : "s")")) }
        if !info.localizations.isEmpty {
            let names = info.localizations.map { Locale.current.localizedString(forIdentifier: $0) ?? $0 }
            let shown = names.prefix(12).joined(separator: ", ")
            rows.append(("Languages", names.count > 12 ? "\(names.count) languages: " + shown + "…" : shown))
        }
        return rows
    }

    private var entitlementRows: [(String, String, String)] {
        info.signing.entitlements.keys.sorted().map { key in
            (key, Self.entitlementName(key), Self.describe(info.signing.entitlements[key]))
        }
    }

    private func rows(_ items: [(String, String)]) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 5) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                GridRow {
                    Text(item.0)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .gridColumnAlignment(.trailing)
                    Text(item.1)
                        .font(.callout)
                        .lineLimit(3)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func componentList(_ components: [EmbeddedComponent], limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(components.prefix(limit)) { component in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(component.name)
                        .font(.callout)
                        .lineLimit(1)
                    if let version = component.version {
                        Text(version)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer(minLength: 8)
                    Text(component.kind)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .help(component.detail ?? component.name)
            }
            if components.count > limit, limit < 500 {
                Text("and \(components.count - limit) more")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func card<Content: View>(_ title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.headline)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(nsColor: .separatorColor), lineWidth: 0.5))
    }

    static func describe(_ value: Any?) -> String {
        switch value {
        case let bool as Bool: return bool ? "Yes" : "No"
        case let string as String: return string
        case let array as [Any]: return array.map { describe($0) }.joined(separator: ", ")
        case let number as NSNumber: return number.stringValue
        case let dictionary as [String: Any]: return "\(dictionary.count) values"
        default: return value.map { "\($0)" } ?? ""
        }
    }

    static func entitlementName(_ key: String) -> String {
        let names = [
            "com.apple.security.app-sandbox": "App Sandbox",
            "com.apple.security.network.client": "Outgoing network connections",
            "com.apple.security.network.server": "Incoming network connections",
            "com.apple.security.files.user-selected.read-only": "User-selected files (read)",
            "com.apple.security.files.user-selected.read-write": "User-selected files (read & write)",
            "com.apple.security.files.downloads.read-write": "Downloads folder",
            "com.apple.security.files.downloads.read-only": "Downloads folder (read)",
            "com.apple.security.files.bookmarks.app-scope": "Security-scoped bookmarks",
            "com.apple.security.files.all": "All files",
            "com.apple.security.assets.pictures.read-write": "Pictures folder",
            "com.apple.security.assets.pictures.read-only": "Pictures folder (read)",
            "com.apple.security.assets.music.read-write": "Music folder",
            "com.apple.security.assets.movies.read-write": "Movies folder",
            "com.apple.security.device.camera": "Camera",
            "com.apple.security.device.audio-input": "Microphone",
            "com.apple.security.device.microphone": "Microphone",
            "com.apple.security.device.usb": "USB devices",
            "com.apple.security.device.bluetooth": "Bluetooth",
            "com.apple.security.device.serial": "Serial ports",
            "com.apple.security.print": "Printing",
            "com.apple.security.personal-information.addressbook": "Contacts",
            "com.apple.security.personal-information.calendars": "Calendars",
            "com.apple.security.personal-information.location": "Location",
            "com.apple.security.personal-information.photos-library": "Photos library",
            "com.apple.security.automation.apple-events": "Apple Events automation",
            "com.apple.security.application-groups": "App groups",
            "com.apple.security.cs.allow-jit": "Allow JIT code",
            "com.apple.security.cs.allow-unsigned-executable-memory": "Unsigned executable memory",
            "com.apple.security.cs.disable-library-validation": "Load third-party libraries",
            "com.apple.security.cs.allow-dyld-environment-variables": "DYLD environment variables",
            "com.apple.security.cs.disable-executable-page-protection": "Executable page protection off",
            "com.apple.security.cs.debugger": "Debugger",
            "com.apple.security.get-task-allow": "Debuggable",
            "com.apple.security.temporary-exception.apple-events": "Apple Events exception",
            "com.apple.developer.team-identifier": "Team identifier",
            "com.apple.application-identifier": "Application identifier",
            "com.apple.developer.icloud-container-identifiers": "iCloud containers",
            "com.apple.developer.icloud-services": "iCloud services",
            "com.apple.developer.ubiquity-kvstore-identifier": "iCloud key-value store",
            "com.apple.developer.aps-environment": "Push notifications",
            "com.apple.developer.associated-domains": "Associated domains",
            "com.apple.developer.applesignin": "Sign in with Apple",
            "com.apple.developer.endpoint-security.client": "Endpoint Security",
            "com.apple.developer.system-extension.install": "Installs system extensions",
            "com.apple.developer.networking.networkextension": "Network extensions",
            "keychain-access-groups": "Keychain groups"
        ]
        return names[key] ?? key
            .replacingOccurrences(of: "com.apple.security.", with: "")
            .replacingOccurrences(of: "com.apple.developer.", with: "")
    }
}
