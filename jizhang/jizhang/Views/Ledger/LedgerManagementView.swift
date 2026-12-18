//
//  LedgerManagementView.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI
import SwiftData

struct LedgerManagementView: View {
    @Environment(\.modelContext) private var modelContext
    
    var body: some View {
        LedgerManagementContentView(modelContext: modelContext)
    }
}

private struct LedgerManagementContentView: View {
    @Environment(AppState.self) private var appState
    @StateObject private var viewModel: LedgerViewModel
    @Environment(\.hideTabBar) private var hideTabBar
    
    @Query(sort: \Ledger.sortOrder) private var ledgers: [Ledger]
    
    @State private var editingLedger: Ledger?
    @State private var errorMessage: String?

    private var access: LedgerAccess {
        appState.subscriptionManager.ledgerAccess(count: ledgers.count)
    }

    @State private var showDeleteAlert = false
    @State private var ledgerToDelete: Ledger?
    
    init(modelContext: ModelContext) {
        _viewModel = StateObject(wrappedValue: LedgerViewModel(modelContext: modelContext))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SubPageNavigationBar(title: "账本管理") {
                LedgerCreationButton(access: access, identifier: "ledger.management.create") {
                    Image(systemName: access.canCreate ? "plus" : "plus.circle")
                        .font(.system(size: 18))
                        .frame(width: 44, height: 44)
                }
            }
            
            List {
                Text(access.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("ledger.quota")

                // 活跃账本
                Section("活跃账本") {
                    if activeLedgers.isEmpty {
                        Text("还没有账本")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(activeLedgers) { ledger in
                            ledgerRow(ledger)
                        }
                    }
                }
                
                // 归档账本
                if !archivedLedgers.isEmpty {
                    Section("已归档账本") {
                        ForEach(archivedLedgers) { ledger in
                            ledgerRow(ledger)
                        }
                    }
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarHidden(true)
        .sheet(item: $editingLedger) { ledger in
            LedgerFormSheet(ledger: ledger, viewModel: viewModel)
        }
        .alert("未能完成操作", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("删除账本", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) { }
            Button("删除", role: .destructive) {
                if let ledger = ledgerToDelete {
                    deleteLedger(ledger)
                }
            }
        } message: {
            if let ledger = ledgerToDelete {
                Text("确定要删除\"\(ledger.name)\"吗?此操作无法撤销。")
            }
        }
        .onAppear {
            hideTabBar.wrappedValue = true
        }
        .onDisappear {
            hideTabBar.wrappedValue = false
        }
    }
    
    private var activeLedgers: [Ledger] {
        ledgers.filter { !$0.isArchived }
    }
    
    private var archivedLedgers: [Ledger] {
        ledgers.filter { $0.isArchived }
    }
    
    private func ledgerRow(_ ledger: Ledger) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ledger.iconName)
                .font(.title2.weight(.medium))
                .foregroundStyle(Color(hex: ledger.colorHex))
                .frame(width: 32)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { nameAndStatus(ledger) }
                        .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 4) { nameAndStatus(ledger) }
                }
                LedgerActivitySummary(ledger: ledger)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 菜单按钮
            Menu {
                // 编辑
                Button {
                    editingLedger = ledger
                } label: {
                    Label("编辑", systemImage: "pencil")
                }
                
                // 设为默认（仅非默认账本显示）
                if !ledger.isDefault && !ledger.isArchived {
                    Button {
                        setAsDefault(ledger)
                    } label: {
                        Label("设为默认", systemImage: "star.fill")
                    }
                }
                
                Divider()
                
                // 归档/取消归档
                if ledger.isArchived {
                    Button {
                        unarchiveLedger(ledger)
                    } label: {
                        Label("取消归档", systemImage: "arrow.uturn.backward")
                    }
                } else {
                    Button {
                        archiveLedger(ledger)
                    } label: {
                        Label("归档", systemImage: "archivebox")
                    }
                    .disabled(activeLedgers.count <= 1)
                }
                
                if appState.subscriptionManager.hasAccess(to: .deleteLedger) {
                    Divider()
                    Button(role: .destructive) {
                        ledgerToDelete = ledger
                        showDeleteAlert = true
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                    .disabled(!ledger.isArchived && activeLedgers.count <= 1)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("管理\(ledger.name)")
        }
        .contentShape(Rectangle())
        .onTapGesture {
            HapticManager.light()
            editingLedger = ledger
        }
    }
    
    @ViewBuilder
    private func nameAndStatus(_ ledger: Ledger) -> some View {
        Text(ledger.name)
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
        if ledger.isArchived {
            Text("已归档")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.secondary.opacity(0.12), in: Capsule())
        } else if ledger.isDefault {
            Text("默认")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.primaryBlue)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().stroke(Color.primaryBlue))
        }
    }

    private func deleteLedger(_ ledger: Ledger) {
        do {
            try viewModel.deleteLedger(ledger, subscriptionManager: appState.subscriptionManager)
            appState.validateCurrentLedger()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private func archiveLedger(_ ledger: Ledger) {
        do {
            try viewModel.archiveLedger(ledger)
            appState.validateCurrentLedger()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private func unarchiveLedger(_ ledger: Ledger) {
        do {
            try viewModel.unarchiveLedger(ledger)
            appState.validateCurrentLedger()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private func setAsDefault(_ ledger: Ledger) {
        do {
            try viewModel.setDefaultLedger(ledger)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack {
        LedgerManagementView()
            .modelContainer(for: Ledger.self)
            .environment(AppState())
    }
}
