import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.cream.ignoresSafeArea()
                if store.transactions.isEmpty {
                    Text("No transactions yet.")
                        .font(.headline)
                        .foregroundColor(.secondary)
                } else {
                    List {
                        ForEach(store.transactions.reversed()) { transaction in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(transaction.summary)
                                    .font(.body.weight(.semibold))
                                Text(transaction.date, style: .time)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .listRowBackground(Color.white.opacity(0.7))
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Undo Last") { store.undoLast() }
                        .disabled(store.transactions.isEmpty)
                }
            }
        }
    }
}
