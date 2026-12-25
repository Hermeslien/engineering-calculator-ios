import SwiftUI

@main
struct EngCalcApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView().environment(model)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            CalculatorView()
                .tabItem { Label("計算", systemImage: "function") }.tag(AppTab.calculator)
            BaseView()
                .tabItem { Label("進位", systemImage: "number") }.tag(AppTab.base)
            UnitView()
                .tabItem { Label("換算", systemImage: "arrow.left.arrow.right") }.tag(AppTab.units)
            EquationView()
                .tabItem { Label("方程式", systemImage: "x.squareroot") }.tag(AppTab.equations)
        }
        .tint(.brandText)
    }
}
