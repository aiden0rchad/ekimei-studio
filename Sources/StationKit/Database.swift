import Foundation
import SQLite3

public enum StationCatalogError: Error, CustomStringConvertible {
    case databaseMissing
    case unreadable(String)

    public var description: String {
        switch self {
        case .databaseMissing: "The station database is missing from the app."
        case .unreadable(let reason): "The station database could not be read: \(reason)"
        }
    }
}

/// Just enough SQLite to read whole tables once.
final class Database {
    private var handle: OpaquePointer?

    init(url: URL) throws {
        // immutable: no locks or journal files, so it also opens inside a signed, read-only app.
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(url.absoluteString + "?immutable=1", &handle, flags, nil) == SQLITE_OK else {
            let error = failure()
            sqlite3_close(handle)
            throw error
        }
    }

    deinit { sqlite3_close(handle) }

    private func failure() -> StationCatalogError { .unreadable(String(cString: sqlite3_errmsg(handle))) }

    func rows<T>(_ sql: String, _ make: (Row) throws -> T) throws -> [T] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw failure() }
        defer { sqlite3_finalize(statement) }
        var result: [T] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: result.append(try make(Row(statement: statement)))
            case SQLITE_DONE: return result
            default: throw failure()
            }
        }
    }
}

struct Row {
    let statement: OpaquePointer

    func int(_ i: Int32) -> Int { Int(sqlite3_column_int64(statement, i)) }
    func optionalInt(_ i: Int32) -> Int? { sqlite3_column_type(statement, i) == SQLITE_NULL ? nil : int(i) }
    func double(_ i: Int32) -> Double { sqlite3_column_double(statement, i) }
    func optionalText(_ i: Int32) -> String? { sqlite3_column_text(statement, i).map { String(cString: $0) } }
    func text(_ i: Int32) -> String { optionalText(i) ?? "" }

    /// A text column holding one of an enum's cases, a colour, ...
    func value<T>(_ i: Int32, _ parse: (String) -> T?) throws -> T {
        guard let v = parse(text(i)) else { throw StationCatalogError.unreadable("unexpected value \"\(text(i))\"") }
        return v
    }
}
