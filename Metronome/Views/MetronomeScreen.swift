import SwiftUI

/// The one screen. Its layout is the same stopped and playing, so nothing moves on Start.
struct MetronomeScreen: View {
    @Environment(MetronomeModel.self) private var model
    /// Where the library opens, taken each time it is opened; nil while it is closed or closing.
    @State private var libraryOpening: LibraryView.Opening?
    /// True from the library's opening until it has gone, its slide down included.
    @State private var isLibraryUp = false
    @State private var isSettingsShown = false
    /// Follows the model's stage mode, but is set only once the library is out of the way.
    @State private var isStageShown = false
    /// The tempo typed on the dial.
    @State private var editors = InlineEditors()

    var body: some View {
        screen
            // Under stage mode the screen is out of reach, VoiceOver included.
            .accessibilityHidden(isStageShown)
            .environment(editors)
            // No keyboard squeezes the screen: the dial's own stays below the dial.
            .ignoresSafeArea(.keyboard)
            .background(Theme.ink.ignoresSafeArea())
            // However the library closes, its swipe down included.
            .sheet(item: $libraryOpening, onDismiss: libraryClosed) { opening in
                LibraryView(opening: opening)
                    .environment(model)
            }
            .sheet(isPresented: $isSettingsShown) {
                SettingsSheet()
                    .environment(model)
            }
            // Sync mode over the metronome screen. It follows the model, so it also closes when Sync
            // mode ends by itself; closing it by hand, as with a swipe down, cancels Sync mode.
            .sheet(isPresented: syncModeShown) {
                SyncModeView()
                    .environment(model)
            }
            // Stage mode over the whole screen. It is drawn here rather than in a full-screen cover,
            // whose own controller would keep it out of portrait upside down on an iPad; here it
            // turns with the window, which follows the orientations the app lists.
            .overlay {
                ZStack {
                    if isStageShown {
                        StageModeView()
                            .accessibilityAddTraits(.isModal)
                            .transition(.move(edge: .bottom))
                    }
                }
                .animation(.default, value: isStageShown)
            }
            // From the header menu stage mode opens at once. From a setlist's menu it opens once
            // the library has closed, in libraryClosed.
            .onChange(of: model.stageMode != nil) { _, isOn in
                if !isOn {
                    isStageShown = false
                } else if !isLibraryUp {
                    // Only the header menu, closed by now, and a setlist's menu in the library enter it.
                    isStageShown = true
                }
            }
            // Labels follow Dynamic Type up to the largest size that still fits the layout.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            #if DEBUG
            .onAppear {
                switch ScreenshotScene.current {
                case let scene? where scene.opensLibrary:
                    // Shown settled, with no rise in progress.
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { openLibrary() }
                case .settings?: isSettingsShown = true
                // Stage mode was entered before the screen was there to follow it.
                case .stage?, .stagePlaying?, .stageLong?: isStageShown = model.stageMode != nil
                default: break
                }
            }
            #endif
    }

    /// Opens the library; with a song, in the New setlist editor holding it.
    private func openLibrary(newSetlistWith songID: UUID? = nil) {
        isLibraryUp = true
        libraryOpening = LibraryView.opening(in: model, newSetlistWith: songID)
    }

    /// Stage mode entered from a setlist in the library opens once the library has gone.
    private func libraryClosed() {
        isLibraryUp = false
        if model.stageMode != nil { isStageShown = true }
    }

    private var syncModeShown: Binding<Bool> {
        Binding(
            get: { model.isSyncModeShown },
            set: { shown in if !shown { model.cancelSyncMode() } }
        )
    }

    /// The one layout for every song and both modes of the dock (6, 6.8): the header, the dial
    /// with its beat dots centred between the header and the tempo controls, the tempo controls,
    /// and the dock at the bottom. It is the same in every time signature.
    private var screen: some View {
        GeometryReader { proxy in
            let layout = MetronomeLayout(
                width: proxy.size.width,
                height: proxy.size.height,
                hasBottomInset: proxy.safeAreaInsets.bottom > 0
            )
            VStack(spacing: 0) {
                header
                    .padding(.top, 8)
                    .padding(.bottom, MetronomeLayout.headerBottomGap)
                dialBlock(layout, width: proxy.size.width)
                    .padding(.vertical, layout.dialGap)
                TempoControls(height: layout.controlsHeight)
                    .padding(.bottom, layout.controlsBottomGap)
                Dock()
                    .padding(.bottom, layout.bottomPadding)
            }
            .padding(.horizontal, layout.sideMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    /// The dial, and the beat dots in and below the gap at the bottom of its scale; the block
    /// ends at the dots' lower edge.
    private func dialBlock(_ layout: MetronomeLayout, width: CGFloat) -> some View {
        TempoDial(diameter: layout.dialDiameter)
            .frame(height: layout.dialBlockHeight, alignment: .top)
            .overlay(alignment: .top) {
                // Not controls: a touch on them turns the dial as anywhere on it.
                BeatDots(availableWidth: width - 2 * layout.sideMargin)
                    .offset(y: layout.dotRowTop)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity)
    }

    /// Title, the Sound button and the menu button, which carries the badge while the song has
    /// unsaved changes.
    private var header: some View {
        HStack(spacing: 8) {
            SongTitle { openLibrary() }
                .padding(.trailing, 16)
            SoundButton()
            HeaderMenuButton(
                openSettings: { isSettingsShown = true },
                newSetlist: { openLibrary(newSetlistWith: $0) }
            )
        }
        .frame(height: 40)
        .clearsWindowControls()
    }
}
