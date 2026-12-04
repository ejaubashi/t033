import LayerCore
import LayerDesignSystem
import LayerIntegrations
import LayerPersistence
import SwiftUI

@main
@MainActor
struct LayerApp: App {
  @State private var model: AppModel?
  @State private var startupError: String?
  @State private var opening = false
  @Environment(\.scenePhase) private var scenePhase

  var body: some Scene {
    WindowGroup {
      Group {
        if let model {
          RootView(model: model)
            .task { await model.start() }
            .onChange(of: scenePhase) { _, phase in
              if phase == .active { Task { await model.refresh() } }
            }
        } else if let startupError {
          LayerEmptyState(
            "Storage unavailable", symbol: "externaldrive.badge.exclamationmark",
            message: startupError)
        } else {
          ProgressView("Opening shared archive…").task { await openArchive() }
        }
      }
      .tint(LayerTheme.accent)
      .foregroundStyle(LayerTheme.text)
      .background(LayerTheme.background)
    }
  }

  private func openArchive() async {
    guard !opening else { return }
    opening = true
    do {
      guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String
      else {
        throw LayerError.storageUnavailable
      }
      let repository = try await Task.detached(priority: .userInitiated) {
        let url = try SharedStorage.databaseURL(appGroupIdentifier: group)
        return try SQLiteLayerRepository(url: url)
      }.value
      model = AppModel(repository: repository, calendar: EventKitCalendarAdapter())
    } catch {
      startupError =
        "LAYER could not open shared storage. Unlock the device and verify the App Group capability and code signing, then reopen the app."
    }
  }
}
