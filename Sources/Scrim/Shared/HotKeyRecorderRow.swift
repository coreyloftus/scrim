import AppKit
import Carbon.HIToolbox
import SwiftUI

struct HotKeyRecorderRow: View {
    let title: String
    @Binding var combo: HotKeyCombo
    let conflictingCombos: [HotKeyCombo]

    @State private var recorderID = UUID()
    @State private var isRecording = false
    @State private var keyMonitor: Any?

    var body: some View {
        LabeledContent(title) {
            Button {
                isRecording ? stopRecording(notify: true) : startRecording()
            } label: {
                Text(isRecording ? "Press shortcut…" : combo.displayString)
                    .frame(minWidth: 110)
            }
            .foregroundStyle(isRecording ? Color.accentColor : Color.primary)
        }
        .onDisappear { stopRecording(notify: true) }
        .onReceive(NotificationCenter.default.publisher(for: .hotKeyRecordingChanged)) { note in
            guard isRecording,
                  note.userInfo?["recording"] as? Bool == true,
                  let source = note.userInfo?["source"] as? UUID,
                  source != recorderID else { return }
            stopRecording(notify: false)
        }
    }

    private func startRecording() {
        isRecording = true
        postRecordingState(true)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func handle(_ event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) {
            stopRecording(notify: true)
            return
        }
        let candidate = HotKeyCombo(keyCode: UInt32(event.keyCode),
                                    modifiers: HotKeyCombo.carbonModifiers(from: event.modifierFlags))
        guard candidate.hasActionModifier, !conflictingCombos.contains(candidate) else {
            NSSound.beep()
            return
        }
        combo = candidate
        stopRecording(notify: true)
    }

    private func stopRecording(notify: Bool) {
        guard isRecording || keyMonitor != nil else { return }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        isRecording = false
        if notify { postRecordingState(false) }
    }

    private func postRecordingState(_ recording: Bool) {
        NotificationCenter.default.post(name: .hotKeyRecordingChanged,
                                        object: nil,
                                        userInfo: ["recording": recording, "source": recorderID])
    }
}
