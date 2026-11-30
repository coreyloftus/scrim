import SwiftUI

struct SettingsView: View {
    @ObservedObject var clipSettings: ClipSettings
    @ObservedObject var paperSettings: PaperSettings

    var body: some View {
        TabView {
            ClipSettingsView(settings: clipSettings, paperSettings: paperSettings)
                .tabItem {
                    Label("Clipboard", systemImage: "doc.on.clipboard")
                }

            PaperSettingsView(settings: paperSettings, clipSettings: clipSettings)
                .tabItem {
                    Label("Paper", systemImage: "doc.text")
                }
        }
        .frame(minWidth: 460, idealWidth: 480, minHeight: 580, idealHeight: 620)
    }
}
