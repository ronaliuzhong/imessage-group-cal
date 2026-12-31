import SwiftUI

/// The destructive action itself names the scope. Dismissing the dialog
/// never defaults to cancelling the series.
struct CancelPlanButton: View {
    let plan: PlanSummary
    let onCancel: (EditScope) -> Void
    @State private var confirming = false

    var body: some View {
        Button("Cancel plan", role: .destructive) { confirming = true }
            .confirmationDialog("Cancel “\(plan.title)”?", isPresented: $confirming, titleVisibility: .visible) {
                if plan.repeats {
                    Button("Cancel only this date", role: .destructive) { onCancel(.this) }
                    if !plan.isFirstDate {
                        Button("Cancel this and following dates", role: .destructive) { onCancel(.following) }
                    }
                    Button("Cancel all dates", role: .destructive) { onCancel(.all) }
                } else {
                    Button("Cancel plan for everyone", role: .destructive) { onCancel(.all) }
                }
                Button("Keep plan", role: .cancel) {}
            } message: {
                Text("\(PlanTime.describe(plan.start, plan.end))\nThis removes the cancelled dates from Google Calendar and notifies this chat.")
            }
    }
}

struct CancellationView: View {
    let title: String
    let scope: EditScope
    let expiresAt: Date
    let error: String?
    let onUndo: () -> Void
    let onBack: () -> Void

    private var result: String {
        switch scope {
        case .this: "This date was cancelled."
        case .following: "This and following dates were cancelled."
        case .all: "Plan cancelled."
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title2.bold())
                    Text(result).font(.subheadline)
                }
                if let error { Text(error).foregroundStyle(.red) }
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    if context.date < expiresAt {
                        Button("Undo cancellation", action: onUndo)
                            .buttonStyle(GroupActionStyle())
                        HStack {
                            Text("Undoing notifies this chat.")
                            Spacer()
                            Text(timerInterval: context.date...expiresAt, countsDown: true)
                                .monospacedDigit()
                                .fixedSize()
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    } else {
                        Text("Undo has expired.").foregroundStyle(.secondary)
                    }
                }
                Button(action: onBack) {
                    Label("Back to calendar", systemImage: "chevron.left")
                        .frame(minHeight: 44)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .modifier(ExtensionAppearance())
    }
}
