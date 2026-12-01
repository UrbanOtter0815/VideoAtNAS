import Foundation
import SQLite3
import CryptoKit
import Security

func stableKey(_ string: String) -> String {
    SHA256.hash(data: Data(string.utf8)).map { String(format: "%02x", $0) }.joined()
}
enum Secrets {
    static func read(_ key: String) -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "de.stephanstumpf.VideoAtNAS", kSecAttrAccount as String: key,
            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    static func write(_ value: String, key: String) throws {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "de.stephanstumpf.VideoAtNAS", kSecAttrAccount as String: key]
        let attributes: [String: Any] = [kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var added = query; attributes.forEach { added[$0.key] = $0.value }
            guard SecItemAdd(added as CFDictionary, nil) == errSecSuccess else {
                throw AppError.message("Zugangsdaten konnten nicht im Schlüsselbund gespeichert werden.")
            }
        } else if status != errSecSuccess { throw AppError.message("Schlüsselbund ist nicht verfügbar (\(status)).") }
    }
}
/// Local, disposable catalog. Authoritative edits live on the NAS, never solely here.
actor Catalog {
    private var db: OpaquePointer?
    static let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("VideoAtNAS", isDirectory: true)
    init(url: URL = Catalog.base.appendingPathComponent("Catalog.sqlite")) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open(url.path, &db) == SQLITE_OK else {
            throw AppError.message("Lokaler Katalog konnte nicht geöffnet werden.")
        }
        guard sqlite3_exec(db, "PRAGMA journal_mode=WAL; CREATE TABLE IF NOT EXISTS libraries (id TEXT PRIMARY KEY, payload BLOB NOT NULL);", nil, nil, nil) == SQLITE_OK else {
            throw AppError.message("Lokaler Katalog konnte nicht vorbereitet werden.")
        }
    }
    deinit { sqlite3_close(db) }
    func load(_ library: String) throws -> [Video] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT payload FROM libraries WHERE id=?", -1, &stmt, nil) == SQLITE_OK else { throw AppError.message("Katalogabfrage fehlgeschlagen.") }
        defer { sqlite3_finalize(stmt) }
        _ = library.withCString { sqlite3_bind_text(stmt, 1, $0, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) }
        let result = sqlite3_step(stmt)
        if result == SQLITE_DONE { return [] }
        guard result == SQLITE_ROW, let ptr = sqlite3_column_blob(stmt, 0) else { throw AppError.message("Katalog konnte nicht gelesen werden.") }
        return try JSONDecoder().decode([Video].self, from: Data(bytes: ptr, count: Int(sqlite3_column_bytes(stmt, 0))))
    }
    func save(_ videos: [Video], library: String) throws {
        let data = try JSONEncoder().encode(videos)
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO libraries(id,payload) VALUES(?,?)", -1, &stmt, nil) == SQLITE_OK else { throw AppError.message("Katalogupdate fehlgeschlagen.") }
        defer { sqlite3_finalize(stmt) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        _ = library.withCString { sqlite3_bind_text(stmt, 1, $0, -1, transient) }
        _ = data.withUnsafeBytes { sqlite3_bind_blob(stmt, 2, $0.baseAddress, Int32(data.count), transient) }
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw AppError.message("Katalog konnte nicht gespeichert werden.") }
    }
}
