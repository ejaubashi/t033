import CSQLite
import Foundation

enum SQLiteValue {
  case text(String)
  case integer(Int)
  case null
}

struct StorageError: Error, LocalizedError {
  // Deliberately omit SQL parameters, database paths and original SQLite error messages.
  let code: Int32
  var errorDescription: String? {
    "Local storage operation failed (SQLite \(code)). Try reopening LAYER."
  }
}

/// Owned by one repository actor. FULLMUTEX also protects SQLite's connection internals.
final class SQLiteConnection: @unchecked Sendable {
  private let handle: OpaquePointer

  init(url: URL) throws {
    var database: OpaquePointer?
    let result = sqlite3_open_v2(
      url.path, &database,
      SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX, nil)
    guard result == SQLITE_OK, let database else {
      if let database { sqlite3_close(database) }
      throw StorageError(code: result)
    }
    handle = database
    sqlite3_busy_timeout(handle, 5_000)
    do {
      try execute("PRAGMA foreign_keys = ON")
      try execute("PRAGMA journal_mode = WAL")
      try execute("PRAGMA synchronous = FULL")
      try execute("PRAGMA secure_delete = ON")
    } catch {
      throw error
    }
  }

  deinit { sqlite3_close(handle) }

  func execute(_ sql: String, _ values: [SQLiteValue] = []) throws {
    let statement = try prepare(sql, values)
    defer { sqlite3_finalize(statement) }
    var result = sqlite3_step(statement)
    while result == SQLITE_ROW { result = sqlite3_step(statement) }
    guard result == SQLITE_DONE else { throw StorageError(code: result) }
  }

  func rows(_ sql: String, _ values: [SQLiteValue] = []) throws -> [[String]] {
    let statement = try prepare(sql, values)
    defer { sqlite3_finalize(statement) }
    var output: [[String]] = []
    var result = sqlite3_step(statement)
    while result == SQLITE_ROW {
      output.append(
        (0..<sqlite3_column_count(statement)).map { column in
          guard let text = sqlite3_column_text(statement, column) else { return "" }
          return String(cString: text)
        })
      result = sqlite3_step(statement)
    }
    guard result == SQLITE_DONE else { throw StorageError(code: result) }
    return output
  }

  func transaction<T>(_ body: () throws -> T) throws -> T {
    try execute("BEGIN IMMEDIATE")
    do {
      let result = try body()
      try execute("COMMIT")
      return result
    } catch {
      try? execute("ROLLBACK")
      throw error
    }
  }

  private func prepare(_ sql: String, _ values: [SQLiteValue]) throws -> OpaquePointer {
    var statement: OpaquePointer?
    let result = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
    guard result == SQLITE_OK, let statement else { throw StorageError(code: result) }
    let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    for (index, value) in values.enumerated() {
      let result: Int32
      switch value {
      case .text(let text):
        result = sqlite3_bind_text(statement, Int32(index + 1), text, -1, transient)
      case .integer(let number):
        result = sqlite3_bind_int64(statement, Int32(index + 1), Int64(number))
      case .null:
        result = sqlite3_bind_null(statement, Int32(index + 1))
      }
      if result != SQLITE_OK {
        sqlite3_finalize(statement)
        throw StorageError(code: result)
      }
    }
    return statement
  }
}
