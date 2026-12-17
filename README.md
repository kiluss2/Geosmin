<img width="170" src=".github/assets/DefaultAppIcon.png" alt="Geosmin App Icon" align="left"/>

<div>
<h3>Geosmin</h3>
<p>An offline music player for macOS.<br/>
A fork of <a href="https://github.com/kushalpandya/Petrichor">Petrichor</a> by Kushal Pandya.</p>
<a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/License-MIT-ffa726.svg?style=flat-square"></a>
<img src="https://img.shields.io/badge/platform-macOS%2015%2B-blue.svg?label=Platform&style=flat-square&logo=apple" alt="Platform: macOS 15+"/>
</div>

<br clear="left"/>

<div align="center">
<img src=".github/assets/geosmin_hero.png" width="824" alt="Geosmin on macOS 26 in light and dark mode: the Discover page between the glass sidebar and Play Queue panels, above the floating glass player bar tinted with the playing album's color"/>
</div>

---

## About this fork

Geosmin keeps everything Petrichor does and adds the features listed below. Petrichor is the
smell of rain on dry earth; geosmin is the compound in the soil that makes that smell, hence
the name.

The app shows the name Geosmin, but its bundle identifier is still `org.Petrichor`, so an
existing Petrichor library, settings and playlists carry over. Geosmin replaces Petrichor
rather than installing next to it.

Each feature is described in detail, with its code and commits, in [docs/FORK.md](docs/FORK.md).

### ✨ What Geosmin adds

**Liquid Glass look (macOS 26 and later)**

- The player bar floats above the bottom of the window as a rounded glass panel, washed with
  the main color of the playing track's artwork. Lists scroll on under it.
- Inside the bar: tinted glass play button, bare icon buttons, artwork corners that follow
  the bar's curve, and format details as plain text (`FLAC · 96.0 kHz · Stereo`).
- The Home / Library / Playlists switcher marks the selected section with a glass lozenge,
  like the system's segmented controls.
- The sidebar and the Play Queue float as glass panels, the sidebar reaching up to hold the
  window buttons, as in the App Store.
- Discover scrolls on under the toolbar with a soft blur, lists fade out under their headers,
  and the hairlines between regions are gone.
- macOS 15 keeps Petrichor's original layout.
- A new icon on a warm orange-to-violet gradient (on every macOS version): selections, the
  playing row and the progress bar use that gradient, and system controls a matching coral.

**Playing**

- **Play a card without opening it.** Album, artist and category cards on Home show a play
  button over their artwork on hover, and Play, Shuffle, Play Next and Add to Queue in their
  context menu.
- **Open audio files and M3U playlists from Finder** (Open With). They play for the session
  without being added to the library; renamed entries in an M3U are matched to the files
  beside it.
- **Make Geosmin the default player.** Settings > General lists every file type Geosmin can
  open and the app that opens it now; tick the ones to hand over, and macOS asks you to
  confirm each.
- **DTS inside WAV files** plays as music instead of hiss, and shows as DTS with its real
  channel count.
- **Scroll to the playing track** with a floating button in track lists.
- **Go to > Albums** works for every track, including ones opened from Finder.

**Library and playlists**

- **Playlist folders.** Choose a folder and every `.m3u` / `.m3u8` file in it becomes a
  playlist kept in step with its file: edits in the app are written to the file, changes made
  by other players are picked up, and moved or renamed tracks are repaired. Each file's
  original is backed up before the first write.
- **View a playlist by album.** Show any playlist as a plain list, grouped by album, or as a
  grid of album covers. Each playlist remembers its view and its own sort.
- **View an artist by album.** An artist's page has the same three views, and its albums sort by
  name, year or date added. Each artist's page remembers its view.
- **Undo removing tracks from a playlist** (⌘Z), back to their old positions.
- **Move to Trash, with Undo.** Trash a track's file from its context menu; Undo puts the
  file back with its play count, favorite, playlist positions and queue entries.
- **Deleting one copy of a song keeps it in your playlists.** Another copy in the library takes
  its place, with its position, favorite and play count. Files deleted outside the app leave
  the library on the next scan, hidden duplicates included.
- **Add to Playlist** shows a checkmark on every playlist that already holds the track.
- **Search Home pages in place.** Typing in the toolbar search on Home > Albums, Artists,
  Tracks or a pinned playlist narrows that page instead of jumping to the Library tab. A click
  outside the field or Esc leaves it and keeps the text.

### 🎧 Everything from Petrichor

- Supports over 40 audio file formats. See [Supported Formats](#-supported-formats) for the complete list.
- Map your music folders and browse your library in an organized view.
- Stream Internet Radio and organize saved stations into collections.
- Synced lyrics of a playing track when available, including ability to download missing lyrics.
- Create, import or export playlists.
- Smart playlists with conditional, negative, and regular-expression rules.
- Manage the play queue interactively using drag and drop.
- Browse music using folder view when needed.
- Pin _anything_ (almost!) to the sidebar for quick access to your favorite music.
- Navigate easily: right-click a track to go to its album, artist, year, etc.
- Native macOS integration with menubar and dock playback controls, plus dark mode support.
- Miniplayer and immersive mode.
- Gapless playback, Crossfade, ReplayGain volume normalization, Equalizer, Spatial Audio, and AirPlay 2 output.
- Last.fm scrobbling support.
- Shortcuts and Automation API support along with Siri.
- Works well with large libraries containing thousands of songs.

💡 **Tip**: like Petrichor, Geosmin relies heavily on tracks having good metadata for all its features to work well.

### 🎵 Supported Formats

Geosmin imports and plays the 46 file extensions below. The equivalent in-app list is generated from the playback engine itself, so it always reflects the build you are running.

| Format                  | Extensions                                          | Type                  |
| ----------------------- | --------------------------------------------------- | --------------------- |
| MP3 / MPEG Audio        | `.mp3` `.mp1` `.mp2` `.mpa` `.m1a` `.m2a` `.mpeg`   | Lossy                 |
| AAC                     | `.aac` `.m4a` `.m4r` `.adts` `.latm` `.loas` `.xhe` | Lossy                 |
| ALAC (Apple Lossless)   | `.alac` `.m4a`                                      | Lossless              |
| FLAC                    | `.flac`                                             | Lossless              |
| Ogg Vorbis              | `.ogg` `.oga` `.ogx`                                | Lossy                 |
| Opus                    | `.opus`                                             | Lossy                 |
| Speex                   | `.spx`                                              | Lossy                 |
| WAV                     | `.wav`                                              | Lossless              |
| Wave64                  | `.w64`                                              | Lossless              |
| AIFF                    | `.aiff` `.aif`                                      | Lossless              |
| APE (Monkey's Audio)    | `.ape`                                              | Lossless              |
| WavPack                 | `.wv`                                               | Lossless              |
| TTA (True Audio)        | `.tta`                                              | Lossless              |
| TAK                     | `.tak`                                              | Lossless              |
| Shorten                 | `.shn`                                              | Lossless              |
| Musepack                | `.mpc`                                              | Lossy                 |
| DSD                     | `.dsf` `.dff`                                       | Lossless              |
| WMA                     | `.wma`                                              | Lossy †               |
| AC-3                    | `.ac3`                                              | Lossy                 |
| E-AC-3                  | `.eac3` `.ec3`                                      | Lossy                 |
| DTS                     | `.dts`                                              | Lossy                 |
| AMR / AMR-WB            | `.amr` `.awb`                                       | Lossy                 |
| CAF (Core Audio Format) | `.caf` `.caff`                                      | Container<sup>1</sup> |
| Matroska Audio          | `.mka`                                              | Container<sup>1</sup> |
| AU / NeXT               | `.au` `.snd`                                        | Lossless              |
| Sound Designer II       | `.sd2`                                              | Lossless              |

<sup>1</sup> Containers hold whichever codec was used, and WMA exists in both lossy and lossless variants. The app reads the actual encoding from the file rather than guessing from the extension, so the Lossless badge on a track is always accurate.

**Not supported**: DRM-protected files (`.m4p`, `.aa`, `.aax`), audiobook containers (`.m4b`), tracker modules (`.mod`, `.it`, `.s3m`, `.xm`), RealAudio (`.ra`, `.ram`), and MIDI (`.mid`, `.midi`).

###  Requirements

- macOS 15 or later on a Mac with Apple Silicon (no Intel build: the bundled CrescendoKit
  library ships for Apple Silicon only). The Liquid Glass look needs macOS 26 or later.
- Xcode 26 or later to build it.

### ⚙️ Installation

The Petrichor `.dmg` and Homebrew cask install upstream Petrichor, not this fork. Quit
Petrichor before installing Geosmin: it is the same app to macOS and replaces it.

**Prebuilt:** download the `.dmg` from the latest
[release](https://github.com/kiluss2/Geosmin/releases/latest), open it and drag Geosmin to
Applications. The app is ad-hoc signed, not notarized, so on first launch macOS says it cannot
verify it: click **Done**, open **System Settings > Privacy & Security**, click **Open Anyway**
next to Geosmin, and confirm. A release can be older than this page: for the newest features,
build from source.

**From source:**

```sh
git clone https://github.com/kiluss2/Geosmin.git
cd Geosmin
xcodebuild -project Petrichor.xcodeproj -scheme Petrichor -configuration Release \
  CURRENT_PROJECT_VERSION=9999 CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= \
  -derivedDataPath build build
```

Then move `build/Build/Products/Release/Geosmin.app` to Applications. A build made on your own
Mac opens without the warning above.

`CURRENT_PROJECT_VERSION=9999` matters: the built-in updater still reads upstream Petrichor's
update feed, and a high build number keeps it from offering to replace Geosmin with Petrichor.

### 🚀 Get Started

Petrichor's [User Guide](https://github.com/kushalpandya/Petrichor/wiki) applies to Geosmin as
well; the features this fork adds are explained in [docs/FORK.md](docs/FORK.md).

### 🔒 Privacy & Data Access

- The app is sandboxed. Both the prebuilt release and a build from source are ad-hoc signed,
  not notarized.
- It has two permissions on macOS as follows;
  - **Read-write access**
    - To read user-selected files and folders. Write access is used for exporting M3U
      playlist files, for the playlist files in a chosen playlist folder, and for moving a
      track to the Trash when you ask for it.
  - **Network access**
    - To check for app updates (upstream Petrichor's feed; see Installation above).
    - Fetch artist images and bios from online sources (disabled by default)
    - Download track lyrics from the internet (disabled by default)
    - Stream Internet Radio stations (disabled by default)
    - Last.fm scrobbling (disabled by default, and needs your own API key in
      `Configuration/Secrets.xcconfig` when building)
      - App **does not** store your Last.fm username or password; it only receives a session key, which macOS may ask to keep in your Keychain.
    - Reporting issues from within the app
      - In a build from source this only offers to open a GitHub issue, unless you set
        `REPORT_ENDPOINT_URL` in `Configuration/Secrets.xcconfig`.
- It doesn't have any analytics on how you use the app.
- It never changes the contents or tags of your audio files. The only file changes it makes
  are the ones you ask for: writing playlist files and moving a track to the Trash.
- Your library data remains offline always.

## 🏗️ Development

### Why this fork

Geosmin started as a few fixes for a large personal library: opening files from Finder,
keeping playlists in step with M3U files shared with other players, and trashing bad
tracks. It grew into a set of changes and a new look that went too far from upstream to send
back as pull requests, so it now lives under its own name. Upstream Petrichor is still the
place for the original app and its releases.

### Implementation Overview

- Built with Swift and SwiftUI with some parts in AppKit for the best macOS integration.
- Once folders containing music files are added, the app scans them, extracts required metadata, and populates the SQLite database.
- The app never alters the contents or tags of your music files. It writes only playlist files (exports and playlist folders) and moves a track to the Trash when asked.
- Tracks searching is handled by [SQLite FTS5](https://www.sqlite.org/fts5.html).
- Playback and metadata reading are handled by [CrescendoKit](https://github.com/kushalpandya/CrescendoKit), which uses FFmpeg and TagLib for broad format support.

<details>
<summary>View Database Schema</summary>

```mermaid
erDiagram
    folders {
        INTEGER id PK "AUTO_INCREMENT"
        TEXT name "NOT NULL"
        TEXT path "NOT NULL UNIQUE"
        INTEGER track_count "NOT NULL DEFAULT 0"
        DATETIME date_added "NOT NULL"
        DATETIME date_updated "NOT NULL"
        BLOB bookmark_data "Security-scoped bookmark"
        TEXT shasum_hash "Folder content hash"
    }

    artists {
        INTEGER id PK "AUTO_INCREMENT"
        TEXT name "NOT NULL"
        TEXT normalized_name "NOT NULL UNIQUE"
        TEXT sort_name
        BLOB artwork_data
        TEXT bio
        TEXT bio_source
        DATETIME bio_updated_at
        TEXT image_url
        TEXT image_source
        DATETIME image_updated_at
        TEXT discogs_id
        TEXT musicbrainz_id
        TEXT spotify_id
        TEXT apple_music_id
        TEXT country
        INTEGER formed_year
        INTEGER disbanded_year
        TEXT genres "JSON array"
        TEXT websites "JSON array"
        TEXT members "JSON array"
        INTEGER total_tracks "NOT NULL DEFAULT 0 CHECK >= 0"
        INTEGER total_albums "NOT NULL DEFAULT 0 CHECK >= 0"
        DATETIME created_at "NOT NULL"
        DATETIME updated_at "NOT NULL"
    }

    albums {
        INTEGER id PK "AUTO_INCREMENT"
        TEXT title "NOT NULL"
        TEXT normalized_title "NOT NULL"
        TEXT sort_title
        BLOB artwork_data
        TEXT release_date
        INTEGER release_year "CHECK 1900-2100"
        TEXT album_type
        INTEGER total_tracks "CHECK >= 0"
        INTEGER total_discs "CHECK >= 0"
        TEXT description
        TEXT review
        TEXT review_source
        TEXT cover_art_url
        TEXT thumbnail_url
        TEXT discogs_id
        TEXT musicbrainz_id
        TEXT spotify_id
        TEXT apple_music_id
        TEXT label
        TEXT catalog_number
        TEXT barcode
        TEXT genres "JSON array"
        DATETIME created_at "NOT NULL"
        DATETIME updated_at "NOT NULL"
    }

    album_artists {
        INTEGER album_id FK "NOT NULL"
        INTEGER artist_id FK "NOT NULL"
        TEXT role "NOT NULL DEFAULT 'primary'"
        INTEGER position "NOT NULL DEFAULT 0"
    }

    genres {
        INTEGER id PK "AUTO_INCREMENT"
        TEXT name "NOT NULL UNIQUE"
    }

    tracks {
        INTEGER id PK "AUTO_INCREMENT"
        INTEGER folder_id FK "NOT NULL"
        INTEGER album_id FK
        TEXT path "NOT NULL UNIQUE"
        TEXT filename "NOT NULL"
        TEXT title
        TEXT artist
        TEXT album
        TEXT composer
        TEXT genre
        TEXT year
        REAL duration "CHECK >= 0"
        TEXT format
        INTEGER file_size
        DATETIME date_added "NOT NULL"
        DATETIME date_modified
        BLOB track_artwork_data
        BOOLEAN is_favorite "NOT NULL DEFAULT false"
        INTEGER play_count "NOT NULL DEFAULT 0"
        DATETIME last_played_date
        BOOLEAN is_duplicate "NOT NULL DEFAULT false"
        INTEGER primary_track_id FK
        TEXT duplicate_group_id
        TEXT album_artist
        INTEGER track_number
        INTEGER total_tracks
        INTEGER disc_number
        INTEGER total_discs
        INTEGER rating "CHECK 0-5"
        BOOLEAN compilation "DEFAULT false"
        TEXT release_date
        TEXT original_release_date
        INTEGER bpm
        TEXT media_type "Music/Audiobook/Podcast"
        INTEGER bitrate "CHECK > 0"
        INTEGER sample_rate
        INTEGER channels "1=mono, 2=stereo"
        TEXT codec
        INTEGER bit_depth
        TEXT sort_title
        TEXT sort_artist
        TEXT sort_album
        TEXT sort_album_artist
        TEXT extended_metadata "JSON"
        BOOLEAN lossless
    }

    playlists {
        TEXT id PK "UUID"
        TEXT name "NOT NULL"
        TEXT type "NOT NULL (regular/smart)"
        BOOLEAN is_user_editable "NOT NULL"
        BOOLEAN is_content_editable "NOT NULL"
        DATETIME date_created "NOT NULL"
        DATETIME date_modified "NOT NULL"
        BLOB cover_artwork_data
        TEXT smart_criteria "JSON"
        INTEGER sort_order "NOT NULL DEFAULT 0"
    }

    playlist_tracks {
        TEXT playlist_id FK "NOT NULL"
        INTEGER track_id FK "NOT NULL"
        INTEGER position "NOT NULL"
        DATETIME date_added "NOT NULL"
    }

    track_artists {
        INTEGER track_id FK "NOT NULL"
        INTEGER artist_id FK "NOT NULL"
        TEXT role "NOT NULL DEFAULT 'artist'"
        INTEGER position "NOT NULL DEFAULT 0"
    }

    track_genres {
        INTEGER track_id FK "NOT NULL"
        INTEGER genre_id FK "NOT NULL"
    }

    pinned_items {
        INTEGER id PK "AUTO_INCREMENT"
        TEXT item_type "NOT NULL (library/playlist)"
        TEXT filter_type "For library items"
        TEXT filter_value "Artist/album name"
        TEXT entity_id "UUID for entities"
        INTEGER artist_id "Database ID"
        INTEGER album_id "Database ID"
        TEXT playlist_id "For playlist items"
        TEXT display_name "NOT NULL"
        TEXT subtitle "For albums"
        INTEGER sort_order "NOT NULL DEFAULT 0"
        DATETIME date_added "NOT NULL"
    }

    artist_aliases {
        TEXT normalized_alias PK
        TEXT display_name "NOT NULL"
        INTEGER canonical_artist_id FK "NOT NULL"
        DATETIME created_at "NOT NULL"
    }

    album_aliases {
        TEXT normalized_key PK
        TEXT display_title "NOT NULL"
        INTEGER canonical_album_id FK "NOT NULL"
        DATETIME created_at "NOT NULL"
    }

    background_migrations {
        TEXT identifier PK
        DATETIME completed_at
        TEXT progress
        BOOLEAN resumable "DEFAULT true"
    }

    tracks_fts {
        INTEGER track_id "NOT INDEXED"
        TEXT title
        TEXT artist
        TEXT album
        TEXT album_artist
        TEXT composer
        TEXT genre
        TEXT year
    }

    folders ||--o{ tracks : contains
    albums ||--o{ album_artists : "has artists"
    artists ||--o{ album_artists : "appears on"
    albums ||--o{ tracks : contains
    artists ||--o{ track_artists : "appears in"
    tracks ||--o{ track_artists : "has artists"
    tracks ||--o{ tracks : "duplicate of"
    genres ||--o{ track_genres : "categorizes"
    tracks ||--o{ track_genres : "has genres"
    playlists ||--o{ playlist_tracks : contains
    tracks ||--o{ playlist_tracks : "appears in"
    tracks ||--|| tracks_fts : "searchable in"
    artists ||--o{ artist_aliases : "merged into"
    albums ||--o{ album_aliases : "merged into"
```

</details>

The fork adds two tables, `playlist_folders` and `playlist_files`, for playlist folders
(migration `fork_v1_playlist_files`; see [docs/FORK.md](docs/FORK.md#6-playlist-folders-playlists-kept-in-step-with-m3u-files)).

### Credits

Geosmin, like Petrichor, is built on these open source projects:

- [FFmpeg](https://ffmpeg.org/)
- [TagLib](https://taglib.org/)
- [GRDB.swift](https://github.com/groue/GRDB.swift/)
- [Sparkle](https://github.com/sparkle-project/Sparkle)

### Development Setup

- Install [Xcode](https://developer.apple.com/xcode/) 26 or later (macOS 15 or later).
- Clone the repository and open `Petrichor.xcodeproj` (the project, scheme and Swift module
  keep their upstream name `Petrichor`). The Debug build is named Geosmin Dev and has its own
  data, so it never touches the installed app's library.
- Optional: copy `Configuration/Secrets.xcconfig.template` to `Configuration/Secrets.xcconfig`
  for Last.fm, TMDB and problem-report credentials.
- Logic that builds without the rest of the app is checked by plain Swift programs: `sh Tests/run.sh`.

## 📝 License

- Geosmin is a fork of Petrichor, © Kushal Pandya, and like Petrichor is licensed under
  [MIT](LICENSE).
- GRDB.swift and Sparkle are licensed under MIT.
- The playback engine and metadata reader come from [CrescendoKit](https://github.com/kushalpandya/CrescendoKit) (proprietary, binary distribution), which dynamically links FFmpeg (LGPL-2.1-or-later) and statically embeds TagLib (MPL-1.1).

For complete third-party license information, see [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
If you like the app, consider [sponsoring Petrichor's author](https://github.com/sponsors/kushalpandya).
