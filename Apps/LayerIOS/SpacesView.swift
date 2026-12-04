import LayerCore
import LayerDesignSystem
import SwiftUI

struct SpacesView: View {
  let model: AppModel
  @State private var newSpacePresented = false
  @State private var name = ""

  var body: some View {
    List {
      if model.spaces.isEmpty {
        LayerEmptyState(
          "No spaces yet", symbol: "square.grid.2x2",
          message:
            "Create a space for a trip, a project or a plan. Bring related captures and intentions together."
        )
      }
      ForEach(model.spaces) { space in
        NavigationLink {
          WorkspaceDetailView(model: model, space: space)
        } label: {
          VStack(alignment: .leading, spacing: 8) {
            Text(space.name).font(.headline)
            Text("\(model.memberships[space.id]?.count ?? 0) captures")
              .font(.subheadline).foregroundStyle(LayerTheme.secondary)
          }.padding(.vertical, 8)
        }
        .swipeActions {
          Button("Delete space", role: .destructive) {
            Task { await model.deleteSpace(id: space.id) }
          }
        }
      }
    }
    .layerList()
    .navigationTitle("Spaces")
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button("New space", systemImage: "plus") { newSpacePresented = true }
      }
    }
    .alert("New space", isPresented: $newSpacePresented) {
      TextField("Name", text: $name)
      Button("Create") {
        Task {
          _ = await model.createSpace(name: name)
          name = ""
        }
      }
      Button("Cancel", role: .cancel) { name = "" }
    }
  }
}

struct WorkspaceDetailView: View {
  let model: AppModel
  let space: Workspace
  private var records: [CaptureRecord] {
    model.records.filter { model.memberships[space.id]?.contains($0.id) ?? false }
  }
  var body: some View {
    List {
      if records.isEmpty {
        LayerEmptyState(
          "No captures in this space", symbol: "tray",
          message: "Open a capture in Inbox and choose Save to a space.")
      }
      ForEach(records) { record in
        NavigationLink {
          CaptureDetailView(model: model, captureID: record.id)
        } label: {
          CaptureRow(record: record)
        }
      }
    }
    .layerList()
    .navigationTitle(space.name)
  }
}

struct AssignSpaceView: View {
  let model: AppModel
  let captureID: UUID
  @Environment(\.dismiss) private var dismiss
  @State private var name = ""
  @State private var working = false

  var body: some View {
    NavigationStack {
      Form {
        if let message = model.errorMessage {
          Section { LayerNotice(message, symbol: "exclamationmark.triangle") }
        }
        if !model.spaces.isEmpty {
          Section("Choose a space") {
            ForEach(model.spaces) { space in
              Button(space.name) {
                working = true
                Task {
                  if await model.assign(captureID: captureID, workspaceID: space.id) { dismiss() }
                  working = false
                }
              }
            }
          }
        }
        Section("Create a space") {
          TextField("Name", text: $name)
          Button("Create & save") {
            working = true
            Task {
              if let space = await model.createSpace(name: name),
                await model.assign(captureID: captureID, workspaceID: space.id)
              {
                dismiss()
              }
              working = false
            }
          }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
      .layerList().disabled(working)
      .navigationTitle("Save to a space")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }.disabled(working)
        }
      }
      .interactiveDismissDisabled(working)
    }
  }
}
