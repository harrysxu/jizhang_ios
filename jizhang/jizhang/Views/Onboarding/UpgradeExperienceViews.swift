import SwiftUI
import SwiftData

struct NewUserSetupView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @State private var step = 0
    @State private var currencyCode = AppConstants.defaultCurrencyCode
    @State private var accountName = AppLocalization.string("现金")
    @State private var showFirstTransaction = false
    @State private var savedFirstTransaction = false
    @State private var saveFailed = false

    private var defaultAccount: Account? {
        appState.currentLedger?.accounts?.min { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    ProgressView(value: Double(step + 1), total: 3)
                        .tint(.brandEmerald)
                        .accessibilityHidden(true)
                    Text("第 \(step + 1) 步，共 3 步")
                        .font(.caption)
                        .foregroundStyle(Color.brandMuted)
                    switch step {
                    case 0: currencyStep
                    case 1: accountStep
                    default: firstTransactionStep
                    }
                    if step < 2 {
                        Button(action: saveStepAndContinue) {
                            Text("下一步")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(Color.primaryBlue, in: RoundedRectangle(cornerRadius: CornerRadius.medium))
                        }
                        .buttonStyle(.plain)
                        .disabled(step == 1 && accountName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Spacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("简记账")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if step > 0 && !savedFirstTransaction {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("上一步") { step -= 1 }
                            .accessibilityIdentifier("onboarding.previous")
                    }
                }
            }
            .sheet(isPresented: $showFirstTransaction) {
                AddTransactionSheet(onSaved: { savedFirstTransaction = true })
                    .environment(appState)
            }
            .alert("保存失败，请重试。", isPresented: $saveFailed) {
                Button("确定", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled()
    }

    private var currencyStep: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("选择常用币种").font(.title2.weight(.semibold))
            ForEach(["CNY", "USD", "EUR", "JPY", "HKD"], id: \.self) { code in
                let selected = currencyCode == code
                Button {
                    currencyCode = code
                } label: {
                    HStack {
                        Text(Locale.current.localizedString(forCurrencyCode: code) ?? code)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(code).fontWeight(.medium).foregroundStyle(Color.brandInk)
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected ? Color.brandEmerald : Color.secondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Spacing.m)
                    .frame(minHeight: 50)
                    .background(selected ? Color.brandEmerald.opacity(0.1) : Color(.secondarySystemBackground),
                                in: RoundedRectangle(cornerRadius: CornerRadius.medium))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("onboarding.currency.\(code)")
            }
        }
    }

    private var accountStep: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            Text("设置默认账户").font(.title2.weight(.semibold))
            TextField("账户名称", text: $accountName)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
        }
    }

    private var firstTransactionStep: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            if savedFirstTransaction {
                Label("第一笔已保存", systemImage: "checkmark.circle.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.brandEmerald)
                    .accessibilityIdentifier("onboarding.saved")
            } else {
                Text("记录第一笔").font(.title2.weight(.semibold))
                Button {
                    showFirstTransaction = true
                } label: {
                    Label("记一笔", systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(.primaryBlue)
                .accessibilityIdentifier("onboarding.firstTransaction")
            }

            Button {
                appState.completeNewUserSetup()
            } label: {
                Text("进入首页")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
    }

    private func saveStepAndContinue() {
        guard step == 1 else {
            step += 1
            return
        }
        guard let ledger = appState.currentLedger, let account = defaultAccount else {
            saveFailed = true
            return
        }
        // The setup is for a new ledger only. Never relabel an existing transaction.
        guard ledger.transactions?.isEmpty != false else {
            appState.completeNewUserSetup()
            return
        }
        ledger.currencyCode = currencyCode
        account.name = accountName.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try modelContext.save()
            step += 1
        } catch {
            modelContext.rollback()
            saveFailed = true
        }
    }
}

struct UpdateSummaryView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        NavigationStack {
            List {
                Label("账本打开失败时可重试并导出恢复包", systemImage: "shield.lefthalf.filled")
                Label("余额、预算、Widget 与 Siri 使用统一口径", systemImage: "equal.circle")
                Label("首页、流水、洞察和 iPad 导航已更新", systemImage: "rectangle.3.group")
            }
            .navigationTitle("简记账 · 简迹 2.0")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("知道了") { appState.dismissUpdateSummary() }
                }
            }
        }
        .presentationDetents([.medium])
        .interactiveDismissDisabled()
    }
}
