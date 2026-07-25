import Foundation

enum ApplicationStorage {
    static let databaseFileName = "usage.sqlite3"

    static func databaseURL(
        fileManager: FileManager = .default
    ) throws -> URL {
        guard let applicationSupportURL = fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            throw UsageStoreError.openFailed(
                "The Application Support directory is unavailable."
            )
        }

        return applicationSupportURL
            .appendingPathComponent("Sume", isDirectory: true)
            .appendingPathComponent(databaseFileName, isDirectory: false)
    }
}
