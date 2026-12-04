import LayerCore
import LayerDesignSystem
import SwiftUI

struct RootView: View {
  @Bindable var model: AppModel
  @State private var capturePresented = false

  var body: some View {
    TabView {
      NavigationStack { TodayView(model: model, capturePresented: $capturePresented) }
        .tabItem { Label("Today", systemImage: "circle.lefthalf.filled") }
      NavigationStack { InboxView(model: model, capturePresented: $capturePresented) }
        .tabItem { Label("Inbox", systemImage: "tray") }
      NavigationStack { SpacesView(model: model) }
        .tabItem { Label("Spaces", systemImage: "square.grid.2x2") }
      NavigationStack { ConnectView(model: model) }
        .tabItem { Label("Connect", systemImage: "point.3.connected.trianglepath.dotted") }
    }
    .sheet(isPresented: $capturePresented) { ManualCaptureView(model: model) }
    .safeAreaInset(edge: .top) {
      if let message = model.errorMessage {
        LayerSurface {
          VStack(alignment: .leading, spacing: 8) {
            LayerNotice(message, symbol: "exclamationmark.triangle")
            Button("Dismiss") { model.errorMessage = nil }
          }
        }.padding(.horizontal)
      }
    }
  }
}

struct TodayView: View {
  let model: AppModel
  @Binding var capturePresented: Bool

  private var pending: [CaptureRecord] {
    model.records.filter {
      $0.item.status == .needsReview
        || $0.actions.contains(where: { action in
          if case .calendar = action.payload {
            return ![.completed, .cancelled].contains(action.state)
          }
          return false
        })
    }
  }

  var body: some View {
    List {
      if model.isLoading {
        ProgressView("Opening your context…")
      } else if model.records.isEmpty {
        LayerEmptyState(
          "No captures yet", symbol: "tray.and.arrow.down",
          message: "Capture a message or link. Review what matters and choose your next action.")
        Button("Capture something") { capturePresented = true }
          .buttonStyle(LayerPrimaryButtonStyle())
          .listRowBackground(Color.clear)
      } else {
        if !pending.isEmpty {
          Section("Awaiting your review") {
            ForEach(pending.prefix(5)) { record in
              NavigationLink {
                CaptureDetailView(model: model, captureID: record.id)
              } label: {
                CaptureRow(record: record)
              }
            }
          }
        }
        Section("Recent captures") {
          ForEach(model.records.prefix(5)) { record in
            NavigationLink {
              CaptureDetailView(model: model, captureID: record.id)
            } label: {
              CaptureRow(record: record)
            }
          }
        }
      }
    }
    .layerList()
    .navigationTitle("Today")
    .toolbar { captureToolbar($capturePresented, disabled: model.isLoading) }
    .refreshable { await model.refresh() }
  }
}

struct InboxView: View {
  let model: AppModel
  @Binding var capturePresented: Bool
  @State private var search = ""

  private var filtered: [CaptureRecord] {
    guard !search.isEmpty else { return model.records }
    return model.records.filter {
      $0.item.originalContent.localizedCaseInsensitiveContains(search)
        || ($0.processed?.summary.localizedCaseInsensitiveContains(search) ?? false)
    }
  }

  var body: some View {
    List {
      if model.isLoading {
        ProgressView("Loading captures…")
      } else if model.records.isEmpty {
        LayerEmptyState(
          "Your inbox is empty", symbol: "tray",
          message: "Share text or a link to LAYER, or add one using the capture button.")
      } else if filtered.isEmpty {
        LayerEmptyState(
          "No matching captures", symbol: "magnifyingglass", message: "Try a different search.")
      }
      ForEach(filtered) { record in
        NavigationLink {
          CaptureDetailView(model: model, captureID: record.id)
        } label: {
          CaptureRow(record: record)
        }
        .swipeActions {
          Button("Delete", role: .destructive) { Task { _ = await model.delete(id: record.id) } }
        }
      }
    }
    .layerList()
    .navigationTitle("Inbox")
    .searchable(text: $search, prompt: "Search your captures")
    .toolbar { captureToolbar($capturePresented, disabled: model.isLoading) }
    .refreshable { await model.refresh() }
  }
}

struct CaptureRow: View {
  let record: CaptureRecord
  var body: some View {
    VStack(alignment: .leading, spacing: LayerTheme.Space.small) {
      Text(record.processed?.summary ?? record.item.originalContent)
        .font(.headline).foregroundStyle(LayerTheme.text).lineLimit(2)
      Text(record.item.originalContent)
        .font(.subheadline).foregroundStyle(LayerTheme.secondary).lineLimit(2)
      ViewThatFits(in: .horizontal) {
        HStack {
          Text(record.item.source.label)
          Spacer(minLength: 8)
          Text(record.item.status.label).foregroundStyle(LayerTheme.accent)
        }
        VStack(alignment: .leading) {
          Text(record.item.source.label)
          Text(record.item.status.label).foregroundStyle(LayerTheme.accent)
        }
      }
      .font(.caption)
    }
    .padding(.vertical, LayerTheme.Space.small)
    .accessibilityElement(children: .combine)
  }
}

extension ProcessingStatus {
  var label: String {
    switch self {
    case .captured: "Waiting to process"
    case .processing: "Processing"
    case .needsReview: "Review needed"
    case .ready: "Reviewed"
    case .failed: "Processing failed"
    }
  }
}

extension View {
  func layerList() -> some View {
    scrollContentBackground(.hidden).background(LayerTheme.background)
  }
}

@MainActor
@ToolbarContentBuilder
func captureToolbar(_ presented: Binding<Bool>, disabled: Bool = false) -> some ToolbarContent {
  ToolbarItem(placement: .primaryAction) {
    Button("Capture", systemImage: "plus") { presented.wrappedValue = true }
      .disabled(disabled)
      .accessibilityLabel("Capture text or a link")
  }
}
