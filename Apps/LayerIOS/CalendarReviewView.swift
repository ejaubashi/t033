import LayerCore
import LayerDesignSystem
import SwiftUI

struct CalendarReviewView: View {
  let model: AppModel
  @Environment(\.dismiss) private var dismiss
  @State private var action: ActionProposal
  @State private var draft: CalendarDraft
  @State private var datesSelected: Bool
  @State private var reviewedDraft: CalendarDraft?
  @State private var receipt: ExecutionReceipt?
  @State private var working = false
  @State private var error: String?

  init(model: AppModel, action: ActionProposal) {
    self.model = model
    _action = State(initialValue: action)
    let draft: CalendarDraft
    if case .calendar(let value) = action.payload {
      draft = value
    } else {
      draft = CalendarDraft(title: "")
    }
    _draft = State(initialValue: draft)
    _datesSelected = State(initialValue: draft.start != nil)
    _reviewedDraft = State(
      initialValue: [.awaitingApproval, .failed].contains(action.state) ? draft : nil)
  }

  private var currentExecution: ActionExecution? {
    model.records.flatMap(\.executions).first { $0.actionID == action.id }
  }
  private var sourceContext: PlanContext? {
    model.records.first { $0.id == action.capturedItemID }?.processed.map { PlanContext($0) }
  }
  private var isLocked: Bool {
    currentExecution?.status == .indeterminate || currentExecution?.status == .executing
  }

  var body: some View {
    NavigationStack {
      Form {
        if let receipt {
          Section {
            Label("Added to Calendar", systemImage: "checkmark.circle.fill").font(.headline)
            Text(receipt.completedAt, format: .dateTime)
            Text("Your approval and execution receipt are saved locally.")
              .font(.subheadline).foregroundStyle(LayerTheme.secondary)
          }
        } else {
          if let context = sourceContext {
            Section("Captured context") {
              Text(context.title).font(.headline)
              if !context.place.isEmpty { LabeledContent("Place", value: context.place) }
              if let groupSize = context.groupSize {
                LabeledContent("Group size", value: groupSize)
              }
              if let expression = context.dateExpression {
                LabeledContent("Date expression", value: expression)
              }
              Button("Use captured details") {
                draft.title = context.title
                draft.location = context.place
                draft.notes = context.calendarNotes
                draft.dateConfirmed = false
                reviewedDraft = nil
              }
              LayerNotice(
                "Review the captured context alongside your event. Your edited event fields are kept until you choose to replace them."
              )
            }
          }
          Section("Event details") {
            TextField("Title", text: $draft.title)
            TextField("Location", text: $draft.location)
            TextField("Notes to include in Calendar", text: $draft.notes, axis: .vertical)
          }
          Section {
            Toggle("Choose exact dates", isOn: $datesSelected)
              .onChange(of: datesSelected) { _, selected in
                if selected {
                  let start = Date().addingTimeInterval(3_600)
                  draft.start = start
                  draft.end = start.addingTimeInterval(3_600)
                } else {
                  draft.start = nil
                  draft.end = nil
                }
                draft.dateConfirmed = false
              }
            if datesSelected {
              DatePicker("Starts", selection: dateBinding(start: true))
              DatePicker("Ends", selection: dateBinding(start: false))
            }
            TextField("Time zone identifier", text: $draft.timeZoneIdentifier)
              .textInputAutocapitalization(.never).autocorrectionDisabled()
              .onChange(of: draft.timeZoneIdentifier) { _, _ in draft.dateConfirmed = false }
            Toggle("I confirm the date, time and time zone", isOn: $draft.dateConfirmed)
              .disabled(!datesSelected)
          } header: {
            Text("Date and time")
          } footer: {
            Text(
              "Choose the intended date explicitly. Relative expressions such as “Saturday evening” require your clarification. Times are displayed in the time zone above."
            )
          }
          Section {
            LayerNotice(
              "Only the reviewed title, location, dates and notes will be sent to Calendar. LAYER requests permission to add events.",
              symbol: "lock")
            if let error { LayerNotice(error, symbol: "exclamationmark.triangle") }
            if let failure = currentExecution?.failure {
              LayerNotice(failure, symbol: "exclamationmark.triangle")
            }
            Button("Save reviewed details") {
              working = true
              Task {
                do {
                  action = try await model.saveCalendar(action: action, draft: draft)
                  reviewedDraft = draft
                  error = nil
                } catch { self.error = model.message(for: error) }
                working = false
              }
            }.disabled(working || isLocked)
            Button {
              working = true
              Task {
                do {
                  receipt = try await model.executeCalendar(action: action)
                  error = nil
                } catch { self.error = model.message(for: error) }
                working = false
              }
            } label: {
              if working { ProgressView("Working…") } else { Text("Approve & add to Calendar") }
            }
            .buttonStyle(LayerPrimaryButtonStyle())
            .disabled(working || reviewedDraft != draft || reviewedDraft == nil || isLocked)
            Button("Cancel this action", role: .destructive) {
              working = true
              Task {
                do {
                  try await model.cancelAction(id: action.id)
                  dismiss()
                } catch { self.error = model.message(for: error) }
                working = false
              }
            }.disabled(working || isLocked)
          }
        }
      }
      .environment(\.timeZone, TimeZone(identifier: draft.timeZoneIdentifier) ?? .current)
      .layerList()
      .disabled(working)
      .navigationTitle("Review calendar event").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(receipt == nil ? "Close" : "Done") { dismiss() }.disabled(working)
        }
      }
      .interactiveDismissDisabled(working)
    }
  }

  private func dateBinding(start: Bool) -> Binding<Date> {
    Binding(
      get: { (start ? draft.start : draft.end) ?? Date() },
      set: { date in
        if start { draft.start = date } else { draft.end = date }
        draft.dateConfirmed = false
      })
  }
}
