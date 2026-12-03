import SwiftUI

/// The dock's measures (6.7, 6.12): a 228 pt card with 12 pt padding at the top and the sides and
/// 18 pt at the bottom, holding the mode switch, the content row and the transport row 10 pt
/// apart. Widths are worked out from the dock's own width, 342 pt in the design.
enum DockLayout {
    static let height: CGFloat = 228
    static let topPadding: CGFloat = 12
    static let bottomPadding: CGFloat = 18
    static let sidePadding: CGFloat = 12
    static let rowGap: CGFloat = 10
    static let modeSwitchHeight: CGFloat = 40
    static let contentRowHeight: CGFloat = 70
    static let transportHeight: CGFloat = 68
    /// The transport row stands 4 pt in from each edge of the inner width.
    static let transportInset: CGFloat = 4
    /// Previous and Next, and the gap between each and the Start / Stop pill.
    static let stepButtonSize: CGFloat = 44
    static let transportGap: CGFloat = 12
    /// Track content's file-name row and progress bar stand 6 pt in from each edge of the inner
    /// width, and so does the right edge of Metronome content's Reset pill.
    static let contentInset: CGFloat = 6
    /// The readout's time stands 12 pt in from the inner width's edge, the bar count 12 pt after it.
    static let readoutInset: CGFloat = 12
    static let readoutGap: CGFloat = 12
    static let fileNameRowHeight: CGFloat = 30
    static let progressBarHeight: CGFloat = 22
    /// Each of the progress bar's times stands in a fixed slot, 10 pt from the line.
    static let timeSlotWidth: CGFloat = 40
    static let timeGap: CGFloat = 10

    /// 318 pt in the design.
    static func innerWidth(dockWidth: CGFloat) -> CGFloat {
        dockWidth - 2 * sidePadding
    }

    /// 310 pt in the design.
    static func transportWidth(dockWidth: CGFloat) -> CGFloat {
        innerWidth(dockWidth: dockWidth) - 2 * transportInset
    }

    /// Metronome content's Start / Stop pill takes the width Previous, Next and the two gaps
    /// leave: 198 pt in the design.
    static func startStopWidth(dockWidth: CGFloat) -> CGFloat {
        transportWidth(dockWidth: dockWidth) - 2 * stepButtonSize - 2 * transportGap
    }

    /// Track content's file-name row and progress bar: 306 pt in the design.
    static func trackRowWidth(dockWidth: CGFloat) -> CGFloat {
        innerWidth(dockWidth: dockWidth) - 2 * contentInset
    }

    /// The progress bar's line between the two time slots: 206 pt in the design.
    static func progressLineWidth(dockWidth: CGFloat) -> CGFloat {
        trackRowWidth(dockWidth: dockWidth) - 2 * timeSlotWidth - 2 * timeGap
    }
}

/// One segment of the dock's mode switch, which is the Backing tracks switch (6.7, 7.12).
struct DockModeSegment: Equatable {
    let title: String
    /// `Backing track` turns backing tracks on, `Metronome` off.
    let backingTracksOn: Bool
    let isSelected: Bool
    /// Drawn at 40 % and doing nothing while playing.
    let isDimmed: Bool

    /// `Metronome` and `Backing track`, in that order.
    static func segments(backingTracksOn: Bool, isPlaying: Bool) -> [DockModeSegment] {
        [("Metronome", false), ("Backing track", true)].map { title, on in
            DockModeSegment(title: title, backingTracksOn: on, isSelected: on == backingTracksOn, isDimmed: isPlaying)
        }
    }
}

/// The dock at the bottom of the screen: the mode switch, then Metronome content while Backing
/// tracks is off and Track content while it is on. Its size and place never change.
struct Dock: View {
    @Environment(MetronomeModel.self) private var model

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            VStack(spacing: DockLayout.rowGap) {
                DockModeSwitch(trackFill: Theme.ink)
                Group {
                    if model.playerContent == .track {
                        TrackContent(isOnDock: true)
                    } else {
                        MetronomeContent(dockWidth: width)
                    }
                }
                .frame(height: DockLayout.contentRowHeight + DockLayout.rowGap + DockLayout.transportHeight)
            }
            .padding(.top, DockLayout.topPadding)
            .padding(.horizontal, DockLayout.sidePadding)
            .padding(.bottom, DockLayout.bottomPadding)
        }
        .frame(maxWidth: .infinity)
        .frame(height: DockLayout.height)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.sheetRadius, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

/// `Metronome` and `Backing track`, the selected one filled surface selected with its label in
/// dial white, the other muted. Nothing in it is amber. Works only while stopped. Its track is ink
/// on the dock's surface card and surface in stage mode, on the ink background.
struct DockModeSwitch: View {
    @Environment(MetronomeModel.self) private var model
    let trackFill: Color

    var body: some View {
        let segments = model.modeSegments
        HStack(spacing: 0) {
            ForEach(segments, id: \.title) { segment in
                Button {
                    model.setBackingTracksOn(segment.backingTracksOn)
                } label: {
                    Text(segment.title)
                        .textStyle(.segmentLabel)
                        .foregroundStyle(segment.isSelected ? Theme.dialWhite : Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(segment.isSelected ? Theme.surfaceSelected : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(segment.isDimmed)
                .accessibilityAddTraits(segment.isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .frame(height: DockLayout.modeSwitchHeight)
        .background(trackFill, in: Capsule())
        .opacity(model.isPlaying ? 0.4 : 1)
    }
}
