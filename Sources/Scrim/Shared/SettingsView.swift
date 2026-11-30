import SwiftUI

struct SettingsView: View {
    @ObservedObject var clipSettings: ClipSettings
    @ObservedObject var paperSettings: PaperSettings

    var body: some View {
        VStack(spacing: 0) {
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

            Divider()

            HStack {
                Text("Version \(Updater.versionDescription)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Check for Update…") {
                    Updater.checkForUpdates()
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(minWidth: 460, idealWidth: 480, minHeight: 580, idealHeight: 620)
    }
}
