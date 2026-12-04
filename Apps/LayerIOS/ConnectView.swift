import LayerCore
import LayerDesignSystem
import SwiftUI
import UIKit

struct ConnectView: View {
  let model: AppModel
  @Environment(\.openURL) private var openURL
  @AppStorage("retentionDays") private var retentionDays = 0
  @State private var deletePresented = false
  @State private var requesting = false

  var body: some View {
    List {
      Section("Calendar") {
        Label(calendarLabel, systemImage: "calendar")
        if model.calendarPermission == .notDetermined {
          Button("Allow adding events") {
            requesting = true
            Task {
              await model.authorizeCalendar()
              requesting = false
            }
          }.disabled(requesting)
        } else {
          Button("Manage permission in Settings") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
          }
        }
        LayerNotice(
          "LAYER requests write-only access. Each event needs your review and approval. Availability of a writable calendar is checked during execution."
        )
      }
      Section("Capture") {
        Label("iOS Share Extension", systemImage: "square.and.arrow.up")
        Text(
          "Select text or a web link in an app, choose Share, then LAYER. Captures appear in Inbox when you open LAYER."
        )
        .font(.subheadline).foregroundStyle(LayerTheme.secondary)
        LayerNotice(
          "The sending app may share only a URL. Source app identity and private media can be unavailable."
        )
      }
      Section("Privacy") {
        Label("Local storage and processing", systemImage: "lock")
        Text(
          "This version sends no captures to an AI service. External links open only after confirmation. Calendar receives the event details you approve."
        )
        .font(.subheadline).foregroundStyle(LayerTheme.secondary)
        Picker("Keep captures", selection: $retentionDays) {
          Text("Until I delete them").tag(0)
          Text("30 days").tag(30)
          Text("90 days").tag(90)
        }
        .onChange(of: retentionDays) { _, _ in Task { await model.refresh() } }
        LayerNotice(
          "Retention is applied when LAYER is opened or refreshed. Device backups exclude the local archive in this milestone."
        )
        NavigationLink("Activity history") { AuditHistoryView(model: model) }
        Button("Delete all local data", role: .destructive) { deletePresented = true }
      }
      Section("About LAYER") {
        Text("The intelligence between your apps.").font(.headline)
        Text("Initial native milestone · deterministic interpretation · English interface")
          .font(.footnote).foregroundStyle(LayerTheme.secondary)
      }
    }
    .layerList()
    .navigationTitle("Connect")
    .confirmationDialog(
      "Delete all local captures, spaces and history?", isPresented: $deletePresented,
      titleVisibility: .visible
    ) {
      Button("Delete all local data", role: .destructive) { Task { await model.deleteAll() } }
    } message: {
      Text(
        "This removes LAYER’s local archive. Remove created events and revoke Calendar permission separately in iOS Settings."
      )
    }
  }

  private var calendarLabel: String {
    switch model.calendarPermission {
    case .notDetermined: "Access not requested"
    case .granted: "Permission granted"
    case .denied: "Access denied"
    case .restricted: "Access restricted"
    }
  }
}

struct AuditHistoryView: View {
  let model: AppModel
  @State private var events: [AuditEvent] = []
  @State private var loading = true

  var body: some View {
    List {
      if loading {
        ProgressView("Loading activity…")
      } else if events.isEmpty {
        LayerEmptyState(
          "No activity yet", symbol: "clock",
          message: "Capture, review and action approvals appear here.")
      }
      ForEach(events.reversed()) { event in
        VStack(alignment: .leading, spacing: 8) {
          Text(label(for: event.kind))
          Text(event.timestamp, format: .dateTime).font(.caption).foregroundStyle(
            LayerTheme.secondary)
        }
      }
    }
    .layerList()
    .navigationTitle("Activity history")
    .task {
      events = await model.auditEvents()
      loading = false
    }
  }

  private func label(for kind: String) -> String {
    switch kind {
    case "capture.saved": "Capture saved"
    case "processing.completed": "Interpretation completed"
    case "processing.failed": "Interpretation failed"
    case "interpretation.reviewed": "Information reviewed"
    case "action.validated": "Event details validated"
    case "action.contextUpdated": "Action context updated for review"
    case "action.approved": "Calendar action approved"
    case "action.completed": "Event added to Calendar"
    case "action.failed": "Calendar action needs attention"
    case "action.cancelled": "Calendar action cancelled"
    case "workspace.itemAdded": "Capture saved to a space"
    default: "Activity recorded"
    }
  }
}
