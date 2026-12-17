import SwiftUI

/// iPhone Duo adaptations.
///
/// When the Duo is unfolded it presents two displays; iOS treats the
/// outer screen as a wide, regular-width scene. This split layout
/// automatically engages there and collapses to a single column on
/// every other iPhone (including the Duo folded shut).
struct DuoAdaptiveSplit<Sidebar: View, Detail: View>: View {
    @Environment(\.horizontalSizeClass) private var hSize
    @ViewBuilder var sidebar: Sidebar
    @ViewBuilder var detail: Detail

    var body: some View {
        if hSize == .regular {          // Duo unfolded / iPad: dual pane
            NavigationSplitView {
                sidebar
            } detail: {
                detail
            }
        } else {                        // folded iPhone: single stack
            NavigationStack { sidebar }
        }
    }
}

/// Extends the reading surface on Duo by hiding system chrome
/// that would otherwise split across the seam between the two panels.
extension View {
    func duoReadingChrome() -> some View {
        self
            .persistentSystemOverlays(.hidden)
            .ignoresSafeArea(.container, edges: .bottom)
    }
}