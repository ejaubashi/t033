import LayerCore
import LayerDesignSystem
import LayerPersistence
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@MainActor
final class ShareViewController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    let host = UIHostingController(
      rootView: ShareCaptureView(
        save: { [weak self] in
          guard let self else { throw ShareError.unavailable }
          try await self.saveIncomingContent()
        },
        complete: { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) },
        cancel: { [weak self] in
          self?.extensionContext?.cancelRequest(
            withError: NSError(domain: "LayerShare", code: NSUserCancelledError))
        }
      ))
    addChild(host)
    host.view.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(host.view)
    NSLayoutConstraint.activate([
      host.view.topAnchor.constraint(equalTo: view.topAnchor),
      host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
    ])
    host.didMove(toParent: self)
  }

  private func saveIncomingContent() async throws {
    let inputs = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
    let providers = inputs.flatMap { $0.attachments ?? [] }
    let payload = try await incomingPayload(inputs: inputs, providers: providers)
    guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String
    else {
      throw LayerError.storageUnavailable
    }
    let source = ContentSource(
      origin: .shareExtension,
      originalURL: payload.kind == .url
        ? try SafeWebURL.validate(payload.content.trimmingCharacters(in: .whitespacesAndNewlines))
        : nil)
    let item = try CapturedItem(content: payload.content, kind: payload.kind, source: source)
    try await Task.detached(priority: .userInitiated) {
      let url = try SharedStorage.databaseURL(appGroupIdentifier: group)
      let repository = try SQLiteLayerRepository(url: url)
      try await repository.capture(item)
    }.value
  }

  private func incomingPayload(inputs: [NSExtensionItem], providers: [NSItemProvider]) async throws
    -> (content: String, kind: ContentKind)
  {
    if providers.isEmpty, inputs.count == 1, let text = inputs.first?.attributedContentText?.string,
      !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
      return (text, .text)
    }
    // Activation rules accept one URL or text. Reject multiple attachments explicitly.
    guard providers.count == 1, let provider = providers.first else { throw ShareError.unsupported }
    let kind: ContentKind
    let type: String
    if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
      kind = .url
      type = UTType.url.identifier
    } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
      kind = .text
      type = UTType.plainText.identifier
    } else {
      throw ShareError.unsupported
    }
    let content: String = try await withCheckedThrowingContinuation { continuation in
      provider.loadItem(forTypeIdentifier: type, options: nil) { value, error in
        guard error == nil else {
          continuation.resume(throwing: ShareError.unavailable)
          return
        }
        if let url = value as? URL {
          continuation.resume(returning: url.absoluteString)
        } else if let text = value as? String {
          continuation.resume(returning: text)
        } else if let text = value as? NSAttributedString {
          continuation.resume(returning: text.string)
        } else if let data = value as? Data, data.count <= 65_536,
          let text = String(data: data, encoding: .utf8)
        {
          continuation.resume(returning: text)
        } else {
          continuation.resume(throwing: ShareError.unsupported)
        }
      }
    }
    return (content, kind)
  }
}

private enum ShareError: Error, LocalizedError {
  case unsupported, unavailable
  var errorDescription: String? {
    switch self {
    case .unsupported:
      "Share one plain-text selection or one public web link. Images, files and multiple attachments are not supported yet."
    case .unavailable:
      "The sending app could not provide this content. Try sharing a text selection or paste it explicitly in LAYER."
    }
  }
}

private struct ShareCaptureView: View {
  let save: @MainActor () async throws -> Void
  let complete: @MainActor () -> Void
  let cancel: @MainActor () -> Void
  @State private var saving = false
  @State private var saved = false
  @State private var failure: String?

  var body: some View {
    NavigationStack {
      VStack(alignment: .leading, spacing: LayerTheme.Space.large) {
        Text(saved ? "Saved to your Inbox" : "Save this capture")
          .font(.largeTitle.weight(.semibold))
        Text(
          saved
            ? "Open LAYER to process and review this capture."
            : "Save the selected text or link to LAYER. Processing happens when you open the app."
        )
        .foregroundStyle(LayerTheme.secondary)
        if let failure { LayerNotice(failure, symbol: "exclamationmark.triangle") }
        Spacer()
        Button {
          if saved {
            complete()
            return
          }
          saving = true
          Task {
            do {
              try await save()
              saved = true
            } catch let error as LayerError {
              failure = error.errorDescription
            } catch let error as ShareError {
              failure = error.errorDescription
            } catch {
              failure =
                "The capture could not be saved. Check LAYER’s App Group configuration and try again."
            }
            saving = false
          }
        } label: {
          if saving { ProgressView("Saving…") } else { Text(saved ? "Done" : "Save to LAYER") }
        }.buttonStyle(LayerPrimaryButtonStyle()).disabled(saving)
      }
      .padding(LayerTheme.Space.large)
      .background(LayerTheme.background)
      .foregroundStyle(LayerTheme.text)
      .tint(LayerTheme.accent)
      .navigationTitle("LAYER").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { cancel() }.disabled(saving || saved)
        }
      }
    }
    .interactiveDismissDisabled(saving)
  }
}
