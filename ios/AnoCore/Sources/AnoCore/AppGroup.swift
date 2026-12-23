import Foundation

/// Finds the folder shared by the app and its widgets.
///
/// Tools that re-sign the app with a personal Apple ID may rename the App Group, so the
/// names actually granted are read from the provisioning profile inside the bundle.
public enum AppGroup {
    public static func identifiers(inProvisioningProfile data: Data) -> [String] {
        // The profile is a signed envelope around a plain XML property list.
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String]
        else { return [] }
        return groups
    }

    /// The first group that really exists, or nil when the app was signed without one.
    public static func container(profile: Data?, fallback: String?, lookup: (String) -> URL?) -> URL? {
        let granted = profile.map(identifiers(inProvisioningProfile:)) ?? []
        return (granted + [fallback].compactMap { $0 }).lazy.compactMap(lookup).first
    }
}
