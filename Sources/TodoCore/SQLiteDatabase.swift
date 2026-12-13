import Foundation
import SQLite3

public enum DatabaseError: Error, LocalizedError, Sendable {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case executeFailed(String)
    case invalidData(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "无法打开数据库：\(msg)"
        case .prepareFailed(let msg): return "SQL 预编译失败：\(msg)"
        case .stepFailed(let msg): return "SQL 执行失败：\(msg)"
        case .executeFailed(let msg): return "SQL 批处理失败：\(msg)"
        case .invalidData(let msg): return "数据格式错误：\(msg)"
        }
    }
}

public enum SQLiteValue: Sendable {
    case text(String)
    case integer(Int64)
    case double(Double)
    case null
}

public struct SQLiteRow: Sendable {
    private let values: [String: SQLiteValue]

    init(values: [String: SQLiteValue]) {
        self.values = values
    }

    public func string(_ column: String) -> String? {
        guard case let .text(val)? = values[column] else { return nil }
        return val
    }

    public func int(_ column: String) -> Int? {
        guard case let .integer(val)? = values[column] else { return nil }
        return Int(val)
    }

    public func bool(_ column: String) -> Bool {
        (int(column) ?? 0) != 0
    }

    public func double(_ column: String) -> Double? {
        switch values[column] {
        case let .double(val)?: return val
        case let .integer(val)?: return Double(val)
        default: return nil
        }
    }

    public func date(_ column: String) -> Date? {
        guard let seconds = double(column) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class SQLiteDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSRecursiveLock()
    private var transactionDepth: Int = 0
    public let path: String

    public static func defaultDatabaseURL(appName: String = "TodoList") throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent(appName, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("todolist.sqlite")
    }

    public init(path: String) throws {
        self.path = path
        if path != ":memory:" {
            let parent = URL(fileURLWithPath: path).deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        }
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let result = sqlite3_open_v2(path, &handle, flags, nil)
        guard result == SQLITE_OK, let handle else {
            let message = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown error"
            if let handle { sqlite3_close(handle) }
            throw DatabaseError.openFailed(message)
        }
        self.db = handle
        try configurePragmas()
    }

    public convenience init(inMemory: Bool) throws {
        if inMemory {
            try self.init(path: ":memory:")
        } else {
            let url = try Self.defaultDatabaseURL()
            try self.init(path: url.path)
        }
    }

    deinit {
        lock.lock()
        defer { lock.unlock() }
        if let db {
            sqlite3_close_v2(db)
            self.db = nil
        }
    }

    private func configurePragmas() throws {
        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA busy_timeout = 5000;")
        if path != ":memory:" {
            try execute("PRAGMA journal_mode = WAL;")
            try execute("PRAGMA synchronous = NORMAL;")
        }
    }

    public func execute(_ sql: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw DatabaseError.executeFailed("数据库已关闭") }
        var errMsg: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? lastErrorMessage()
            sqlite3_free(errMsg)
            throw DatabaseError.executeFailed(msg)
        }
    }

    @discardableResult
    public func run(_ sql: String, bindings: [SQLiteValue] = []) throws -> Int {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw DatabaseError.stepFailed("数据库已关闭") }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw DatabaseError.prepareFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        try bind(bindings, to: stmt)
        let rc = sqlite3_step(stmt)
        guard rc == SQLITE_DONE || rc == SQLITE_ROW else {
            throw DatabaseError.stepFailed(lastErrorMessage())
        }
        return Int(sqlite3_changes(db))
    }

    public func query(_ sql: String, bindings: [SQLiteValue] = []) throws -> [SQLiteRow] {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw DatabaseError.stepFailed("数据库已关闭") }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw DatabaseError.prepareFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        try bind(bindings, to: stmt)

        var rows: [SQLiteRow] = []
        let columnCount = sqlite3_column_count(stmt)
        while true {
            let rc = sqlite3_step(stmt)
            if rc == SQLITE_ROW {
                var dict: [String: SQLiteValue] = [:]
                dict.reserveCapacity(Int(columnCount))
                for idx in 0..<columnCount {
                    guard let namePtr = sqlite3_column_name(stmt, idx) else { continue }
                    let name = String(cString: namePtr)
                    let colType = sqlite3_column_type(stmt, idx)
                    switch colType {
                    case SQLITE_INTEGER:
                        dict[name] = .integer(sqlite3_column_int64(stmt, idx))
                    case SQLITE_FLOAT:
                        dict[name] = .double(sqlite3_column_double(stmt, idx))
                    case SQLITE_TEXT:
                        if let cStr = sqlite3_column_text(stmt, idx) {
                            dict[name] = .text(String(cString: cStr))
                        } else {
                            dict[name] = .null
                        }
                    default:
                        dict[name] = .null
                    }
                }
                rows.append(SQLiteRow(values: dict))
            } else if rc == SQLITE_DONE {
                break
            } else {
                throw DatabaseError.stepFailed(lastErrorMessage())
            }
        }
        return rows
    }

    public func inTransaction<T>(_ body: () throws -> T) throws -> T {
        lock.lock()
        defer { lock.unlock() }
        let isOuter = (transactionDepth == 0)
        let savepointName = "sp_\(transactionDepth)"
        if isOuter {
            try execute("BEGIN IMMEDIATE TRANSACTION;")
        } else {
            try execute("SAVEPOINT \(savepointName);")
        }
        transactionDepth += 1
        do {
            let result = try body()
            transactionDepth -= 1
            if isOuter {
                try execute("COMMIT;")
            } else {
                try execute("RELEASE SAVEPOINT \(savepointName);")
            }
            return result
        } catch {
            transactionDepth -= 1
            if isOuter {
                try? execute("ROLLBACK;")
            } else {
                try? execute("ROLLBACK TO SAVEPOINT \(savepointName);")
                try? execute("RELEASE SAVEPOINT \(savepointName);")
            }
            throw error
        }
    }

    private func bind(_ values: [SQLiteValue], to stmt: OpaquePointer) throws {
        for (index, value) in values.enumerated() {
            let pos = Int32(index + 1)
            let rc: Int32
            switch value {
            case .text(let str):
                rc = sqlite3_bind_text(stmt, pos, str, -1, sqliteTransient)
            case .integer(let intVal):
                rc = sqlite3_bind_int64(stmt, pos, intVal)
            case .double(let dblVal):
                rc = sqlite3_bind_double(stmt, pos, dblVal)
            case .null:
                rc = sqlite3_bind_null(stmt, pos)
            }
            if rc != SQLITE_OK {
                throw DatabaseError.prepareFailed(lastErrorMessage())
            }
        }
    }

    private func lastErrorMessage() -> String {
        guard let db else { return "Database closed" }
        return String(cString: sqlite3_errmsg(db))
    }
}
