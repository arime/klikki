import SwiftUI

extension View {
    /// Keeps a title row that reaches the top-leading corner clear of whatever the container puts
    /// there, such as the window controls when the app runs in a window on iPad. Where the corner
    /// holds nothing, as on an iPhone, the row is laid out as before.
    func clearsWindowControls() -> some View {
        modifier(WindowControlsClearance())
    }
}

private struct WindowControlsClearance: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.containerCornerOffset(.leading, sizeToFit: true)
        } else {
            content
        }
    }
}
