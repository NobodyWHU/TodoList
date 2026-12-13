import SwiftUI
import TodoCore

public struct MainWorkspaceView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: TodoStore
    @Bindable var notificationManager: NotificationManager
    @Binding var appearanceMode: AppearanceMode

    @FocusState private var isSearchFocused: Bool

    public var body: some View {
        let palette = AuroraPalette(colorScheme: colorScheme)

        ZStack(alignment: .bottom) {
            AuroraBackgroundView()

            VStack(spacing: 0) {
                // Aurora Custom Top Header Bar
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(palette.accentGradient)
                                .frame(width: 24, height: 24)
                                .shadow(color: palette.accent.opacity(0.45), radius: 6)
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        Text("TodoList")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.primaryText)
                        Text("AURORA")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(palette.accentSoft, in: Capsule())
                    }

                    Spacer()

                    // Global Search Box
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.mutedText)
                        TextField("搜索标题、备注或子任务...", text: $store.filterOptions.searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.primaryText)
                            .focused($isSearchFocused)
                            .frame(width: 200)
                        if !store.filterOptions.searchText.isEmpty {
                            Button {
                                store.filterOptions.searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.mutedText)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text("⌘F")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(palette.mutedText)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(palette.border, lineWidth: 0.8))
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(isSearchFocused ? palette.accentBorder : palette.border, lineWidth: 1)
                    )

                    // Appearance Switcher (深色极光 / 浅色钛银 / 跟随系统)
                    HStack(spacing: 2) {
                        ForEach(AppearanceMode.allCases) { mode in
                            let active = appearanceMode == mode
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    appearanceMode = mode
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: mode.icon)
                                        .font(.system(size: 11))
                                    if active {
                                        Text(mode.label)
                                            .font(.system(size: 11, weight: .semibold))
                                    }
                                }
                                .foregroundStyle(active ? palette.accent : palette.mutedText)
                                .padding(.horizontal, active ? 8 : 6)
                                .padding(.vertical, 5)
                                .background(active ? palette.accentSoft : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .help(mode.label)
                        }
                    }
                    .padding(3)
                    .background(palette.cardFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))

                    // Daily Reminder Settings Button
                    Button {
                        store.isReminderSettingsPresented = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: notificationManager.config.isMasterEnabled ? "bell.badge.fill" : "bell.slash")
                                .font(.system(size: 11.5))
                                .foregroundStyle(notificationManager.config.isMasterEnabled ? palette.accent : palette.mutedText)
                            Text(notificationManager.config.isMasterEnabled ? notificationManager.config.summaryText : "提醒关闭")
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(notificationManager.config.isMasterEnabled ? palette.primaryText : palette.mutedText)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            notificationManager.config.isMasterEnabled ? palette.accentSoft : palette.cardFill,
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                notificationManager.config.isMasterEnabled ? palette.accentBorder : palette.border,
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .help("配置每日定时提醒（默认 12:00 · 20:00）与开机自启")

                    // Backup / Export Menu
                    Menu {
                        Button {
                            BackupFileManager.exportMarkdown(store: store)
                        } label: {
                            Label("导出 Markdown (.md)", systemImage: "doc.text")
                        }
                        Button {
                            BackupFileManager.exportJSON(store: store)
                        } label: {
                            Label("导出 JSON 全量备份 (.json)", systemImage: "square.and.arrow.up")
                        }
                        Divider()
                        Button {
                            BackupFileManager.importJSON(store: store)
                        } label: {
                            Label("从 JSON 备份恢复...", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "externaldrive.badge.icloud")
                                .font(.system(size: 12))
                            Text("备份")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(palette.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.cardFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(palette.sidebarSurface.opacity(0.9))

                Divider().overlay(palette.border)

                // 3-Column Resizable Workspace
                HSplitView {
                    SidebarView(store: store)
                        .frame(minWidth: 210, idealWidth: 235, maxWidth: 290)

                    TaskListView(store: store)
                        .frame(minWidth: 340, idealWidth: 440, maxWidth: .infinity)

                    TaskDetailView(store: store)
                        .frame(minWidth: 290, idealWidth: 340, maxWidth: 440)
                }
            }

            // Floating Status Toast
            if let toast = store.statusToast {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(palette.success)
                    Text(toast)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(palette.accentBorder, lineWidth: 1))
                .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: store.statusToast)
        .sheet(isPresented: $store.isListEditorPresented) {
            ListEditorSheet(store: store, existingList: store.editingList)
                .preferredColorScheme(appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $store.isReminderSettingsPresented) {
            ReminderSettingsSheet(store: store, notificationManager: notificationManager)
                .preferredColorScheme(appearanceMode.preferredColorScheme)
        }
        .alert("操作提示", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("确定", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
        .onChange(of: store.focusSearchToken) { _, _ in
            isSearchFocused = true
        }
    }
}
