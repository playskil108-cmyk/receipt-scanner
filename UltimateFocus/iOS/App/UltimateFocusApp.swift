import SwiftUI

@main
struct UltimateFocusApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active: model.refreshSideEffects()
                    case .background: model.saveNow()
                    default: break
                    }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showStats = false
    @State private var showSettings = false

    var body: some View {
        TimerScreen(showStats: $showStats, showSettings: $showSettings)
            .sheet(isPresented: $showStats) {
                StatsView().environmentObject(model)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView().environmentObject(model)
            }
            .sheet(item: $model.reviewTarget) { target in
                ReviewSheet(recordID: target.id, isNew: true)
                    .environmentObject(model)
                    .presentationDetents([.medium, .large])
            }
            .statusBarHidden(model.settings.hideStatusBar)
            .preferredColorScheme(model.theme.isDark ? .dark : .light)
    }
}
