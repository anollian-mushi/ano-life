import Foundation

/// What the provisioning profile inside a signed bundle allows.
///
/// Tools that re-sign the app with a personal Apple ID may rename or drop the shared
/// groups, so the names actually granted are read at run time.
public struct SigningProfile: Equatable, Sendable {
    public var appGroups: [String] = []
    public var keychainGroups: [String] = []
    public var applicationIdentifier: String?

    public init(appGroups: [String] = [], keychainGroups: [String] = [], applicationIdentifier: String? = nil) {
        self.appGroups = appGroups
        self.keychainGroups = keychainGroups
        self.applicationIdentifier = applicationIdentifier
    }

    /// Returns nil if the data is not a provisioning profile.
    public init?(data: Data) {
        // The profile is a signed envelope around a plain XML property list.
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any]
        else { return nil }
        appGroups = entitlements["com.apple.security.application-groups"] as? [String] ?? []
        keychainGroups = entitlements["keychain-access-groups"] as? [String] ?? []
        applicationIdentifier = entitlements["application-identifier"] as? String
    }

    /// Keychain groups that the app and its widget could both have, most likely first.
    /// Each bundle's own identifier is left out because the other one cannot use it.
    public func sharedKeychainCandidates(defaultGroup: String?) -> [String] {
        var seen = Set<String>()
        return (keychainGroups + [defaultGroup].compactMap { $0 }).filter {
            $0 != applicationIdentifier && $0 != "com.apple.token" && seen.insert($0).inserted
        }
    }
}

/// Where the app and its widgets exchange data.
public protocol SharedStorage: Sendable {
    func read(_ key: String) -> Data?
    func write(_ data: Data, for key: String) throws
    func remove(_ key: String)
    func keys(withPrefix prefix: String) -> [String]
}

/// Files in the App Group folder.
public struct FolderStorage: SharedStorage {
    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public func read(_ key: String) -> Data? { try? Data(contentsOf: url(key)) }
    public func write(_ data: Data, for key: String) throws { try data.write(to: url(key), options: .atomic) }
    public func remove(_ key: String) { try? FileManager.default.removeItem(at: url(key)) }

    public func keys(withPrefix prefix: String) -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .map { $0.deletingPathExtension().lastPathComponent }
            .filter { $0.hasPrefix(prefix) }
    }

    private func url(_ key: String) -> URL { directory.appendingPathComponent("\(key).json") }
}
