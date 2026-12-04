import SwiftUI

struct CatView: View {

    @ObservedObject var viewModel: CatViewModel

    var body: some View {
        Text("🐈")
            .font(.system(size: 42))
            .frame(
                width: 100,
                height: 80,
                alignment: .bottom
            )
            .contentShape(Rectangle())
            .onTapGesture {
                print("Cat clicked!")
            }
    }
}
