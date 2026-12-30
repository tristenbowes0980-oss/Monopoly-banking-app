import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                PatternBackground()
                if store.transactions.isEmpty {
                    VStack(spacing: 14) {
                        BannerView(text: "HISTORY", fontSize: 22)
                        Text("No transactions yet.")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .shadow(color: Color.black.opacity(0.3), radius: 3, y: 2)
                    }
                    .padding(20)
                } else {
                    List {
                        ForEach(store.transactions.reversed()) { transaction in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(transaction.summary)
                                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                                    .foregroundColor(Theme.ink)
                                Text(transaction.date, style: .time)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.white)
                                    .padding(.vertical, 3)
                                    .padding(.horizontal, 2)
                            )
                            .listRowSeparator(.hidden)
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundColor(.white)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Undo Last") { store.undoLast() }
                        .foregroundColor(.white)
                        .disabled(store.transactions.isEmpty)
                }
            }
        }
    }
}
