import SwiftUI

/// Stage mode's measures (9.4): the title row 6 pt below the top of the safe area and, scrolled to
/// the top, the mode switch 24 pt below it and the tiles 24 pt below the switch, 142 pt below the
/// top of the safe area. The switch and the tiles scroll together under the title row.
enum StageLayout {
    static let titleTop: CGFloat = 6
    static let titleRowHeight: CGFloat = 48
    static let modeSwitchGap: CGFloat = 24
    static let modeSwitchHeight: CGFloat = DockLayout.modeSwitchHeight
    static let tilesGap: CGFloat = 24
    /// Between the columns and between the rows.
    static let tileGap: CGFloat = 10
    /// The last row scrolls up to 16 pt above the bottom of the safe area.
    static let bottomPadding: CGFloat = 16
    /// A row in which a name takes two lines; other rows are 112 pt.
    static let tallRowHeight: CGFloat = 120

    /// The grid's top below the top of the safe area, scrolled to the top.
    static var gridTop: CGFloat {
        titleTop + titleRowHeight + modeSwitchGap + modeSwitchHeight + tilesGap
    }
}

/// Where the grid scrolls when a tap starts a tile (9.4). Measures are in the scroll view's content,
/// whose top is the top of what scrolls: the mode switch's gap.
enum StageScroll {
    /// Shown above the row before the tapped one, or below the row after it: the bottom padding.
    static let margin: CGFloat = StageLayout.bottomPadding

    /// The top of what is to be shown, or nil to stay. The first row scrolls to the top. The tapped
    /// row cut off at the top scrolls down to show the row before it and the margin above; cut off
    /// at the bottom, up to show the row after it and the margin below. In view, it scrolls for a
    /// cut-off neighbour, the next one first; the margin alone hidden is no reason. The tapped row
    /// wins over a neighbour. Clamped to the content.
    static func target(
        visibleTop: CGFloat, visibleHeight: CGFloat, contentHeight: CGFloat,
        row: ClosedRange<CGFloat>, previousRow: ClosedRange<CGFloat>?, nextRow: ClosedRange<CGFloat>?,
        isFirstRow: Bool, margin: CGFloat = StageScroll.margin
    ) -> CGFloat? {
        let visibleBottom = visibleTop + visibleHeight
        let maxTop = max(contentHeight - visibleHeight, 0)
        // Down: the row before and the margin above it, keeping the tapped row's bottom in view.
        var showingPrevious: CGFloat {
            max((previousRow?.lowerBound ?? row.lowerBound) - margin, row.upperBound - visibleHeight)
        }
        // Up: the row after and the margin below it, keeping the tapped row's top in view.
        var showingNext: CGFloat {
            min((nextRow?.upperBound ?? row.upperBound) + margin - visibleHeight, row.lowerBound)
        }
        let target: CGFloat
        if isFirstRow {
            target = 0
        } else if row.lowerBound < visibleTop {
            target = showingPrevious
        } else if row.upperBound > visibleBottom {
            target = showingNext
        } else if let nextRow, nextRow.upperBound > visibleBottom {
            target = showingNext
        } else if let previousRow, previousRow.lowerBound < visibleTop {
            target = showingPrevious
        } else {
            return nil
        }
        let clamped = min(max(target, 0), maxTop)
        return abs(clamped - visibleTop) < 0.5 ? nil : clamped
    }
}

/// Stage mode (9.4), full screen over the metronome screen: the setlist's songs as large tiles.
struct StageModeView: View {
    @Environment(MetronomeModel.self) private var model
    @State private var scrollPosition = ScrollPosition()
    /// Not observed, so that scrolling and layout do not redraw the view.
    @State private var measures = StageScrollMeasures()

    var body: some View {
        GeometryReader { proxy in
            let sideMargin = proxy.size.width < MetronomeLayout.narrowWidth
                ? MetronomeLayout.narrowSideMargin : Theme.sideMargin
            VStack(spacing: 0) {
                titleRow
                    .frame(height: StageLayout.titleRowHeight)
                    .clearsWindowControls()
                    .padding(.top, StageLayout.titleTop)
                    .padding(.horizontal, sideMargin)
                // Only the title row stays in place: the mode switch scrolls with the tiles and goes
                // under it, as the library's tabs scroll with their list. The margins are inside
                // the scroll view, so the playing tile's glow is not cut.
                ScrollView {
                    VStack(spacing: StageLayout.tilesGap) {
                        // The dock's switch, on the ink background, so its track is surface.
                        DockModeSwitch(trackFill: Theme.surface)
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: StageLayout.tileGap), count: 2),
                            spacing: StageLayout.tileGap
                        ) {
                            ForEach(model.stageTiles) { tile in
                                StageTileView(tile: tile) { tap(tile.id) }
                                    .onGeometryChange(for: CGRect.self) {
                                        $0.frame(in: .named(Self.contentSpace))
                                    } action: { measures.tileFrames[tile.id] = $0 }
                            }
                        }
                    }
                    .padding(.top, StageLayout.modeSwitchGap)
                    .padding(.bottom, StageLayout.bottomPadding)
                    .padding(.horizontal, sideMargin)
                    .coordinateSpace(.named(Self.contentSpace))
                }
                .scrollPosition($scrollPosition)
                .onScrollGeometryChange(for: ScrollGeometry.self) { $0 } action: { _, geometry in
                    measures.geometry = geometry
                }
                // While a tile plays, the grid stays where it is.
                .scrollDisabled(model.stagePlayingSongID != nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ink.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    nonisolated private static let contentSpace = "stageContent"

    /// A tap on a tile; one that starts it scrolls its row into view (9.4).
    private func tap(_ id: UUID) {
        let target = scrollTarget(for: id)
        model.tapStageTile(id)
        guard model.stagePlayingSongID == id, let target else { return }
        withAnimation { scrollPosition.scrollTo(y: target) }
    }

    /// The content offset that shows the tile's row as StageScroll says, or nil to stay.
    private func scrollTarget(for id: UUID) -> CGFloat? {
        let ids = model.stageTiles.map(\.id)
        guard let geometry = measures.geometry, let index = ids.firstIndex(of: id),
              let frame = measures.tileFrames[id] else { return nil }
        let row = frame.minY...frame.maxY
        let gap = StageLayout.tileGap, tall = StageLayout.tallRowHeight
        // The lazy grid may not have laid out a neighbouring row, or its frame may be from before a
        // change: such a row is taken as a tall row, a gap from the tapped one.
        let previousIndex = (index / 2 - 1) * 2
        let previousRow: ClosedRange<CGFloat>? = index >= 2
            ? measuredRow(ids[previousIndex]) { abs($0.upperBound + gap - row.lowerBound) < 1 }
                ?? (row.lowerBound - gap - tall)...(row.lowerBound - gap)
            : nil
        let nextIndex = (index / 2 + 1) * 2
        let nextRow: ClosedRange<CGFloat>? = nextIndex < ids.count
            ? measuredRow(ids[nextIndex]) { abs($0.lowerBound - gap - row.upperBound) < 1 }
                ?? (row.upperBound + gap)...(row.upperBound + gap + tall)
            : nil
        // The container's size leaves out the insets, such as the home indicator's.
        let insetTop = geometry.contentInsets.top
        let target = StageScroll.target(
            visibleTop: geometry.contentOffset.y + insetTop, visibleHeight: geometry.containerSize.height,
            contentHeight: geometry.contentSize.height, row: row, previousRow: previousRow, nextRow: nextRow,
            isFirstRow: index < 2)
        return target.map { $0 - insetTop }
    }

    /// The tile's row as last measured, if it fits where the row should be.
    private func measuredRow(
        _ id: UUID, where fits: (ClosedRange<CGFloat>) -> Bool
    ) -> ClosedRange<CGFloat>? {
        guard let frame = measures.tileFrames[id] else { return nil }
        let row = frame.minY...frame.maxY
        return fits(row) ? row : nil
    }

    /// The setlist's name with `Stage mode` under it at the left, and `Done` at the right, set
    /// as Sync mode's title row.
    private var titleRow: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(setlistName)
                    .textStyle(.stageTitle)
                    .foregroundStyle(Theme.dialWhite)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text("Stage mode")
                    .textStyle(.subtitle)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // One heading: the setlist's name, then "Stage mode".
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Button { model.leaveStageMode() } label: {
                Text("Done")
                    .textStyle(.doneButton)
                    .foregroundStyle(Theme.amber)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!model.canLeaveStageMode)
            .opacity(model.canLeaveStageMode ? 1 : 0.4)
        }
    }

    private var setlistName: String {
        model.stageMode.flatMap { model.library.setlist(id: $0.setlistID) }?.name ?? ""
    }
}

/// The scroll view's geometry and the tiles' frames in its content, kept for a tap.
private final class StageScrollMeasures {
    var geometry: ScrollGeometry?
    var tileFrames: [UUID: CGRect] = [:]
}
