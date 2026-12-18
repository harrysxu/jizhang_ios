import SwiftUI
import SwiftData

/// 三处入口共用同一判断，表单提交时由 LedgerViewModel 重新查询。
struct LedgerCreationButton<Label: View>: View {
    @Environment(\.modelContext) private var modelContext
    @State private var destination: Destination?

    let access: LedgerAccess
    var identifier = "ledger.create"
    @ViewBuilder let label: () -> Label

    private enum Destination: Int, Identifiable {
        case form, upgrade
        var id: Int { rawValue }
    }

    var body: some View {
        Button {
            destination = access.canCreate ? .form : .upgrade
        } label: {
            label()
        }
        .accessibilityLabel(AppLocalization.string(access.canCreate ? "新建账本" : "新建账本，需要高级版"))
        .accessibilityHint(access.summary)
        .accessibilityIdentifier(identifier)
        .sheet(item: $destination) { destination in
            switch destination {
            case .form:
                LedgerFormSheet(ledger: nil, viewModel: LedgerViewModel(modelContext: modelContext))
            case .upgrade:
                SubscriptionView()
            }
        }
    }
}
