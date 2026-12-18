# What this fork adds

Geosmin (`kiluss2/Geosmin`, branch `develop`) is a fork of
[Petrichor](https://github.com/kushalpandya/Petrichor) by Kushal Pandya, under the same MIT
license. It carries features that upstream Petrichor does not have. The repository was renamed
from `kiluss2/Petrichor` on 2026-12-09, and the app now shows the name Geosmin (section 10). It branched from upstream `main` at `36236c5`
("Update Project Settings (#423)", 2026-11-11). Each section says what the feature does,
where to find it in the app, where its code lives and which commits made it.

When a feature is added or changed, update its section here in the same commit.

| # | Feature | Since | Commits |
|---|---------|-------|---------|
| 1 | [Open audio files and M3U playlists from Finder](#1-open-audio-files-and-m3u-playlists-from-finder) | 2026-11-17 | `c3ce9c0` `c65be20` `912352f` |
| 2 | [Move to Trash, with Undo](#2-move-to-trash-with-undo) | 2026-11-17 | `c3ce9c0` `48ef351` `2f1038e` `15b5a7c` |
| 3 | [Go to > Albums for every track](#3-go-to--albums-for-every-track) | 2026-11-17 | `c3ce9c0` |
| 4 | [Scroll to the playing track](#4-scroll-to-the-playing-track) | 2026-12-03 | `f49559c` |
| 5 | [Search Home pages in place](#5-search-home-pages-in-place) | 2026-12-07 | `9f2680a` `a3f9767` |
| 6 | [Playlist folders: playlists kept in step with M3U files](#6-playlist-folders-playlists-kept-in-step-with-m3u-files) | 2026-12-07 | `db05849` `7ab19d6` |
| 7 | [Undo removing tracks from a playlist](#7-undo-removing-tracks-from-a-playlist) | 2026-12-07 | `e87cce6` |
| 8 | [Play a card without opening it](#8-play-a-card-without-opening-it) | 2026-12-08 | `97540f4` `dcf6cd0` |
| 9 | [Add to Playlist checks every playlist](#9-add-to-playlist-checks-every-playlist) | 2026-12-08 | `d8cd7f7` |
| 10 | [The app is named Geosmin](#10-the-app-is-named-geosmin) | 2026-12-09 | `4a91e1c` |
| 11 | [Floating glass player bar](#11-floating-glass-player-bar) | 2026-12-09 | `24bc00b` |
| 12 | [Geosmin icon and accent color](#12-geosmin-icon-and-accent-color) | 2026-12-09 | `ffd7a34` `24bc00b` |
| 13 | [Glass sidebar and side panel, lists under the toolbar](#13-glass-sidebar-and-side-panel-lists-under-the-toolbar) | 2026-12-09 | `24bc00b` |
| 14 | [DTS inside WAV files](#14-dts-inside-wav-files) | 2026-12-11 | `619dad5` |
| 15 | [View a playlist by album](#15-view-a-playlist-by-album) | 2026-12-15 | `494cf54` `f0b1967` `a7edc4a` |
| 16 | [Deleted duplicates leave the library, their song stays in playlists](#16-deleted-duplicates-leave-the-library-their-song-stays-in-playlists) | 2026-12-16 | `bc13176` `34c90d0` |
| 17 | [Make Geosmin the default player](#17-make-geosmin-the-default-player) | 2026-12-17 | `097e793` |
| 18 | [View an artist by album](#18-view-an-artist-by-album) | 2026-12-17 | `0c9abe9` |
| 19 | [Match the output sample rate to each song](#19-match-the-output-sample-rate-to-each-song) | 2026-12-18 | `b1e34f2` |

## 1. Open audio files and M3U playlists from Finder

Geosmin appears in Finder's **Open With** menu for audio files and `.m3u` / `.m3u8`
playlists.

- Opened files play for the session only and are never added to the library. A file that
  is already in the library plays from its library record.
- When the sandbox blocks the entries of an M3U, the app asks once for access to the folder.
- Entries whose files were renamed are matched to the files in the playlist's folder by
  track number, `#EXTINF` length and normalized title. In-app playlist import uses the same
  matching.
- A playlist that resolves under 80% of its entries is refused, unless the files it did
  resolve make up at least 80% of the audio files in their folders (an album that lost some
  tracks still plays; a playlist opened against an unrelated folder does not).
- The main window comes forward, onto the active Space, when files arrive.
- A session track that finished can be played again from its file.

Code: `Managers/Playlist/PMOpenedFiles.swift`, `M3UTrackMatcher.swift`, `PMImportExport.swift`,
`PMSessionAlbum.swift`, `Application/AppDelegate.swift`, document types in
`Configuration/Info.plist`.

## 2. Move to Trash, with Undo

Right-click a track in a track list, the player bar or the play queue: **Move to Trash**.

- A confirmation comes first. The file goes to the Trash and the track leaves the library,
  every playlist and the play queue. Another copy of the song in the library takes its place in
  playlists (section 16).
- **Edit > Undo** (⌘Z) asks before putting the file back, then restores the library record,
  favorite, play count, dates, playlist positions and queue entries. **Redo** trashes it
  again.
- Trashing the last playing track leaves the queue on standby instead of marking another
  row as playing.
- An album page in Home and an open playlist reload after a trash or a put-back, so they
  never list a track that is gone or show "Empty Playlist" for one that still has tracks.

Code: `Managers/Playlist/PMTrashTrack.swift`, `Managers/Database/DMTrashRestore.swift`,
`Views/Components/TrackContextMenu.swift`, `Views/Home/EntityDetailView.swift`,
`Managers/Playlist/PlaylistManager.swift` (`loadPlaylists()`).

## 3. Go to > Albums for every track

The track menu's **Go to > Albums** opens the album page in Home for every track. For a
track opened from Finder, Go to offers only what the library holds, and Albums falls back
to an album gathered from the play queue tracks that share its album and album artist.

Code: `Views/Components/TrackContextMenu.swift`, `Managers/Playlist/PMSessionAlbum.swift`,
`Views/Home/HomeView.swift`.

## 4. Scroll to the playing track

A floating button in the bottom-right corner of a track table, shown while the playing
track is in that list, scrolls its row to the middle and selects it.

Code: `Views/Components/TrackViews/TrackTableView.swift`.

## 5. Search Home pages in place

Typing in the toolbar search on Home > Albums, Artists (or any other category grid), Tracks
or a pinned playlist narrows that page. Other pages still hand the search to the Library
tab, as upstream does.

- On a grid, cards that match by their own text come first. Cards brought in only by a
  matched track follow, each with a line naming the title or field that matched.
- A new search closes an open detail page and scrolls the grid to the top.
- A click outside a search field, or Esc, takes the focus out of it and keeps the text. ⌘F
  always moves the focus into the toolbar search.

Code: `Core/EntitySearch.swift` (matching and ordering, Foundation only),
`Views/Home/EntityGridSearch.swift`, `Views/Home/HomeSidebarItem+Search.swift`,
`Models/Enums/LibraryFilterType+Search.swift`, `Views/Components/EntityGridView.swift`.

## 6. Playlist folders: playlists kept in step with M3U files

**Settings > Library > Playlist Folders.** Every `.m3u` / `.m3u8` file in a chosen folder
is shown as a playlist, and the file is the source of truth.

- **Sync.** A sync reads each file, resolves every entry to a library track, repairs the
  file and sets the playlist to the result. It runs at launch, when the app becomes active,
  after a library scan and when a folder is added.
- **Edits in the app** (add, remove, reorder, rename, delete, create, Move to Trash and its
  Undo) are applied on top of the file as it is on disk, so a change made by another player
  is never overwritten with the app's older copy.
- **Repairs.** An entry whose file moved or was renamed points at it again. An entry with no
  file and nothing like it in the library is removed, but only while every music folder is
  reachable and no scan is running, and never more than 20% of a file (and more than 5
  entries) without asking. An entry the app cannot be sure about stays exactly as written.
- **File format written.** `#EXTM3U`, `#EXTINF:<seconds>,<artist> - <title>`, paths relative
  to the playlist's folder with `/` separators, CRLF line ends, UTF-8, and a byte order mark
  for `.m3u` only. The same file reads on macOS, Windows and Android.
- **Safety.** Before the first write to a file, its original is copied to
  `Playlist File Originals/` in the app's data folder (Settings shows a button to reveal it).
  A folder that cannot be reached locks its playlists and nothing is written. A folder that
  holds the music library, or overlaps another playlist folder, is refused.
- **Changes outside the app.** A file renamed outside the app is followed. A file deleted
  outside the app removes its playlist after two syncs in a row miss it.

Code: `Core/PlaylistFile/` (file format, resolving, planning: Foundation only),
`Managers/Playlist/PlaylistFolderSync.swift` (the engine), `PlaylistFolderAccess.swift`,
`PlaylistFileBackup.swift`, `PMPlaylistFiles.swift`, `Managers/Database/DMPlaylistFiles.swift`,
`Views/Settings/PlaylistFoldersSection.swift`, `Views/Playlists/PlaylistFileStatusView.swift`,
`PlaylistSyncReportSheet.swift`, `PlaylistRemovalConfirmation.swift`.

Database: the migration `fork_v1_playlist_files` adds the tables `playlist_folders` and
`playlist_files`. It only creates tables, so a build without it still opens the database.

Known limits:

- Undo of a trashed track that sat at the top of a playlist lands below entries the app
  left as written at the top of the file.
- One sync asks the "Remove N entries?" question for one playlist only; the others wait for
  the next sync.
- Removing a folder and adding it again can leave an extra playlist beside a file of the
  same name.
- "Reset all library data" keeps the playlist folders.
- Reordering by drag in a file-backed playlist was not exercised on the app.

## 7. Undo removing tracks from a playlist

**Remove from Playlist**, and the checked playlist under **Add to Playlist** (which removes
the track), can be taken back with **Edit > Undo** (⌘Z). The tracks return to the positions
they had and to the dates they were added on, since a playlist sorts by date added unless
told otherwise. **Redo** removes them again. A playlist backed by a file gets the same
change in its file.

Adding a track to a playlist is not undoable.

Code: `Managers/Playlist/PMRemoveFromPlaylist.swift`, `Managers/Database/DMPlaylistOrder.swift`,
`Core/PlaylistFile/PlaylistOrder.swift`.

## 8. Play a card without opening it

On Home > Albums, Artists, Album Artists, Composers, Genres, Decades and Years:

- A white play button shows in the middle of a card's artwork while the pointer is over it,
  and the artwork grows slightly; while the pointer is on the button the artwork also blurs
  behind it. It plays the card without opening its page.
- Right-click a card: **Play**, **Shuffle**, **Play Next** and **Add to Queue** come before
  the existing Pin and Merge items.
- An album plays in disc and track order. An artist or category plays album by album, each in
  disc and track order. Play turns shuffle off and Shuffle turns it on, as on the detail page.
- Play Next on an empty queue plays the card from its first track instead of starting at its
  last one.

Discover's carousels do not have these yet.

Code: `Views/Components/EntityQuickPlay.swift`, `Views/Components/EntityGridView.swift`,
`Views/Home/EntityTypeView.swift` (`tracksToPlay`).

## 9. Add to Playlist checks every playlist

A track's **Add to Playlist** menu marks each playlist that already holds it with a checkmark,
also before that playlist has been opened. Upstream compared against the playlist's loaded
tracks, which stay empty until the playlist is opened, so the checkmark was missing and choosing
the playlist did nothing visible. Choosing a checked playlist still removes the track.

Code: `Views/Components/TrackContextMenu.swift`, `Managers/Playlist/PMTrackUpdate.swift`
(`playlistIDs(containing:)`), `Managers/Database/DMPlaylists.swift`.

## 10. The app is named Geosmin

The app bundle, menu bar, Dock, About window and the app's own text say Geosmin (Debug:
Geosmin Dev). The bundle identifier stays `org.Petrichor` (Debug `org.Petrichor.debug`) and the
Swift module stays `Petrichor`, so the sandbox container, database, settings, keychain items and
folder bookmarks of an existing install carry over. Text that points at upstream keeps the
upstream name: the Petrichor User Guide, the repository and issue links, and the Report a
Problem thanks.

Code: `Petrichor.xcodeproj` (`PRODUCT_NAME`, `INFOPLIST_KEY_CFBundleDisplayName`,
`PRODUCT_MODULE_NAME`), user-facing strings in Swift and `Resources/Localizable.xcstrings`.

## 11. Floating glass player bar

On macOS 26 and later the player bar floats above the bottom of the window as a rounded
Liquid Glass panel, inset from the edges, and lists scroll on under it. While "Tint interface
with album artwork colors" is on, the glass takes a light wash of the artwork's main color;
artist and album text is drawn a little stronger so it stays readable over light artwork.
The "Player bar background style" choice is hidden there because the glass replaces it.

Inside the bar: the artwork corners follow the bar's curve, the play button is tinted glass,
the buttons on the right are bare icons (queue or lyrics, while shown, become tinted glass),
the format details read as plain text (`FLAC · 96.0 kHz · Stereo`), and the volume
percentage shown while dragging floats in a glass capsule. The Home / Library / Playlists
switcher in the toolbar marks the selected section with a neutral glass lozenge, like the
system's segmented controls, instead of a solid accent pill.

macOS 15 keeps the full-width bar, its controls, the accent pill and the background setting.

Code: `Views/Components/PlayerBarGlass.swift`, `Views/Main/PlayerView.swift`,
`Views/Main/ContentView.swift`, `Views/Settings/AppearanceTabView.swift`,
`Views/Components/Widgets/TabbedButtons.swift`.

## 12. Geosmin icon and accent color

The app icon keeps Petrichor's glass music notes over a faint play triangle, on a warm
orange-to-violet gradient instead of blue (Debug: the same notes in that gradient on a light
gray plate). The app's accent color, used for selections, the selected toolbar tab and the
playing row, is a coral rose from the middle of that gradient (lighter in dark mode). It
applies while the system accent color is set to Multicolor; a color chosen in System Settings
still wins.

Highlights the app draws itself use the icon's orange-to-violet gradient instead of the flat
accent: the selected sidebar row, the selected item in the Library and Folders columns, the
playing row in the Play Queue, the selected tab on macOS 15, and the played part of the
progress bar while "Tint interface with album artwork colors" is off (the gradient spans the
whole track, so its colors are revealed as the song plays). The Mini Player and Immersive
queues keep the artwork color. System controls (toggles, checkboxes, the volume slider,
focus rings, menus) take a single color, so they stay coral.

Code: `Views/Components/AccentGradient.swift`, `Views/Components/Sidebar/SidebarItemRow.swift`,
`Views/Folders/FolderSidebarView.swift`, `Views/Main/PlayQueueView.swift`,
`Views/Main/PlayerProgressBar.swift`, `Views/Components/Widgets/TabbedButtons.swift`;
`Resources/AppIcon.icon`, `Resources/AppIconDev.icon` (Icon Composer documents),
`Resources/Assets.xcassets/AccentColor.colorset`, and the rendered
`Resources/Assets.xcassets/DefaultAppIcon.imageset/AppIcon.png` (About window) and
`.github/assets/DefaultAppIcon.png` (README), exported with Xcode's `ictool`.

## 13. Glass sidebar and side panel, lists under the toolbar

On macOS 26 and later the main window follows the App Store's layout:

- The left sidebar is a rounded Liquid Glass panel inset from the window edges. It reaches
  up to the top of the window, so the window buttons sit inside it, while its items start
  below the toolbar.
- The right panel (Play Queue, Lyrics, Track Info) is a glass panel too, below the toolbar.
- Discover scrolls on under the toolbar, with the system's soft blur at the top edge; its
  section titles scroll with the page instead of pinning. Elsewhere the list's header (title,
  sort and options) has no band, and the rows fade out beneath it.
- Lists scroll on under the player bar. Rows show through the top of its glass and fade out
  before the gutter below it.
- The Library column has no material of its own, so it shares the window background with the
  track list.
- Hairlines that only split regions are gone: under the toolbar, under the headers, below a
  playlist's header, and between the glass panels and the content (the gap between them is
  still where you drag to resize). The empty header row at the top of the Home and Library
  sidebars is gone too. The line between the Library column and the track list stays, as
  that is where it resizes.
- The player bar's margin matches the panels' (10 pt), so their edges line up.

Known limits: a track table's column titles (Title, Artist…) are drawn by AppKit on an
opaque row, so rows pass behind it; the Albums and Artists grids are an AppKit view and stay
below their header.

macOS 15 keeps the edge-to-edge columns, the hairlines and the opaque headers.

Code: `Views/Components/GlassPanel.swift`, `Views/Components/ScrollHeaderBar.swift`,
`Views/Components/PersistentSplitView.swift`, `Views/Components/ListHeader.swift`,
`Views/Main/ContentView.swift`, the sidebars (`HomeSidebarView`, `LibraryTypeSidebarView`,
`LibrarySidebarView`, `PlaylistSidebarView`, `FolderSidebarView`), the side panels
(`PlayQueueView`, `TrackLyricsView`, `TrackDetailView`) and the content views (`DiscoverView`,
`HomeView`, `EntityTypeView`, `LibraryView`, `FoldersView`, `InternetRadioView`,
`PlaylistDetailView`).

## 14. DTS inside WAV files

Surround rips are often DTS streams saved as `.wav` files whose header claims plain 16-bit
stereo PCM. They used to play as hiss; they now play as music.

Crescendo picks its decoder by file extension, and `.wav` goes to Core Audio, which believes
the header. So when a `.wav` file is scanned, its first 128 KB are checked for DTS frames, and
one that has them is recorded with the codec `dts`. When such a track is queued, the engine is
handed a symbolic link ending in `.dts` (in the app's temporary folder), which goes to FFmpeg.
The file itself is not changed.

The library, player bar and track info show such a file as DTS with its real channel count,
for example "6.1 Surround", and without the Lossless badge.

Known limits: a file scanned before this feature still hisses until the next full refresh
(Settings > Library, hold ⌘ on the refresh button). DTS that starts after about 0.5 seconds of
silence is not noticed. FFmpeg mixes the channels down to stereo without lowering the level, so
loud passages can clip; a lower preamp avoids that. Apple's peak limiter as a Crescendo audio
unit was tried and dropped: left on, it cuts 2 ms at every gapless boundary, and switching it
mid-queue clicks.

Code: `Core/Playback/DTSWave.swift`, `Core/Playback/CrescendoPlaybackBackend.swift`,
`Core/Metadata/CrescendoMetadataReader.swift`, `Models/Core/AudioFormatDescribing.swift`,
`Managers/PlaybackQueueMirror.swift`.

## 15. View a playlist by album

The button left of the sort menu in a playlist's header chooses how the playlist is shown:

- **Songs**: the plain list.
- **Grouped by Album**: the same list divided by album, each with a play button.
- **Albums**: a grid of album covers. A card counts, plays and opens only the tracks the
  playlist holds, not the whole album. **Albums** above an opened album leads back to the grid,
  at the place it was left.

Each playlist remembers its own choice. Smart playlists have it too; station collections don't.
Only the view changes: the playlist and its file keep their order.

The sort menu orders the albums in both views:

| Sorted by | Albums | Tracks within an album |
|---|---|---|
| Custom | where their first track stands in the playlist | playlist order |
| Album, Artist, Genre, Year, Date added | by that field | disc and track number |
| Track number | A to Z | disc, then track number |
| Anything else | A to Z | by that field |

Over the grid the menu offers only what moves the covers: Album, Artist, Genre, Year, Date added
and Custom, without the row size. It ticks Album when the playlist is sorted by anything else, as
the covers then stand A to Z. An opened album has the full menu.

A sort chosen in a playlist stays with that playlist: it changes neither another playlist that
is open in a hidden tab nor the library's track list, and its direction survives a relaunch.

Ascending / Descending turns the part that is sorted by the field. The header's Play plays what
is shown, in that order: the whole playlist album by album, or only the opened album.

Code: `Core/PlaylistAlbums.swift` (grouping and order, Foundation only),
`Models/Core/PlaylistAlbum.swift`, `PlaylistAlbumKey.swift`, `Models/Enums/SongListViewType.swift`,
`Views/Components/SongListViewTypeMenu.swift`, `AlbumGridStack.swift` (both shared with
[artist pages](#18-view-an-artist-by-album)), `Views/Playlists/PlaylistAlbumsView.swift`,
`PlaylistAlbumGridView.swift`, `PlaylistTrackList.swift`, `PlaylistDetailView.swift`,
`Views/Components/TrackViews/TrackTableView.swift`, `TrackTableOptionsDropdown.swift` (the sort
menu), `Managers/PlaylistSortManager.swift` (the
remembered choices), `Utilities/TrackSortChange.swift` (which list a sort change is for).

## 16. Deleted duplicates leave the library, their song stays in playlists

With **Hide duplicate songs** on, a scan did not notice that the file of a hidden copy was gone.
The copy stayed in the library, and once the visible copy was moved or deleted too, the missing
one could take its place and hide the real song. A scan now drops every track whose file is
missing, hidden or not.

When another copy of the song stays in the library, it takes the deleted one's place: the same
position and date added in every playlist, the line in a playlist file, and its favorite, play
count and last played date on top of the copy's own. A playlist that already holds the copy keeps
it where it is. The same goes for **Move to Trash**, whose Undo gives everything back.

Copies are tracks with the same title, artist, album and year, and about the same length.

Known limits:

- A missing copy left by an earlier version stays until the folder changes or the next full
  refresh (Settings > Library, hold ⌘ on the refresh button).
- The other copy must have been in the library before the deletion. A file swapped for another
  between two scans is not recognized as a copy.
- A playlist file that cannot be reached at that moment keeps naming the deleted file. The next
  sync then finds the copy only if it has the same file name; otherwise the song leaves the
  playlist in the app and its line stays in the file.

Code: `Managers/Database/DMRemainingCopies.swift`, `removeDeletedTracks` in
`Managers/Database/DMFolders.swift`, `replaceInPlaylistFiles` in
`Managers/Playlist/PMPlaylistFiles.swift`, `Managers/Playlist/PMTrashTrack.swift`,
`Managers/Database/DMTrashRestore.swift`, `Core/PlaylistFile/PlaylistFileReplacement.swift`,
`replaceEntries` in `Managers/Playlist/PlaylistFolderSync.swift`.

## 17. Make Geosmin the default player

**Settings > General > Default Player** lists the file types Geosmin can open, each with the app
that opens it now. Tick some (or **Select All**) and press **Make Default**: double-clicking such
a file in Finder then opens it in Geosmin, without Get Info > Change All for each type.

- macOS asks for confirmation once per type. The questions come one after another, and **Stop**
  skips the ones not asked yet.
- The app shown is always the one macOS reports, read again after every answer and whenever
  Geosmin becomes active. A type whose change was declined keeps its app; one that macOS could
  not change is named under the list.
- A type Geosmin already opens is ticked, can't be changed there, and is never asked for. To hand
  it to another app, use Get Info > Change All in Finder.
- Extensions of one type change together: `.ogg`, `.oga` and `.opus`; `.m3u` and `.m3u8`.

The list is what the engine plays, plus M3U, as far as macOS on that Mac knows the extension as an
audio type. Often it has no type at all for `.ape`, `.wv`, `.mka`, `.dsf`, `.dff`, `.mpc` and
`.tta`. `.m4b` audiobooks aren't listed because Geosmin doesn't play them.

Code: `Managers/DefaultPlayerManager.swift`, `Core/DefaultPlayer/`,
`Views/Settings/DefaultPlayerSection.swift`.

## 18. View an artist by album

The page of an artist, album artist or composer has the view button of
[playlists](#15-view-a-playlist-by-album), left of the sort menu. Each view has the sort menu that
fits it:

| View | Shows | Sort menu |
|---|---|---|
| **Songs** | the plain list | the tracks, with the sort shared by every plain list in the library |
| **Grouped by Album** | the list divided by album | **Sort albums by** (Album name, Year, Date added), and the tracks within an album |
| **Albums** | a grid of album covers | the albums only, without the row size; in an opened album, the tracks |

- The order of the albums is one choice for every artist. The grid, the grouped list and the
  Library tab's **Sort groups by** all follow it.
- Sorted by year, albums without a year stand last in both directions. Albums of the same year
  or date stand A to Z.
- The sort within an album belongs to the open page: it starts at the track number each time, and
  leaves the library's sort alone.
- A card counts, plays and opens only the artist's own tracks on that album. **Albums** above an
  opened album leads back to the grid, at the place it was left.
- The header's Play plays what is shown, in that order: every album, or only the opened one.

The view is remembered for each artist, because a grid of covers suits the few with many albums.
It goes by name: an artist has the same view on their artist, album artist and composer pages.
An artist without a choice follows **Group tracks by** in the Library tab's sort menu: Album, the
default, gives Grouped by Album, and None gives Songs.

Code: `Models/Core/ArtistViewTypes.swift` (the remembered choices), `AlbumEntity+Tracks.swift` (a
card), `Track+FavoriteChanges.swift`,
`Views/Home/EntityDetailView.swift`, `ArtistAlbumsView.swift`,
`Views/Components/ArtistAlbumSortMenu.swift`, `AlbumGridStack.swift`,
`SongListViewTypeMenu.swift`, `TrackViews/ArtistTrackGrouper.swift` (grouping and order),
`TrackViews/TrackTableOptionsDropdown.swift`.

## 19. Match the output sample rate to each song

**Settings > General > Playback > Match output sample rate** switches the output device to the
sample rate of each song or stream as it starts, so macOS doesn't convert it. Off by default.

- It changes only the device macOS plays to, and only a wired one with a choice of rates: a USB
  DAC, USB headphones, the Mac's own speakers. Bluetooth and AirPlay devices (their rate is fixed
  by the link), virtual and aggregate devices, and a device another app holds exclusively are left
  alone, as is a device whose kind CoreAudio doesn't report.
- When the device can't run at the song's rate but has higher ones, it takes the lowest higher
  rate that is a whole multiple of the song's (24 kHz gives 48), else the lowest higher rate.
  When every rate is lower, it takes the device's top rate, or a rate that divides the song's
  evenly and is nearly as high (96 kHz on headphones that stop at 48 kHz gives 48; 88.2 kHz
  gives 44.1).
- Switching to another device while a song or stream is loaded applies its rate to the new
  device. After Stop, a newly plugged device is left alone; when the queue just runs out, the
  last song's rate still applies.
- A change of rate makes the device reconfigure, which leaves it silent for a moment: about 0.2 s
  for the Mac's speakers, 1.5 to 2.5 s for some USB headphones. The engine goes on counting
  through it, so Geosmin then takes the song back to where it stood when the rate was set: a
  song whose rate differs from the one before starts after the silence, from its beginning. A
  stream can't go back and loses that moment. A seek made during the switch is kept. With
  crossfade on, the engine reports the next song as started only once the overlap ends:
  the overlap plays at the old rate (macOS converts it), then the switch and its silence follow.
- The device keeps the last rate set when the option is turned off. Other apps keep playing;
  macOS converts their sound to the new rate.

A song's rate is the one read from its file when it was added or opened; the rate the engine
decoded is used for streams and for files whose rate couldn't be read. A song resumed at its
saved position after a relaunch is matched too. A stream's rate is followed when the engine
reports its format: at the start, after a reconnect, then at the next title change or buffering
event, so a stream that changes rate mid-way without any of these keeps the old one. A rate
another app sets on the device is put right at the next song. Volume below 100% in Geosmin, the
equalizer, ReplayGain and crossfade still change the samples.

Code: `Core/Playback/OutputRateChoice.swift` (the choice), `Managers/OutputSampleRateManager.swift`
(CoreAudio), `PlaybackManager.followSourceSampleRate()` and the calls to it and to
`OutputSampleRateManager.sourceDidChange` in `PlaybackManager.swift` and `PlaybackRadio.swift`,
`PlaybackManager.audioPlayerDidChangeAudioRoute` (the way back after a switch, fed by Crescendo's
route event through `CrescendoPlaybackBackend.swift` and `PlaybackEngine.swift`),
`Views/Settings/GeneralTabView.swift`.

## Tests

The project has no test target. Logic that builds without the rest of the app,
most of it in `Core/`, is checked by plain Swift programs:

```sh
sh Tests/run.sh
```

It compiles `Core/EntitySearch.swift`, `Core/PlaylistAlbums.swift`, `Core/PlaylistFile/`,
`Core/Playback/DTSWave.swift`, `Core/Playback/OutputRateChoice.swift`, `Core/DefaultPlayer/` and
`Managers/DefaultPlayerManager.swift` with
the checks in `Tests/` and prints one `PASS` line per program. Everything else was verified by hand
on a Debug build.
