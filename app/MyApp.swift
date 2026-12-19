import SwiftUI

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                DexVMView()
                    .navigationTitle("DexVM（Wine 方式）")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }
}
