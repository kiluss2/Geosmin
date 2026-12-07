import Foundation
import GRDB

/// A folder whose `.m3u` / `.m3u8` files the app shows as playlists and keeps in step with.
struct PlaylistFolder: Identifiable, Equatable, FetchableRecord, MutablePersistableRecord {
    var id: Int64?
    var path: String
    /// Security-scoped bookmark, as for music folders.
    var bookmarkData: Data?
    var dateAdded: Date

    var url: URL { URL(fileURLWithPath: path, isDirectory: true) }
    var name: String { url.lastPathComponent }

    static let databaseTableName = "playlist_folders"

    enum Columns {
        static let id = Column("id")
        static let path = Column("path")
        static let bookmarkData = Column("bookmark_data")
        static let dateAdded = Column("date_added")
    }

    init(path: String, bookmarkData: Data?) {
        self.path = path
        self.bookmarkData = bookmarkData
        self.dateAdded = Date()
    }

    init(row: Row) throws {
        id = row[Columns.id]
        path = row[Columns.path]
        bookmarkData = row[Columns.bookmarkData]
        dateAdded = row[Columns.dateAdded]
    }

    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.path] = path
        container[Columns.bookmarkData] = bookmarkData
        container[Columns.dateAdded] = dateAdded
    }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}
