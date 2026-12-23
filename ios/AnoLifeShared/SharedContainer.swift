import AnoCore
import Foundation
import Security

/// Finds a way for the app and its widgets to share data under the current signature.
///
/// The App Group folder is preferred. Some signing tools drop App Groups for free Apple IDs;
/// then a keychain group that both bundles have is tried. If neither exists the app still
/// works fully, without widget data.
enum SharedContainer {
    enum Method: Equatable {
        case appGroup
        case keychain
        case none
    }

    static let current: (exchange: WidgetExchange?, method: Method) = find()

    static var exchange: WidgetExchange? { current.exchange }

    private static func find() -> (WidgetExchange?, Method) {
        let fallback = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String
        let renamed = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        for group in profile.appGroups + renamed + [fallback].compactMap({ $0 }) {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) {
                return (WidgetExchange(storage: FolderStorage(directory: url)), .appGroup)
            }
        }
        for group in profile.sharedKeychainCandidates(defaultGroup: KeychainStorage.defaultGroup()) {
            let storage = KeychainStorage(group: group)
            if storage.probe() == errSecSuccess { return (WidgetExchange(storage: storage), .keychain) }
        }
        return (nil, .none)
    }

    private static let profile: SigningProfile = {
        let own = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
        return own.flatMap { try? Data(contentsOf: $0) }.flatMap(SigningProfile.init(data:)) ?? SigningProfile()
    }()

    /// Technical details for troubleshooting. The personal team identifier is hidden.
    static func diagnostics() -> String {
        let team = profile.applicationIdentifier?.split(separator: ".").first.map(String.init)
        func hide(_ text: String) -> String {
            team.map { text.replacingOccurrences(of: $0, with: "TEAM") } ?? text
        }
        let defaultGroup = KeychainStorage.defaultGroup()
        var lines = [
            "Method: \(current.method)",
            "App ID: \(hide(profile.applicationIdentifier ?? "no profile"))",
            "App Groups: \(profile.appGroups.isEmpty ? "none" : hide(profile.appGroups.joined(separator: ", ")))",
            "Keychain groups: \(profile.keychainGroups.isEmpty ? "none" : hide(profile.keychainGroups.joined(separator: ", ")))",
            "Default keychain group: \(hide(defaultGroup ?? "none"))",
        ]
        for group in profile.sharedKeychainCandidates(defaultGroup: defaultGroup) {
            lines.append("Test \(hide(group)): \(KeychainStorage(group: group).probe())")
        }
        return lines.joined(separator: "\n")
    }
}

/// Small entries in a keychain group. Readable after the first unlock, never leaves the device.
struct KeychainStorage: SharedStorage {
    private static let service = "com.anodomino.anolife.widgets"

    /// Nil uses the app's own group, which is not shared.
    let group: String?

    struct KeychainError: Error {
        let status: OSStatus
    }

    private func query(_ key: String?) -> [String: Any] {
        var query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: Self.service]
        if let group { query[kSecAttrAccessGroup as String] = group }
        if let key { query[kSecAttrAccount as String] = key }
        return query
    }

    func read(_ key: String) -> Data? {
        var query = query(key)
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        return SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess ? result as? Data : nil
    }

    func write(_ data: Data, for key: String) throws {
        let status = store(data, for: key)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    private func store(_ data: Data, for key: String) -> OSStatus {
        let status = SecItemUpdate(query(key) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        guard status == errSecItemNotFound else { return status }
        var item = query(key)
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil)
    }

    func remove(_ key: String) { SecItemDelete(query(key) as CFDictionary) }

    func keys(withPrefix prefix: String) -> [String] {
        var query = query(nil)
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let items = result as? [[String: Any]] else { return [] }
        return items.compactMap { $0[kSecAttrAccount as String] as? String }.filter { $0.hasPrefix(prefix) }
    }

    /// Checks that this group can be written and read.
    func probe() -> OSStatus {
        let key = "probe-\(Bundle.main.bundleIdentifier ?? "")", value = Data("ok".utf8)
        let status = store(value, for: key)
        guard status == errSecSuccess else { return status }
        return read(key) == value ? errSecSuccess : errSecItemNotFound
    }

    /// The group iOS uses when none is named.
    static func defaultGroup() -> String? {
        let own = KeychainStorage(group: nil), key = "default-group-\(Bundle.main.bundleIdentifier ?? "")"
        guard own.store(Data("ok".utf8), for: key) == errSecSuccess else { return nil }
        var query = own.query(key)
        query[kSecReturnAttributes as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return (result as? [String: Any])?[kSecAttrAccessGroup as String] as? String
    }
}
