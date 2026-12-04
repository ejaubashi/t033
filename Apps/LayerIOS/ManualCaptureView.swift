import LayerCore
import LayerDesignSystem
import LayerIntelligence
import SwiftUI

struct ManualCaptureView: View {
  let model: AppModel
  @Environment(\.dismiss) private var dismiss
  @State private var content = ""
  @State private var kind = ContentKind.text
  @State private var origin = ContentSource.Origin.manual
  @State private var saving = false

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Picker("Content type", selection: $kind) {
            Text("Text").tag(ContentKind.text)
            Text("Web link").tag(ContentKind.url)
          }.pickerStyle(.segmented)
          if kind == .text {
            TextEditor(text: $content)
              .frame(minHeight: 180)
              .accessibilityLabel("Text to capture")
          } else {
            TextField("https://example.com", text: $content, axis: .vertical)
              .keyboardType(.URL).textInputAutocapitalization(.never)
              .autocorrectionDisabled().accessibilityLabel("Web link to capture")
          }
          PasteButton(payloadType: String.self) { values in
            guard let first = values.first else { return }
            content = first
            origin = .clipboard
          }
          .accessibilityHint("Reads the clipboard only when you activate this button")
        } header: {
          Text("Capture")
        } footer: {
          Text(
            "Your original content is kept on this device. Text and public HTTP or HTTPS links up to 64 KB are supported."
          )
        }
        Section {
          Button {
            saving = true
            Task {
              if await model.capture(content: content, kind: kind, origin: origin) { dismiss() }
              saving = false
            }
          } label: {
            if saving { ProgressView("Saving…") } else { Text("Save to Inbox") }
          }
          .buttonStyle(LayerPrimaryButtonStyle())
          .disabled(saving || content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }.listRowBackground(Color.clear)
        Section("Try the first flow") {
          Button("Load Milan example") {
            kind = .text
            origin = .fixture
            content = DevelopmentFixtures.milanMessage
          }
          Text("Examples are labelled as fixtures in your inbox.").font(.footnote).foregroundStyle(
            LayerTheme.secondary)
        }
      }
      .layerList()
      .navigationTitle("New capture")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }.disabled(saving)
        }
      }
      .interactiveDismissDisabled(saving)
      .alert(
        "Unable to save",
        isPresented: Binding(
          get: { model.errorMessage != nil },
          set: { if !$0 { model.errorMessage = nil } })
      ) {
        Button("OK") { model.errorMessage = nil }
      } message: {
        Text(model.errorMessage ?? "")
      }
    }
  }
}
