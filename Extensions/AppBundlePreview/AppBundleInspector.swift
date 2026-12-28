import Foundation
import Security

struct EmbeddedComponent: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let kind: String
    let version: String?
    let detail: String?
}

struct PrivacyUsage: Identifiable, Hashable {
    var id: String { key }
    let key: String
    let title: String
    let explanation: String
}

struct SigningInfo {
    enum Kind: String {
        case appStore = "Mac App Store"
        case developerID = "Developer ID"
        case development = "Development"
        case apple = "Apple"
        case adHoc = "Ad hoc"
        case unsigned = "Not signed"
        case other = "Signed"
    }

    var kind: Kind = .unsigned
    var authority: String?
    var teamIdentifier: String?
    var signingIdentifier: String?
    var timestamp: Date?
    var hardenedRuntime = false
    var entitlements: [String: Any] = [:]

    var isSandboxed: Bool { entitlements["com.apple.security.app-sandbox"] as? Bool == true }
}

struct AppBundleInfo {
    var name = ""
    var bundleIdentifier: String?
    var version: String?
    var build: String?
    var minimumSystem: String?
    var category: String?
    var copyright: String?
    var executable: String?
    var architectures: [String] = []
    var builtWith: String?
    var sdk: String?
    var isAgent = false
    var isCatalyst = false
    var isiOSApp = false
    var framework: String?
    var updater: String?
    var urlSchemes: [String] = []
    var documentTypes: [String] = []
    var exportedTypes = 0
    var privacy: [PrivacyUsage] = []
    var frameworks: [EmbeddedComponent] = []
    var plugins: [EmbeddedComponent] = []
    var helpers: [EmbeddedComponent] = []
    var localizations: [String] = []
    var signing = SigningInfo()
    var bundleSize: Int64 = 0
    var fileCount = 0
    var sizeIsPartial = false
}

enum AppBundleInspector {

    static func inspect(url: URL) -> AppBundleInfo {
        var info = AppBundleInfo()
        let contents = url.appendingPathComponent("Contents")
        let wrapped = url.appendingPathComponent("Wrapper")
        var infoPlistURL = contents.appendingPathComponent("Info.plist")
        var executableDirectory = contents.appendingPathComponent("MacOS")

        if !FileManager.default.fileExists(atPath: infoPlistURL.path) {
            if let inner = (try? FileManager.default.contentsOfDirectory(at: wrapped, includingPropertiesForKeys: nil))?.first(where: { $0.pathExtension == "app" }) {
                infoPlistURL = inner.appendingPathComponent("Info.plist")
                executableDirectory = inner
                info.isiOSApp = true
            } else if FileManager.default.fileExists(atPath: url.appendingPathComponent("Info.plist").path) {
                infoPlistURL = url.appendingPathComponent("Info.plist")
                executableDirectory = url
                info.isiOSApp = true
            }
        }

        let plist = (NSDictionary(contentsOf: infoPlistURL) as? [String: Any]) ?? [:]
        info.name = (plist["CFBundleDisplayName"] as? String) ?? (plist["CFBundleName"] as? String) ?? url.deletingPathExtension().lastPathComponent
        info.bundleIdentifier = plist["CFBundleIdentifier"] as? String
        info.version = plist["CFBundleShortVersionString"] as? String
        info.build = plist["CFBundleVersion"] as? String
        info.minimumSystem = (plist["LSMinimumSystemVersion"] as? String) ?? (plist["MinimumOSVersion"] as? String).map { "iOS \($0)" }
        info.category = (plist["LSApplicationCategoryType"] as? String).map(categoryName)
        info.copyright = plist["NSHumanReadableCopyright"] as? String
        info.executable = plist["CFBundleExecutable"] as? String
        info.isAgent = (plist["LSUIElement"] as? Bool) == true || (plist["LSUIElement"] as? String) == "1" || (plist["LSBackgroundOnly"] as? Bool) == true
        info.isCatalyst = !info.isiOSApp && plist["UIDeviceFamily"] != nil
        if let xcode = plist["DTXcode"] as? String { info.builtWith = "Xcode " + xcodeVersion(xcode) + ((plist["DTXcodeBuild"] as? String).map { " (\($0))" } ?? "") }
        info.sdk = plist["DTSDKName"] as? String
        if plist["SUFeedURL"] != nil || plist["SUPublicEDKey"] != nil || plist["SUPublicDSAKeyFile"] != nil { info.updater = "Sparkle" }

        if let urlTypes = plist["CFBundleURLTypes"] as? [[String: Any]] {
            info.urlSchemes = urlTypes.flatMap { ($0["CFBundleURLSchemes"] as? [String]) ?? [] }
        }
        if let documentTypes = plist["CFBundleDocumentTypes"] as? [[String: Any]] {
            info.documentTypes = documentTypes.compactMap { type -> String? in
                if let name = type["CFBundleTypeName"] as? String { return name }
                if let identifier = (type["LSItemContentTypes"] as? [String])?.first { return identifier }
                if let ext = (type["CFBundleTypeExtensions"] as? [String])?.first { return ".\(ext)" }
                return nil
            }
        }
        info.exportedTypes = (plist["UTExportedTypeDeclarations"] as? [Any])?.count ?? 0

        info.privacy = plist.keys
            .filter { $0.hasSuffix("UsageDescription") }
            .sorted()
            .map { PrivacyUsage(key: $0, title: privacyTitle($0), explanation: (plist[$0] as? String) ?? "") }

        if let executable = info.executable {
            info.architectures = architectures(of: executableDirectory.appendingPathComponent(executable))
        }

        let frameworksURL = contents.appendingPathComponent("Frameworks")
        info.frameworks = components(in: frameworksURL, extensions: ["framework", "dylib"])
        let names = Set(info.frameworks.map(\.name))
        if names.contains("Electron Framework") { info.framework = "Electron" }
        else if names.contains("FlutterMacOS") { info.framework = "Flutter" }
        else if names.contains(where: { $0.hasPrefix("Qt") }) { info.framework = "Qt" }
        else if names.contains("Chromium Embedded Framework") { info.framework = "Chromium Embedded" }
        else if names.contains(where: { $0.hasPrefix("libmono") || $0.hasPrefix("Xamarin") }) { info.framework = ".NET / Xamarin" }
        else if FileManager.default.fileExists(atPath: contents.appendingPathComponent("Resources/app.nw").path) { info.framework = "NW.js" }
        if names.contains("Sparkle") { info.updater = "Sparkle" }

        info.plugins = components(in: contents.appendingPathComponent("PlugIns"), extensions: ["appex", "bundle", "plugin", "qlgenerator", "mdimporter"])
        info.helpers =
            components(in: contents.appendingPathComponent("Library/LoginItems"), extensions: ["app"], kind: "Login item") +
            components(in: contents.appendingPathComponent("Library/LaunchServices"), extensions: nil, kind: "Privileged helper") +
            components(in: contents.appendingPathComponent("XPCServices"), extensions: ["xpc"], kind: "XPC service") +
            components(in: contents.appendingPathComponent("Library/SystemExtensions"), extensions: ["systemextension"], kind: "System extension") +
            components(in: contents.appendingPathComponent("Library/QuickLook"), extensions: ["qlgenerator"], kind: "Quick Look generator") +
            components(in: contents.appendingPathComponent("Library/Spotlight"), extensions: ["mdimporter"], kind: "Spotlight importer") +
            components(in: contents.appendingPathComponent("Library/LaunchAgents"), extensions: ["plist"], kind: "Launch agent") +
            components(in: contents.appendingPathComponent("Helpers"), extensions: ["app"], kind: "Helper app")

        let resources = info.isiOSApp ? executableDirectory : contents.appendingPathComponent("Resources")
        info.localizations = ((try? FileManager.default.contentsOfDirectory(atPath: resources.path)) ?? [])
            .filter { $0.hasSuffix(".lproj") }
            .map { String($0.dropLast(6)) }
            .filter { $0 != "Base" }
            .sorted()

        info.signing = signing(of: url)

        let size = FolderScanner.directorySize(at: url, budget: ScanBudget(maxItems: 400_000, maxDuration: 2.5))
        info.bundleSize = size.size
        info.fileCount = size.fileCount
        info.sizeIsPartial = size.isPartial
        return info
    }

    static func architectures(of executable: URL) -> [String] {
        guard let handle = try? FileHandle(forReadingFrom: executable) else { return [] }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 4096) else { return [] }
        let bytes = ByteView(data: head)
        guard let magicBE = bytes.u32BigEndian(0) else { return [] }

        switch magicBE {
        case 0xCAFEBABE, 0xCAFEBABF:
            guard let count = bytes.u32BigEndian(4), count > 0, count < 32 else { return [] }
            let stride = magicBE == 0xCAFEBABF ? 32 : 20
            return (0..<Int(count)).compactMap { index -> String? in
                let offset = 8 + index * stride
                guard let cpu = bytes.u32BigEndian(offset), let sub = bytes.u32BigEndian(offset + 4) else { return nil }
                return cpuName(cpu, sub)
            }
        default:
            guard let magicLE = bytes.u32(0), magicLE == 0xFEEDFACF || magicLE == 0xFEEDFACE,
                  let cpu = bytes.u32(4), let sub = bytes.u32(8) else { return [] }
            return [cpuName(cpu, sub)]
        }
    }

    private static func cpuName(_ cpu: UInt32, _ subtype: UInt32) -> String {
        let sub = subtype & 0x00FF_FFFF
        switch cpu {
        case 0x0100_0007: return sub == 8 ? "x86_64h" : "x86_64"
        case 0x0100_000C: return sub == 2 ? "arm64e" : "arm64"
        case 0x0200_000C: return "arm64_32"
        case 7: return "i386"
        case 12: return "arm"
        case 18: return "ppc"
        case 0x0100_0012: return "ppc64"
        default: return String(format: "cpu 0x%X", cpu)
        }
    }

    static func architectureSummary(_ architectures: [String]) -> String {
        let hasARM = architectures.contains { $0.hasPrefix("arm64") }
        let hasIntel = architectures.contains { $0.hasPrefix("x86_64") }
        if hasARM && hasIntel { return "Universal" }
        if hasARM { return "Apple silicon" }
        if hasIntel { return "Intel" }
        return architectures.isEmpty ? "Unknown" : architectures.joined(separator: ", ")
    }

    private static func components(in directory: URL, extensions: Set<String>?, kind fixedKind: String? = nil) -> [EmbeddedComponent] {
        guard let items = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return [] }
        return items
            .filter { extensions == nil || extensions!.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { item -> EmbeddedComponent in
                let ext = item.pathExtension.lowercased()
                let plistURL = [
                    item.appendingPathComponent("Contents/Info.plist"),
                    item.appendingPathComponent("Resources/Info.plist"),
                    item.appendingPathComponent("Versions/Current/Resources/Info.plist"),
                    item.appendingPathComponent("Info.plist")
                ].first { FileManager.default.fileExists(atPath: $0.path) }
                let plist = plistURL.flatMap { NSDictionary(contentsOf: $0) as? [String: Any] } ?? [:]
                let version = (plist["CFBundleShortVersionString"] as? String) ?? (plist["CFBundleVersion"] as? String)
                var kind = fixedKind ?? kindName(for: ext)
                var detail = plist["CFBundleIdentifier"] as? String
                if ext == "appex", let attributes = plist["NSExtension"] as? [String: Any] {
                    if let point = attributes["NSExtensionPointIdentifier"] as? String {
                        kind = extensionPointName(point)
                    } else if let point = (plist["EXAppExtensionAttributes"] as? [String: Any])?["EXExtensionPointIdentifier"] as? String {
                        kind = extensionPointName(point)
                    }
                } else if ext == "appex", let point = (plist["EXAppExtensionAttributes"] as? [String: Any])?["EXExtensionPointIdentifier"] as? String {
                    kind = extensionPointName(point)
                }
                if ext == "plist", fixedKind == "Launch agent" {
                    detail = (NSDictionary(contentsOf: item) as? [String: Any])?["Label"] as? String
                }
                let name = ext.isEmpty ? item.lastPathComponent : item.deletingPathExtension().lastPathComponent
                return EmbeddedComponent(name: name, kind: kind, version: version, detail: detail)
            }
    }

    private static func kindName(for ext: String) -> String {
        switch ext {
        case "framework": return "Framework"
        case "dylib": return "Library"
        case "appex": return "App extension"
        case "bundle", "plugin": return "Plug-in"
        case "qlgenerator": return "Quick Look generator"
        case "mdimporter": return "Spotlight importer"
        default: return ext.isEmpty ? "Item" : ext
        }
    }

    static func extensionPointName(_ identifier: String) -> String {
        let names = [
            "com.apple.quicklook.preview": "Quick Look preview",
            "com.apple.quicklook.thumbnail": "Quick Look thumbnail",
            "com.apple.share-services": "Share",
            "com.apple.widgetkit-extension": "Widget",
            "com.apple.widget-extension": "Today widget",
            "com.apple.FinderSync": "Finder extension",
            "com.apple.Safari.web-extension": "Safari web extension",
            "com.apple.Safari.extension": "Safari extension",
            "com.apple.Safari.content-blocker": "Safari content blocker",
            "com.apple.services": "Action",
            "com.apple.ui-services": "Action",
            "com.apple.fileprovider-nonui": "File Provider",
            "com.apple.fileprovider-actionsui": "File Provider actions",
            "com.apple.intents-service": "Siri intents",
            "com.apple.appintents-extension": "App Intents",
            "com.apple.spotlight.import": "Spotlight importer",
            "com.apple.spotlight.index": "Spotlight index",
            "com.apple.usernotifications.content-extension": "Notification content",
            "com.apple.usernotifications.service": "Notification service",
            "com.apple.photo-editing": "Photo editing",
            "com.apple.broadcast-services-upload": "Broadcast",
            "com.apple.networkextension.packet-tunnel": "VPN",
            "com.apple.authentication-services-credential-provider-ui": "Password AutoFill",
            "com.apple.dt.Xcode.extension.source-editor": "Xcode source editor",
            "com.apple.screensaver": "Screen saver",
            "com.apple.message-payload-provider": "iMessage app",
            "com.apple.mail-extension": "Mail extension"
        ]
        return names[identifier] ?? identifier.replacingOccurrences(of: "com.apple.", with: "")
    }

    private static func signing(of url: URL) -> SigningInfo {
        var result = SigningInfo()
        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &staticCode) == errSecSuccess, let code = staticCode else { return result }
        var rawInfo: CFDictionary?
        let flags = SecCSFlags(rawValue: SecCSFlags.RawValue(kSecCSSigningInformation) | SecCSFlags.RawValue(kSecCSRequirementInformation))
        guard SecCodeCopySigningInformation(code, flags, &rawInfo) == errSecSuccess,
              let info = rawInfo as? [String: Any] else { return result }

        result.signingIdentifier = info[kSecCodeInfoIdentifier as String] as? String
        result.teamIdentifier = info[kSecCodeInfoTeamIdentifier as String] as? String
        result.timestamp = (info[kSecCodeInfoTimestamp as String] as? Date) ?? (info[kSecCodeInfoTime as String] as? Date)
        if let entitlements = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any] {
            result.entitlements = entitlements
        }
        let codeFlags = (info[kSecCodeInfoFlags as String] as? NSNumber)?.uint32Value ?? 0
        result.hardenedRuntime = codeFlags & 0x10000 != 0

        let certificates = (info[kSecCodeInfoCertificates as String] as? [SecCertificate]) ?? []
        let summaries = certificates.compactMap { SecCertificateCopySubjectSummary($0) as String? }
        result.authority = summaries.first

        if codeFlags & 0x2 != 0 || (certificates.isEmpty && result.signingIdentifier != nil) {
            result.kind = .adHoc
        } else if result.signingIdentifier == nil && certificates.isEmpty {
            result.kind = .unsigned
        } else if let leaf = summaries.first {
            if leaf.hasPrefix("Developer ID Application") { result.kind = .developerID }
            else if leaf.hasPrefix("Apple Mac OS Application Signing") || leaf.hasPrefix("Apple iPhone OS Application Signing") || leaf.contains("Mac App Store") { result.kind = .appStore }
            else if leaf.hasPrefix("Apple Development") || leaf.hasPrefix("Mac Developer") || leaf.hasPrefix("iPhone Developer") { result.kind = .development }
            else if leaf.hasPrefix("Software Signing") || leaf.hasPrefix("Apple Code Signing") { result.kind = .apple }
            else { result.kind = .other }
        } else {
            result.kind = .other
        }
        return result
    }

    private static func xcodeVersion(_ raw: String) -> String {
        guard raw.count >= 3, let value = Int(raw) else { return raw }
        let major = value / 100
        let minor = (value / 10) % 10
        let patch = value % 10
        return patch == 0 ? "\(major).\(minor)" : "\(major).\(minor).\(patch)"
    }

    private static func categoryName(_ identifier: String) -> String {
        let raw = identifier.replacingOccurrences(of: "public.app-category.", with: "")
        let special = ["developer-tools": "Developer Tools", "social-networking": "Social Networking", "role-playing-games": "Role-Playing Games", "graphics-design": "Graphics & Design"]
        if let name = special[raw] { return name }
        return raw.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    private static func privacyTitle(_ key: String) -> String {
        let titles = [
            "NSCameraUsageDescription": "Camera",
            "NSMicrophoneUsageDescription": "Microphone",
            "NSContactsUsageDescription": "Contacts",
            "NSCalendarsUsageDescription": "Calendars",
            "NSCalendarsFullAccessUsageDescription": "Calendars (full access)",
            "NSCalendarsWriteOnlyAccessUsageDescription": "Calendars (add events)",
            "NSRemindersUsageDescription": "Reminders",
            "NSRemindersFullAccessUsageDescription": "Reminders (full access)",
            "NSPhotoLibraryUsageDescription": "Photos",
            "NSPhotoLibraryAddUsageDescription": "Photos (add only)",
            "NSLocationUsageDescription": "Location",
            "NSLocationWhenInUseUsageDescription": "Location (when in use)",
            "NSLocationAlwaysAndWhenInUseUsageDescription": "Location (always)",
            "NSLocationAlwaysUsageDescription": "Location (always)",
            "NSAppleEventsUsageDescription": "Automation of other apps",
            "NSBluetoothAlwaysUsageDescription": "Bluetooth",
            "NSBluetoothPeripheralUsageDescription": "Bluetooth",
            "NSSpeechRecognitionUsageDescription": "Speech recognition",
            "NSLocalNetworkUsageDescription": "Local network",
            "NSDesktopFolderUsageDescription": "Desktop folder",
            "NSDocumentsFolderUsageDescription": "Documents folder",
            "NSDownloadsFolderUsageDescription": "Downloads folder",
            "NSRemovableVolumesUsageDescription": "Removable volumes",
            "NSNetworkVolumesUsageDescription": "Network volumes",
            "NSFileProviderDomainUsageDescription": "File provider domains",
            "NSSystemAdministrationUsageDescription": "System administration",
            "NSHomeKitUsageDescription": "HomeKit",
            "NSMotionUsageDescription": "Motion",
            "NSFaceIDUsageDescription": "Face ID",
            "NSHealthShareUsageDescription": "Health data (read)",
            "NSHealthUpdateUsageDescription": "Health data (write)",
            "NSAppleMusicUsageDescription": "Media library",
            "NSSiriUsageDescription": "Siri",
            "NSFocusStatusUsageDescription": "Focus status",
            "NSUserTrackingUsageDescription": "Tracking across apps",
            "NSScreenCaptureUsageDescription": "Screen recording",
            "NSAudioCaptureUsageDescription": "System audio recording",
            "NSIdentityUsageDescription": "Identity",
            "NSSensorKitUsageDescription": "Sensor data",
            "NSNearbyInteractionUsageDescription": "Nearby interaction"
        ]
        if let title = titles[key] { return title }
        let stripped = key.replacingOccurrences(of: "UsageDescription", with: "").replacingOccurrences(of: "NS", with: "", options: .anchored)
        return stripped.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
    }
}
