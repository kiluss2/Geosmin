import Foundation
import GRDB

/// Ties a regular playlist to the file it mirrors.
struct PlaylistFileLink: Equatable, FetchableRecord, PersistableRecord {
    let playlistID: UUID
    let folderID: Int64
    /// Path of the file inside its playlist folder.
    var relativePath: String
    /// SHA-256 of the file as the app last read or wrote it.
    var contentHash: String?
    /// Fingerprint of the library at that time: a changed library can change what the
    /// file's entries resolve to.
    var libraryRevision: String?
    /// Syncs in a row that found the folder but not the file.
    var missingCount: Int

    static let databaseTableName = "playlist_files"

    enum Columns {
        static let playlistID = Column("playlist_id")
        static let folderID = Column("folder_id")
        static let relativePath = Column("relative_path")
        static let contentHash = Column("content_hash")
        static let libraryRevision = Column("library_revision")
        static let missingCount = Column("missing_count")
    }

    init(playlistID: UUID, folderID: Int64, relativePath: String) {
        self.playlistID = playlistID
        self.folderID = folderID
        self.relativePath = relativePath
        self.missingCount = 0
    }

    init(row: Row) throws {
        guard let playlistID = UUID(uuidString: row[Columns.playlistID]) else {
            throw CocoaError(.coderInvalidValue)
        }
        self.playlistID = playlistID
        folderID = row[Columns.folderID]
        relativePath = row[Columns.relativePath]
        contentHash = row[Columns.contentHash]
        libraryRevision = row[Columns.libraryRevision]
        missingCount = row[Columns.missingCount]
    }

    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.playlistID] = playlistID.uuidString
        container[Columns.folderID] = folderID
        container[Columns.relativePath] = relativePath
        container[Columns.contentHash] = contentHash
        container[Columns.libraryRevision] = libraryRevision
        container[Columns.missingCount] = missingCount
    }
}
