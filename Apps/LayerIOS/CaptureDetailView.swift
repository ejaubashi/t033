import LayerCore
import LayerDesignSystem
import SwiftUI
import UIKit

struct CaptureDetailView: View {
  let model: AppModel
  let captureID: UUID
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @State private var reviewPresented = false
  @State private var selectedAction: ActionProposal?
  @State private var messageDraft: String?
  @State private var assignPresented = false
  @State private var deletePresented = false
  @State private var externalURL: URL?

  private var record: CaptureRecord? { model.records.first { $0.id == captureID } }

  var body: some View {
    Group {
      if let record {
        List {
          Section("Original capture") {
            Text(record.item.originalContent).textSelection(.enabled)
            LabeledContent("Source", value: record.item.source.label)
              .font(.footnote).foregroundStyle(LayerTheme.secondary)
            LabeledContent("Captured") { Text(record.item.metadata.createdAt, format: .dateTime) }
              .font(.footnote).foregroundStyle(LayerTheme.secondary)
          }
          Section("Understanding") {
            if let processed = record.processed {
              Text(processed.summary).font(.headline)
              LabeledContent(
                "Intention",
                value: processed.intent.confirmation == .userConfirmed
                  ? "Confirmed by you" : "Inferred · review needed")
              ForEach(processed.entities) { entity in
                LabeledContent(entity.kind.label, value: entity.value)
              }
              ForEach(processed.clarification, id: \.self) { text in LayerNotice(text) }
              if let reviewed = processed.reviewedAt {
                Text("Reviewed \(reviewed.formatted(date: .abbreviated, time: .shortened))")
                  .font(.footnote).foregroundStyle(LayerTheme.secondary)
              }
              Button("Review extracted information") { reviewPresented = true }
            } else if record.item.status == .failed {
              LayerNotice(
                "Processing failed. The original content is saved.",
                symbol: "exclamationmark.triangle")
              Button("Retry processing") { Task { await model.retryProcessing(id: captureID) } }
            } else {
              ProgressView(
                record.item.status == .captured
                  ? "Waiting to process…" : "Processing on this device…")
            }
          }
          if !record.actions.isEmpty {
            Section("Suggested actions") {
              ForEach(record.actions) { action in
                actionRow(action, record: record)
              }
            }
          }
          let spaces = model.spaces.filter {
            model.memberships[$0.id]?.contains(captureID) ?? false
          }
          if !spaces.isEmpty {
            Section("Spaces") {
              ForEach(spaces) { space in
                NavigationLink(space.name) { WorkspaceDetailView(model: model, space: space) }
              }
            }
          }
          Section {
            Button("Save to a space", systemImage: "square.grid.2x2") { assignPresented = true }
            Button("Delete capture", role: .destructive) { deletePresented = true }
          }
        }
        .layerList()
      } else {
        LayerEmptyState(
          "Capture unavailable", symbol: "tray", message: "This capture may have been deleted.")
      }
    }
    .navigationTitle("Capture")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: $reviewPresented) {
      if let record, let processed = record.processed {
        InterpretationReviewView(model: model, processed: processed)
      }
    }
    .sheet(item: $selectedAction) { action in CalendarReviewView(model: model, action: action) }
    .sheet(isPresented: $assignPresented) { AssignSpaceView(model: model, captureID: captureID) }
    .sheet(
      isPresented: Binding(get: { messageDraft != nil }, set: { if !$0 { messageDraft = nil } })
    ) {
      if let messageDraft { MessageDraftView(text: messageDraft) }
    }
    .confirmationDialog(
      "Delete this capture and its local history?", isPresented: $deletePresented,
      titleVisibility: .visible
    ) {
      Button("Delete capture", role: .destructive) {
        Task { if await model.delete(id: captureID) { dismiss() } }
      }
    } message: {
      Text("Events already added to Calendar must be removed in Calendar.")
    }
    .confirmationDialog(
      "Open in an external app?",
      isPresented: Binding(
        get: { externalURL != nil },
        set: { if !$0 { externalURL = nil } }), titleVisibility: .visible
    ) {
      if let url = externalURL {
        Button("Open \(url.host ?? "website")") {
          openURL(url)
          externalURL = nil
        }
      }
    } message: {
      Text(externalURL?.absoluteString ?? "")
    }
  }

  @ViewBuilder
  private func actionRow(_ action: ActionProposal, record: CaptureRecord) -> some View {
    switch action.payload {
    case .calendar:
      let execution = record.executions.first { $0.actionID == action.id }
      VStack(alignment: .leading, spacing: 8) {
        if let receipt = execution?.receipt {
          Label("Added to Calendar", systemImage: "checkmark.circle")
          Text(receipt.completedAt, format: .dateTime).font(.footnote).foregroundStyle(
            LayerTheme.secondary)
        } else if execution?.status == .indeterminate {
          LayerNotice(
            execution?.failure ?? "Check Calendar before creating another event.",
            symbol: "exclamationmark.triangle")
        } else if action.state == .executing {
          ProgressView("Adding to Calendar…")
        } else if action.state == .cancelled {
          Label("Action cancelled", systemImage: "xmark.circle")
        } else {
          Button(action.title, systemImage: "calendar.badge.plus") { selectedAction = action }
          if let failure = execution?.failure {
            LayerNotice(failure, symbol: "exclamationmark.triangle")
          }
        }
      }
    case .openURL(let url):
      Button(action.title, systemImage: "arrow.up.right.square") {
        do { externalURL = try SafeWebURL.validate(url.absoluteString) } catch {
          model.errorMessage = model.message(for: error)
        }
      }
    case .draftMessage(let text):
      Button(action.title, systemImage: "text.bubble") { messageDraft = text }
    }
  }
}

extension ExtractedEntity.Kind {
  var label: String {
    switch self {
    case .person: "Person"
    case .place: "Place"
    case .dateExpression: "Date expression"
    case .groupSize: "Group size"
    case .organization: "Organization"
    case .product: "Product"
    case .document: "Document"
    }
  }
}

struct InterpretationReviewView: View {
  let model: AppModel
  let captureID: UUID
  @Environment(\.dismiss) private var dismiss
  @State private var summary: String
  @State private var entities: [ExtractedEntity]
  @State private var confirmIntent: Bool
  @State private var saving = false

  init(model: AppModel, processed: ProcessedContent) {
    self.model = model
    captureID = processed.capturedItemID
    _summary = State(initialValue: processed.summary)
    _entities = State(initialValue: processed.entities)
    _confirmIntent = State(initialValue: processed.intent.confirmation == .userConfirmed)
  }

  var body: some View {
    NavigationStack {
      Form {
        if let message = model.errorMessage {
          Section { LayerNotice(message, symbol: "exclamationmark.triangle") }
        }
        Section("Interpretation") {
          TextField("Summary", text: $summary, axis: .vertical)
          Toggle("Confirm this intention", isOn: $confirmIntent)
        }
        Section("Extracted information") {
          ForEach($entities) { $entity in
            VStack(alignment: .leading, spacing: 8) {
              Text(entity.kind.label).font(.caption).foregroundStyle(LayerTheme.secondary)
              TextField(entity.kind.label, text: $entity.value, axis: .vertical)
              Text("Source · \(entity.provenance.excerpt)")
                .font(.caption).foregroundStyle(LayerTheme.secondary)
            }
          }
          if entities.isEmpty {
            Text("No supported entities were found. You can edit the summary.")
          }
        }
        Section {
          LayerNotice(
            "Calendar event details have their own review. Choose the exact date, time and location when you open that action."
          )
          Button("Save review") {
            saving = true
            Task {
              if await model.saveReview(
                id: captureID, summary: summary, entities: entities, confirmIntent: confirmIntent)
              {
                dismiss()
              }
              saving = false
            }
          }.buttonStyle(LayerPrimaryButtonStyle()).disabled(saving)
        }
      }
      .layerList()
      .navigationTitle("Review information").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }.disabled(saving)
        }
      }
      .interactiveDismissDisabled(saving)
    }
  }
}

struct MessageDraftView: View {
  @State var text: String
  @State private var copied = false
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    NavigationStack {
      Form {
        Section("Edit your reply") {
          TextEditor(text: $text).frame(minHeight: 180).accessibilityLabel("Message draft")
            .onChange(of: text) { _, _ in copied = false }
        }
        Section {
          Button(copied ? "Copied" : "Copy draft") {
            UIPasteboard.general.string = text
            copied = true
          }
          LayerNotice("Copy the draft, then choose where to send it.")
        }
      }
      .layerList()
      .navigationTitle("Draft reply")
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
  }
}
