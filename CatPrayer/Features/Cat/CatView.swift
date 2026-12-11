import SwiftUI

struct CatView: View {

    @ObservedObject var viewModel: CatViewModel
    @ObservedObject private var prayerManager: PrayerScheduleManager
    private let spriteSheet = CatSpriteSheet.shared

    init(viewModel: CatViewModel) {
        self.viewModel = viewModel
        self._prayerManager = ObservedObject(wrappedValue: viewModel.prayerManager)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / viewModel.animState.fps)) { context in
            let frames = spriteSheet.frames(
                for: viewModel.animState,
                character: viewModel.character
            )
            let tick = Int(context.date.timeIntervalSinceReferenceDate * viewModel.animState.fps)
            let baseSize = CatTuningConfig.panelSize

            ZStack(alignment: .bottom) {
                characterSprite(frames: frames, tick: tick)
                    .frame(
                        width: baseSize.width,
                        height: baseSize.height,
                        alignment: .bottom
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        viewModel.onCatTapped()
                    }

                if viewModel.showPrayerBubble, let snapshot = prayerManager.snapshot {
                    PrayerThoughtBubbleView(
                        snapshot: snapshot,
                        side: viewModel.prayerBubbleSide
                    )
                    .fixedSize()
                    .allowsHitTesting(false)
                    .offset(
                        x: viewModel.prayerBubbleSide == .trailing ? 38 : -38,
                        y: -(baseSize.height + 2)
                    )
                    .transition(
                        .scale(
                            scale: 0.85,
                            anchor: viewModel.prayerBubbleSide == .trailing ? .bottomLeading : .bottomTrailing
                        )
                        .combined(with: .opacity)
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(.spring(response: 0.35, dampingFraction: 0.78), value: viewModel.showPrayerBubble)
        }
    }

    @ViewBuilder
    private func characterSprite(frames: [NSImage], tick: Int) -> some View {
        if !frames.isEmpty {
            let index = abs(tick) % frames.count
            Image(nsImage: frames[index])
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .scaleEffect(x: viewModel.isFacingLeft ? -1 : 1, y: 1)
        } else {
            Text("🐈")
                .font(.system(size: 42))
        }
    }
}
