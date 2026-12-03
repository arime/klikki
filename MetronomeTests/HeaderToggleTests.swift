import Testing
@testable import Metronome

struct HeaderToggleTests {
    @Test func soundOnIsLitWithWaves() {
        let toggle = HeaderToggle.sound(isMuted: false)
        #expect(toggle.isOn)
        #expect(toggle.icon == .speakerWithWaves)
        #expect(toggle.label == "Click sound")
        #expect(toggle.accessibilityValue == "on")
    }

    @Test func soundOffShowsTheCross() {
        let toggle = HeaderToggle.sound(isMuted: true)
        #expect(!toggle.isOn)
        #expect(toggle.icon == .speakerWithCross)
        #expect(toggle.label == "Click sound")
        #expect(toggle.accessibilityValue == "off")
    }
}
