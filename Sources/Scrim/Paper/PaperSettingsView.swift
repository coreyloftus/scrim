import SwiftUI

struct PaperSettingsView: View {
    @ObservedObject var settings: PaperSettings
    @ObservedObject var clipSettings: ClipSettings

    var body: some View {
        Form {
            Section("Overlay") {
                Toggle("Paper overlay", isOn: $settings.enabled)

                Picker("Texture", selection: $settings.texture) {
                    ForEach(PaperTexture.allCases) { texture in
                        Text(texture.title).tag(texture)
                    }
                }

                LabeledContent("Grain") {
                    HStack {
                        Slider(value: $settings.intensity, in: 0...1)
                        Text("\(Int((settings.intensity * 100).rounded()))%")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }

                LabeledContent("Veil") {
                    HStack {
                        Slider(value: $settings.veil, in: 0...1)
                        Text("\(Int((settings.veil * 100).rounded()))%")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }

                LabeledContent("Warmth") {
                    HStack {
                        Slider(value: $settings.warmth, in: 0...1)
                        Text("\(Int((settings.warmth * 100).rounded()))%")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            Section {
                HotKeyRecorderRow(title: "Toggle paper overlay",
                                  combo: $settings.togglePaperHotKey,
                                  conflictingCombos: [clipSettings.showClipboardHotKey, clipSettings.toggleOverlayHotKey])
                Button("Reset Paper Hotkey") {
                    settings.resetHotKey()
                }
            } header: {
                Text("Hotkey")
            } footer: {
                Text("Click the shortcut, then press a combination with ⌘, ⌥, or ⌃. Press ⎋ to cancel.")
            }
        }
        .formStyle(.grouped)
    }
}
