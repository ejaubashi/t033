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
        let pending = model.records.filter { model.memberships[space.id]?.contains($0.id) ?? false }
          .reduce(0) { $0 + $1.pendingCalendarActions.count }
        NavigationLink {
          WorkspaceDetailView(model: model, space: space)
        } label: {
          VStack(alignment: .leading, spacing: 8) {
            Text(space.name).font(.headline)
            Text("\(model.memberships[space.id]?.count ?? 0) captures")
              .font(.subheadline).foregroundStyle(LayerTheme.secondary)
            if pending > 0 {
              Text("\(pending) calendar actions to review")
                .font(.caption).foregroundStyle(LayerTheme.accent)
            }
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
  private var plans: [CaptureRecord] {
    records.filter { $0.calendarActions.contains { $0.state != .cancelled } }
  }
  private var otherCaptures: [CaptureRecord] {
    records.filter { !$0.calendarActions.contains { $0.state != .cancelled } }
  }
  var body: some View {
    List {
      if records.isEmpty {
        LayerEmptyState(
          "No captures in this space", symbol: "tray",
          message: "Open a capture in Inbox and choose Save to a space.")
      }
      if !plans.isEmpty {
        Section("Plans") {
          ForEach(plans) { record in
            NavigationLink {
              CaptureDetailView(model: model, captureID: record.id)
            } label: {
              WorkspacePlanRow(record: record)
            }
          }
        }
      }
      if !otherCaptures.isEmpty {
        Section(plans.isEmpty ? "Captures" : "Other source material") {
          ForEach(otherCaptures) { record in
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
    .navigationTitle(space.name)
  }
}

private struct WorkspacePlanRow: View {
  let record: CaptureRecord

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(record.processed?.summary ?? record.item.originalContent).font(.headline)
      if let processed = record.processed {
        let context = PlanContext(processed)
        if !context.place.isEmpty { LabeledContent("Place", value: context.place) }
        if let size = context.groupSize { LabeledContent("Group size", value: size) }
        if let expression = context.dateExpression {
          LabeledContent("Date expression", value: expression)
        }
        Text(
          processed.intent.confirmation == .userConfirmed
            ? "Intention confirmed by you" : "Inferred intention"
        )
        .font(.caption).foregroundStyle(LayerTheme.secondary)
      }
      ForEach(record.calendarActions.filter { $0.state != .cancelled }) { action in
        if case .calendar(let event) = action.payload {
          Label(
            status(action.state),
            systemImage: action.state == .completed ? "checkmark.circle" : "calendar"
          )
          .font(.subheadline).foregroundStyle(LayerTheme.accent)
          if action.state == .completed {
            Text(event.title).font(.subheadline)
            if !event.location.isEmpty { Text(event.location).font(.caption) }
          }
          if let start = event.start {
            Text(start, format: .dateTime)
              .font(.caption).foregroundStyle(LayerTheme.secondary)
              .environment(\.timeZone, TimeZone(identifier: event.timeZoneIdentifier) ?? .current)
            Text(event.timeZoneIdentifier).font(.caption).foregroundStyle(LayerTheme.secondary)
          }
        }
      }
      Text(record.item.source.label).font(.caption).foregroundStyle(LayerTheme.secondary)
    }
    .padding(.vertical, 8)
  }

  private func status(_ state: ActionState) -> String {
    switch state {
    case .proposed, .validated: "Review needed"
    case .awaitingApproval: "Awaiting your approval"
    case .executing: "Adding to Calendar"
    case .completed: "Added to Calendar"
    case .failed: "Needs attention"
    case .cancelled: "Cancelled"
    }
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
