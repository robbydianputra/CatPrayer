
import AppKit

final class CatPositionManager {
//    let panelSize = CGSize(width: CatTuningConfig.panelSize.width, height: CatTuningConfig.panelSize.height)
    let panelSize = CatTuningConfig.panelSize

    func frame(
        for location: CatLocation,
        screen: NSScreen
    ) -> CGRect {

        let screenFrame = screen.frame

        let x = screenFrame.midX - panelSize.width / 2

        let y: CGFloat

        switch location {
        case .dock:
            // Naikkan posisi kucing dari batas atas Dock.
            y = screen.visibleFrame.minY - 2

        case .fullscreen:
            // Turunkan panel hingga melewati sedikit tepi bawah layar.
            y = screenFrame.minY
        }

        return CGRect(
            x: x,
            y: y,
            width: panelSize.width,
            height: panelSize.height
        )
    }
}
