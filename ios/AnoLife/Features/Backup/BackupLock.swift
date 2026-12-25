import AnoCore
import CommonCrypto
import CryptoKit
import Foundation

/// Locks backups with a password: AES-256-GCM with a key made by PBKDF2-SHA256.
enum BackupLock {
    enum LockError: Error {
        case wrongPassword
        case failed
    }

    static let minimumLength = 8

    static func lock(_ document: BackupDocument, password: String, rounds: Int = LockedBackup.rounds) throws -> Data {
        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, $0.count, $0.baseAddress!) }
        guard status == errSecSuccess else { throw LockError.failed }
        let key = try key(password: password, salt: salt, rounds: rounds)
        guard let sealed = try AES.GCM.seal(document.encoded(), using: key).combined else { throw LockError.failed }
        return try JSONEncoder().encode(LockedBackup(salt: salt, rounds: rounds, sealed: sealed))
    }

    static func unlock(_ file: LockedBackup, password: String) throws -> BackupDocument {
        try BackupDocument.decode(open(file, key: key(password: password, salt: file.salt, rounds: file.rounds)))
    }

    static func open(_ file: LockedBackup, key: SymmetricKey) throws -> Data {
        guard let box = try? AES.GCM.SealedBox(combined: file.sealed), let data = try? AES.GCM.open(box, using: key) else {
            // A changed file and a wrong password look the same.
            throw LockError.wrongPassword
        }
        return data
    }

    static func key(password: String, salt: Data, rounds: Int) throws -> SymmetricKey {
        // The same letters can be typed as different characters; this makes them equal.
        let password = Array(password.precomposedStringWithCompatibilityMapping.utf8).map(Int8.init(bitPattern:))
        var derived = [UInt8](repeating: 0, count: 32)
        let status = salt.withUnsafeBytes { salt in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), password, password.count,
                                 salt.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                 CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(rounds), &derived, derived.count)
        }
        guard status == kCCSuccess else { throw LockError.failed }
        return SymmetricKey(data: derived)
    }
}

/// The backup password, kept in the keychain so that backing up needs no typing.
enum BackupPassword {
    private static let storage = KeychainStorage(group: nil, service: "com.anodomino.anolife.backup")
    private static let key = "backup-password"

    static var current: String? { storage.read(key).flatMap { String(data: $0, encoding: .utf8) } }

    static func set(_ password: String?) throws {
        if let password {
            try storage.write(Data(password.utf8), for: key)
        } else {
            storage.remove(key)
        }
    }
}
