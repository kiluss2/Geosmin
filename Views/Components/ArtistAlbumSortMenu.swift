import SwiftUI

/// The sort menu over an artist's grid of albums. The choice is the one that orders the albums
/// of every artist, so the grid and the list grouped by album stand in the same order.
struct ArtistAlbumSortMenu: View {
    var body: some View {
        Menu {
            ArtistAlbumSortItems(title: "Sort albums by")
        } label: {
            Image(systemName: Icons.sortMenu)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
        }
        .sortMenuChrome(help: String(localized: "Sort and display options"))
    }
}

/// The menu items that order an artist's albums.
struct ArtistAlbumSortItems: View {
    let title: LocalizedStringKey

    @AppStorage("artistAlbumGroupsAscending")
    private var isAscending = true

    @AppStorage("artistAlbumGroupSortField")
    private var sortField: ArtistAlbumGroupSortField = .albumName

    var body: some View {
        Section(title) {
            ForEach(ArtistAlbumGroupSortField.allCases, id: \.self) { field in
                Toggle(field.displayName, isOn: Binding(
                    get: { sortField == field },
                    set: { _ in sortField = field }
                ))
            }
        }

        Divider()

        Section("Sort order") {
            Toggle("Ascending", isOn: Binding(
                get: { isAscending },
                set: { _ in isAscending = true }
            ))
            Toggle("Descending", isOn: Binding(
                get: { !isAscending },
                set: { _ in isAscending = false }
            ))
        }
    }
}
