import SwiftUI

struct EntityGridView<T: Entity>: View {
    let entities: [T]
    /// Per entity id, an extra line saying why a search lists the card.
    var captions: [UUID: String] = [:]
    /// The grid scrolls back to the top whenever this changes.
    var scrollResetID = ""
    /// The tracks a card plays, in order. When set, each card gets a play button while
    /// hovered and Play, Shuffle, Play Next and Add to Queue at the top of its menu.
    var quickPlayTracks: ((T) -> [Track])?
    let onSelectEntity: (T) -> Void
    let contextMenuItems: (T) -> [ContextMenuItem]

    @EnvironmentObject private var playlistManager: PlaylistManager
    @State private var hoveredEntityID: UUID?
    @State private var scrollPosition = ScrollPosition()

    /// Captioned cards are a line taller, so a row mixing both kinds lines up at the artwork.
    private var columns: [GridItem] {
        [
            GridItem(
                .adaptive(minimum: ViewDefaults.gridArtworkSize, maximum: ViewDefaults.gridArtworkSize + 40),
                spacing: 16,
                alignment: captions.isEmpty ? .center : .top
            )
        ]
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(entities) { entity in
                    EntityGridItem(
                        entity: entity,
                        caption: captions[entity.id],
                        isHovered: hoveredEntityID == entity.id,
                        onSelect: {
                            onSelectEntity(entity)
                        },
                        onHover: { isHovered in
                            hoveredEntityID = isHovered ? entity.id : nil
                        },
                        onPlay: quickPlayTracks.map { tracks in
                            { EntityQuickPlay.perform(.play, tracks: tracks(entity), playlistManager: playlistManager) }
                        }
                    )
                    .contextMenu {
                        ForEach(menuItems(for: entity), id: \.id) { item in
                            contextMenuItem(item)
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .scrollPosition($scrollPosition)
        .onChange(of: scrollResetID) {
            scrollPosition.scrollTo(edge: .top)
        }
    }

    private func menuItems(for entity: T) -> [ContextMenuItem] {
        guard let quickPlayTracks else { return contextMenuItems(entity) }
        let playItems = EntityQuickPlay.menuItems(
            tracks: { quickPlayTracks(entity) },
            playlistManager: playlistManager
        )
        return playItems + contextMenuItems(entity)
    }

    @ViewBuilder
    private func contextMenuItem(_ item: ContextMenuItem) -> some View {
        ContextMenuItemView(item: item)
    }
}

// MARK: - Image Cache

final class EntityArtworkCache: @unchecked Sendable {
    static let shared = EntityArtworkCache()
    private let cache = NSCache<NSString, NSImage>()
    private let loadQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = max(2, ProcessInfo.processInfo.activeProcessorCount / 2)
        queue.qualityOfService = .utility
        return queue
    }()

    private static let pixelSize = Int(ViewDefaults.gridArtworkSize * 2)
    private static let bytesPerImage = pixelSize * pixelSize * 4

    init() {
        cache.countLimit = 500
        cache.totalCostLimit = 80 * 1024 * 1024
    }

    private func cacheKey(for entity: any Entity, isDark: Bool) -> NSString {
        // `artworkIdentity` defaults to "<id>-<artwork fingerprint>"; types with
        // lazily-rendered artwork override it. The scheme is in the key because procedural
        // artwork differs per appearance.
        "\(entity.artworkIdentity)-rendered-\(isDark ? "d" : "l")" as NSString
    }

    func getCachedImage(for entity: any Entity, isDark: Bool) -> NSImage? {
        cache.object(forKey: cacheKey(for: entity, isDark: isDark))
    }

    func loadImage(for entity: any Entity, isDark: Bool) async -> NSImage? {
        let key = cacheKey(for: entity, isDark: isDark)

        if let cached = cache.object(forKey: key) {
            return cached
        }

        // Bail before generating: a flick-scroll recycles tiles faster than they render, and
        // dead work here queues ahead of the tiles that are actually on screen.
        guard !Task.isCancelled else { return nil }

        guard let artworkData = await entity.resolvedArtworkData(isDark: isDark) else { return nil }

        return await loadQueue.renderArtwork { [self] in
            // Re-check cache, another operation may have loaded it while queued
            if let cached = cache.object(forKey: key) {
                return cached
            }

            let renderedImage = createRenderedImage(from: artworkData)

            if let image = renderedImage {
                cache.setObject(image, forKey: key, cost: Self.bytesPerImage)
            }

            return renderedImage
        }
    }
    
    private func createRenderedImage(from data: Data) -> NSImage? {
        guard let nsImage = NSImage(data: data),
              let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        // Rasterize at 2x to provide enough pixels for Retina displays
        let pointSize = ViewDefaults.gridArtworkSize
        let scale: CGFloat = 2
        let pixelSize = Int(pointSize * scale)
        let srcWidth = cgImage.width
        let srcHeight = cgImage.height

        // Aspect-fill: crop to centered square region from source
        let cropRect: CGRect
        if srcWidth > srcHeight {
            let offset = (srcWidth - srcHeight) / 2
            cropRect = CGRect(x: offset, y: 0, width: srcHeight, height: srcHeight)
        } else {
            let offset = (srcHeight - srcWidth) / 2
            cropRect = CGRect(x: 0, y: offset, width: srcWidth, height: srcWidth)
        }

        guard let croppedCG = cgImage.cropping(to: cropRect) else { return nil }

        // Draw into a square context with rounded corners via clipping path
        guard let context = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }

        let drawRect = CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
        let cornerRadius: CGFloat = 8 * scale
        let path = CGPath(roundedRect: drawRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        context.addPath(path)
        context.clip()
        context.interpolationQuality = .high
        context.draw(croppedCG, in: drawRect)

        guard let finalCG = context.makeImage() else { return nil }
        return NSImage(cgImage: finalCG, size: NSSize(width: pointSize, height: pointSize))
    }
}

// MARK: - Grid Item for Album and Artist views

private struct EntityGridItem<T: Entity>: View {
    let entity: T
    let caption: String?
    let isHovered: Bool
    let onSelect: () -> Void
    let onHover: (Bool) -> Void
    let onPlay: (() -> Void)?

    @State private var renderedImage: NSImage?

    @Environment(\.colorScheme)
    private var colorScheme

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if let image = renderedImage {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: ViewDefaults.gridArtworkSize, height: ViewDefaults.gridArtworkSize)
                        .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(width: ViewDefaults.gridArtworkSize, height: ViewDefaults.gridArtworkSize)
                        .overlay(
                            Group {
                                if entity is ArtistEntity {
                                    Text(entity.name.artistInitials)
                                        .font(.system(size: 40, weight: .medium, design: .rounded))
                                        .foregroundColor(.gray)
                                } else {
                                    // `SymbolImage`: category icons include custom asset symbols.
                                    SymbolImage(Icons.entityIcon(for: entity))
                                        .font(.system(size: 48))
                                        .foregroundColor(.gray)
                                }
                            }
                        )
                        .cornerRadius(8)
                        .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if isHovered, let onPlay {
                    playButton(onPlay)
                }
            }
            .task(id: artworkTaskID) {
                await loadArtwork()
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(entity.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(.primary)
                    .help(entity.displayName)

                if let albumEntity = entity as? AlbumEntity {
                    if let artistName = albumEntity.artistName {
                        Text(artistName)
                            .font(.system(size: 11))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .help(artistName)
                    }
                    
                    if let year = albumEntity.year {
                        Text(year)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .help(year)
                    }
                } else if let subtitle = entity.subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .help(subtitle)
                }

                if entity is AlbumEntity {
                    Text("\(entity.trackCount) songs")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                if let caption {
                    Label(caption, systemImage: Icons.magnifyingGlass)
                        .font(.system(size: 11))
                        .foregroundStyle(.tint)
                        .lineLimit(1)
                        .help(caption)
                        .accessibilityLabel("Matches \(caption)")
                }
            }
            .frame(width: ViewDefaults.gridArtworkSize, alignment: .leading)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isHovered ? Color(NSColor.selectedContentBackgroundColor).opacity(0.15) : Color.clear)
                .animation(.easeInOut(duration: 0.08), value: isHovered)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover(perform: onHover)
        .accessibilityActions {
            if let onPlay {
                Button("Play", action: onPlay)
            }
        }
    }

    /// Plays the card without opening it; shown only while the card is hovered.
    private func playButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: Icons.playFill)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Color.accentColor, in: Circle())
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(8)
        .help("Play")
        .accessibilityLabel("Play")
        .transition(.opacity)
    }
    
    // Scheme-qualified: procedural artwork has a light and a dark variant.
    private var artworkTaskID: String { "\(entity.artworkIdentity)-\(colorScheme)" }

    private func loadArtwork() async {
        let isDark = colorScheme == .dark

        // Serve cache hits synchronously to avoid placeholder flicker on scroll recycle
        if let cached = EntityArtworkCache.shared.getCachedImage(for: entity, isDark: isDark) {
            renderedImage = cached
            return
        }

        renderedImage = nil
        let image = await EntityArtworkCache.shared.loadImage(for: entity, isDark: isDark)

        guard !Task.isCancelled else { return }
        renderedImage = image
    }
}

// MARK: - Preview

#Preview("Album Grid") {
    let albums = [
        AlbumEntity(name: "Abbey Road", trackCount: 17, year: "1969", duration: 2832),
        AlbumEntity(name: "The Dark Side of the Moon", trackCount: 10, year: "1973", duration: 2580),
        AlbumEntity(name: "Led Zeppelin IV", trackCount: 8, year: "1971", duration: 2556),
        AlbumEntity(name: "A Night at the Opera", trackCount: 12, year: "1975", duration: 2628)
    ]

    EntityGridView(
        entities: albums,
        onSelectEntity: { album in
            Logger.debugPrint("Selected: \(album.name)")
        },
        contextMenuItems: { _ in [] }
    )
    .environmentObject(PlaylistManager())
    .frame(height: 600)
}
