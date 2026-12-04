import SwiftUI

struct CatView: View {

    @ObservedObject var viewModel: CatViewModel
    private let spriteSheet = CatSpriteSheet.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / viewModel.animState.fps)) { context in
            let frames = spriteSheet.frames(for: viewModel.animState)
            let tick = Int(context.date.timeIntervalSinceReferenceDate * viewModel.animState.fps)

            Group {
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
//            .frame(width: 100, height: 80, alignment: .bottom)
            .frame(width: 64, height: 52, alignment: .bottom)
            .contentShape(Rectangle())
            .onTapGesture {
                viewModel.onCatTapped()
            }
        }
    }
}
