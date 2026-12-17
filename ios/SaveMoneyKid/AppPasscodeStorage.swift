import Foundation
import Security
import CommonCrypto

struct AppPasscodeRecord: Codable {
    var salt: Data
    var verifier: Data
    var attempts = AppPasscodePolicy.Attempts()
}

enum AppPasscodeStorage {
    enum StorageError: Error { case unavailable }
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "tw.savemoneykid.app.local-passcode",
        kSecAttrAccount as String: "pin.v1",
    ]

    static func read() throws -> AppPasscodeRecord? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw StorageError.unavailable }
        let record = try JSONDecoder().decode(AppPasscodeRecord.self, from: data)
        guard record.salt.count == 16, record.verifier.count == 32 else { throw StorageError.unavailable }
        return record
    }

    static func write(_ record: AppPasscodeRecord) throws {
        let data = try JSONEncoder().encode(record)
        let changed = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if changed == errSecSuccess { return }
        guard changed == errSecItemNotFound else { throw StorageError.unavailable }
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { throw StorageError.unavailable }
    }

    static func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw StorageError.unavailable }
    }

    static func makeRecord(_ passcode: String) throws -> AppPasscodeRecord {
        var salt = Data(count: 16)
        let rv = salt.withUnsafeMutableBytes { raw in
            SecRandomCopyBytes(kSecRandomDefault, raw.count, raw.baseAddress!)
        }
        guard rv == errSecSuccess else { throw StorageError.unavailable }
        return AppPasscodeRecord(salt: salt, verifier: try derive(passcode, salt: salt))
    }

    static func matches(_ passcode: String, _ record: AppPasscodeRecord) throws -> Bool {
        let verifier = try derive(passcode, salt: record.salt)
        return zip(verifier, record.verifier).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }

    private static func derive(_ passcode: String, salt: Data) throws -> Data {
        var out = Data(count: 32)
        let status = passcode.withCString { password in
            salt.withUnsafeBytes { saltBytes in
                out.withUnsafeMutableBytes { result in
                    CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), password, passcode.utf8.count,
                        saltBytes.bindMemory(to: UInt8.self).baseAddress, saltBytes.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000,
                        result.bindMemory(to: UInt8.self).baseAddress, result.count)
                }
            }
        }
        guard status == kCCSuccess else { throw StorageError.unavailable }
        return out
    }
}
