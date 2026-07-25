import Foundation
import SQLite3

actor SQLiteUsageStore: UsageStore {
    private let connection: SQLiteConnection

    init(databaseURL: URL) throws {
        let directoryURL = databaseURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
        } catch {
            throw UsageStoreError.openFailed(
                "Could not create the database directory: \(error.localizedDescription)"
            )
        }

        var openedDatabase: OpaquePointer?
        let result = sqlite3_open_v2(
            databaseURL.path,
            &openedDatabase,
            SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX,
            nil
        )

        guard result == SQLITE_OK, let openedDatabase else {
            let message = Self.errorMessage(from: openedDatabase)
            if let openedDatabase {
                sqlite3_close(openedDatabase)
            }
            throw UsageStoreError.openFailed(
                "Could not open the usage database: \(message)"
            )
        }

        connection = SQLiteConnection(database: openedDatabase)
        try Self.execute(on: openedDatabase, sql: "PRAGMA journal_mode=WAL;")
        try Self.execute(on: openedDatabase, sql: "PRAGMA synchronous=NORMAL;")
        sqlite3_busy_timeout(openedDatabase, 5_000)
        try Self.execute(on: openedDatabase, sql: Self.createSchemaSQL)
    }

    func add(_ delta: TrafficDelta, calendar: Calendar) async throws {
        let database = connection.database
        let dayStart = calendar.startOfDay(for: delta.timestamp)
        let statement = try prepare(Self.upsertSQL, on: database)
        defer { sqlite3_finalize(statement) }

        try bind(UUID().uuidString, at: 1, to: statement)
        try bind(delta.networkID, at: 2, to: statement)
        try bind(Self.timestamp(dayStart), at: 3, to: statement)
        try bind(delta.uploadedBytes, at: 4, to: statement)
        try bind(delta.downloadedBytes, at: 5, to: statement)

        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw UsageStoreError.writeFailed(
                "Could not merge network usage: \(Self.errorMessage(from: database))"
            )
        }
    }

    func fetchRecords(
        in interval: DateInterval?
    ) async throws -> [UsageRecord] {
        let database = connection.database
        let statement = try prepare(
            interval == nil ? Self.selectAllSQL : Self.selectIntervalSQL,
            on: database,
            reading: true
        )
        defer { sqlite3_finalize(statement) }

        if let interval {
            try bind(Self.timestamp(interval.start), at: 1, to: statement)
            try bind(Self.timestamp(interval.end), at: 2, to: statement)
        }

        var records: [UsageRecord] = []
        while true {
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE {
                break
            }
            guard result == SQLITE_ROW else {
                throw UsageStoreError.readFailed(
                    "Could not read usage records: \(Self.errorMessage(from: database))"
                )
            }
            records.append(try record(from: statement))
        }
        return records
    }

    func replaceAll(with records: [UsageRecord]) async throws {
        let database = connection.database
        try Self.execute(on: database, sql: "BEGIN IMMEDIATE TRANSACTION;")
        do {
            try Self.execute(
                on: database,
                sql: "DELETE FROM network_usage_records;"
            )
            for record in records {
                try insert(record, into: database)
            }
            try Self.execute(on: database, sql: "COMMIT;")
        } catch {
            try? Self.execute(on: database, sql: "ROLLBACK;")
            throw error
        }
    }

    func deleteAll() async throws {
        do {
            try Self.execute(
                on: connection.database,
                sql: "DELETE FROM network_usage_records;"
            )
        } catch {
            throw UsageStoreError.writeFailed(
                "Could not delete usage records: \(error.localizedDescription)"
            )
        }
    }

    private func insert(
        _ record: UsageRecord,
        into database: OpaquePointer
    ) throws {
        let statement = try prepare(Self.insertSQL, on: database)
        defer { sqlite3_finalize(statement) }

        try bind(record.id.uuidString, at: 1, to: statement)
        try bind(record.networkID, at: 2, to: statement)
        try bind(Self.timestamp(record.dayStart), at: 3, to: statement)
        try bind(record.uploadedBytes, at: 4, to: statement)
        try bind(record.downloadedBytes, at: 5, to: statement)

        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw UsageStoreError.writeFailed(
                "Could not insert a usage record: \(Self.errorMessage(from: database))"
            )
        }
    }

    private func record(from statement: OpaquePointer) throws -> UsageRecord {
        guard
            let idText = sqlite3_column_text(statement, 0),
            let networkIDText = sqlite3_column_text(statement, 1),
            let id = UUID(uuidString: String(cString: idText))
        else {
            throw UsageStoreError.readFailed(
                "A stored usage record contains invalid identifiers."
            )
        }

        return UsageRecord(
            id: id,
            networkID: String(cString: networkIDText),
            dayStart: Date(
                timeIntervalSince1970: TimeInterval(
                    sqlite3_column_int64(statement, 2)
                )
            ),
            uploadedBytes: sqlite3_column_int64(statement, 3),
            downloadedBytes: sqlite3_column_int64(statement, 4)
        )
    }

    private func prepare(
        _ sql: String,
        on database: OpaquePointer,
        reading: Bool = false
    ) throws -> OpaquePointer {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(
            database,
            sql,
            -1,
            &statement,
            nil
        ) == SQLITE_OK, let statement else {
            let message = Self.errorMessage(from: database)
            throw reading
                ? UsageStoreError.readFailed(message)
                : UsageStoreError.writeFailed(message)
        }
        return statement
    }

    private func bind(
        _ value: String,
        at index: Int32,
        to statement: OpaquePointer
    ) throws {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_bind_text(
            statement,
            index,
            value,
            -1,
            transient
        ) == SQLITE_OK else {
            throw UsageStoreError.writeFailed(
                "Could not bind text to a database statement."
            )
        }
    }

    private func bind(
        _ value: Int64,
        at index: Int32,
        to statement: OpaquePointer
    ) throws {
        guard sqlite3_bind_int64(statement, index, value) == SQLITE_OK else {
            throw UsageStoreError.writeFailed(
                "Could not bind an integer to a database statement."
            )
        }
    }

    private static func timestamp(_ date: Date) -> Int64 {
        Int64(date.timeIntervalSince1970.rounded(.down))
    }

    private static func execute(
        on database: OpaquePointer,
        sql: String
    ) throws {
        var errorPointer: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(database, sql, nil, nil, &errorPointer)
        guard result == SQLITE_OK else {
            let message = errorPointer.map { String(cString: $0) }
                ?? errorMessage(from: database)
            sqlite3_free(errorPointer)
            throw UsageStoreError.schemaFailed(message)
        }
    }

    private static func errorMessage(
        from database: OpaquePointer?
    ) -> String {
        guard let database, let message = sqlite3_errmsg(database) else {
            return "Unknown SQLite error."
        }
        return String(cString: message)
    }

    private static let createSchemaSQL = """
        CREATE TABLE IF NOT EXISTS network_usage_records (
            id TEXT NOT NULL,
            network_id TEXT NOT NULL,
            day_start INTEGER NOT NULL,
            uploaded_bytes INTEGER NOT NULL CHECK (uploaded_bytes >= 0),
            downloaded_bytes INTEGER NOT NULL CHECK (downloaded_bytes >= 0),
            PRIMARY KEY (network_id, day_start)
        ) WITHOUT ROWID;
        """

    private static let selectColumns = """
        id, network_id, day_start, uploaded_bytes, downloaded_bytes
        """

    private static let selectAllSQL = """
        SELECT \(selectColumns)
        FROM network_usage_records
        ORDER BY day_start ASC, network_id ASC;
        """

    private static let selectIntervalSQL = """
        SELECT \(selectColumns)
        FROM network_usage_records
        WHERE day_start >= ? AND day_start <= ?
        ORDER BY day_start ASC, network_id ASC;
        """

    private static let insertSQL = """
        INSERT INTO network_usage_records (
            id, network_id, day_start, uploaded_bytes, downloaded_bytes
        ) VALUES (?, ?, ?, ?, ?);
        """

    private static let upsertSQL = """
        INSERT INTO network_usage_records (
            id, network_id, day_start, uploaded_bytes, downloaded_bytes
        ) VALUES (?, ?, ?, ?, ?)
        ON CONFLICT (network_id, day_start) DO UPDATE SET
            uploaded_bytes = CASE
                WHEN network_usage_records.uploaded_bytes > 9223372036854775807 - excluded.uploaded_bytes
                THEN 9223372036854775807
                ELSE network_usage_records.uploaded_bytes + excluded.uploaded_bytes
            END,
            downloaded_bytes = CASE
                WHEN network_usage_records.downloaded_bytes > 9223372036854775807 - excluded.downloaded_bytes
                THEN 9223372036854775807
                ELSE network_usage_records.downloaded_bytes + excluded.downloaded_bytes
            END;
        """
}

private final class SQLiteConnection: @unchecked Sendable {
    let database: OpaquePointer

    init(database: OpaquePointer) {
        self.database = database
    }

    deinit {
        sqlite3_close(database)
    }
}
