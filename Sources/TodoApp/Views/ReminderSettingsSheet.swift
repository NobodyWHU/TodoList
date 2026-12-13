import SwiftUI
import TodoCore
import UserNotifications

public struct ReminderSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let store: TodoStore
    @Bindable var notificationManager: NotificationManager

    @State private var isSendingTest = false

    public var body: some View {
        let palette = AuroraPalette(colorScheme: colorScheme)

        ZStack {
            AuroraBackgroundView()

            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(palette.accentGradient)
                            .frame(width: 34, height: 34)
                            .shadow(color: palette.accent.opacity(0.45), radius: 8)
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("右上角通知与定时提醒")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(palette.primaryText)
                        Text("每天固定时间在屏幕右上角提醒你检查 TodoList")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.secondaryText)
                    }

                    Spacer()

                    permissionBadge(palette: palette)
                }

                // Permission Action Banner if not authorized
                if notificationManager.authorizationStatus == .denied {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(palette.danger)
                        Text("系统通知权限已关闭，请前往「系统设置 → 通知 → TodoList」开启横幅提醒。")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.primaryText)
                        Spacer()
                        Button("打开系统设置") {
                            notificationManager.openSystemNotificationSettings()
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .buttonStyle(.plain)
                    }
                    .padding(11)
                    .background(palette.danger.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(palette.danger.opacity(0.4), lineWidth: 1))
                } else if notificationManager.authorizationStatus == .notDetermined {
                    HStack(spacing: 10) {
                        Image(systemName: "bell.circle.fill")
                            .foregroundStyle(palette.warning)
                        Text("尚未授权系统通知，点击右侧按钮允许 TodoList 弹出右上角提醒。")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.primaryText)
                        Spacer()
                        Button("立即授权") {
                            Task {
                                _ = await notificationManager.requestAuthorization()
                                await notificationManager.reschedule(counts: store.counts)
                            }
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .buttonStyle(.plain)
                    }
                    .padding(11)
                    .background(palette.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(palette.warning.opacity(0.4), lineWidth: 1))
                }

                // Master Toggle + Daily Slots
                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("开启每日定时提醒")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(palette.primaryText)
                            Text("即使关闭主窗口，到点也会自动弹出系统通知，点击可直达「今天」视图")
                                .font(.system(size: 11.5))
                                .foregroundStyle(palette.mutedText)
                        }
                        Spacer()
                        Toggle("", isOn: $notificationManager.config.isMasterEnabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .tint(palette.accent)
                    }
                    .padding(12)
                    .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.border, lineWidth: 1))

                    slotRow(
                        icon: "sun.max.fill",
                        iconColor: Color(hex: "#F59E0B"),
                        title: "午间检查提醒",
                        subtitle: "检查上午进度与下午重点待办",
                        slot: $notificationManager.config.noon,
                        palette: palette
                    )
                    .disabled(!notificationManager.config.isMasterEnabled)
                    .opacity(notificationManager.config.isMasterEnabled ? 1.0 : 0.45)

                    slotRow(
                        icon: "moon.stars.fill",
                        iconColor: palette.accent,
                        title: "晚间复盘提醒",
                        subtitle: "收尾今日待办并规划明日清单",
                        slot: $notificationManager.config.evening,
                        palette: palette
                    )
                    .disabled(!notificationManager.config.isMasterEnabled)
                    .opacity(notificationManager.config.isMasterEnabled ? 1.0 : 0.45)

                    // Launch at Login Toggle
                    HStack {
                        Image(systemName: "menubar.rectangle")
                            .font(.system(size: 15))
                            .foregroundStyle(palette.accentSecondary)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("开机自动启动（常驻右上角菜单栏）")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.primaryText)
                            Text("重启 Mac 后自动在顶部状态栏待命并随时快速记待办")
                                .font(.system(size: 11.5))
                                .foregroundStyle(palette.mutedText)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { notificationManager.launchAtLoginEnabled },
                            set: { notificationManager.setLaunchAtLogin($0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(palette.accentSecondary)
                    }
                    .padding(12)
                    .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
                }

                if let err = notificationManager.lastError {
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.danger)
                }

                Spacer(minLength: 4)

                // Footer Buttons
                HStack {
                    Button {
                        isSendingTest = true
                        notificationManager.lastError = nil
                        Task {
                            let ok = await notificationManager.sendTestNotification(counts: store.counts)
                            isSendingTest = false
                            if ok {
                                store.showToast("已触发测试通知，1 秒后将在屏幕右上角弹出")
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "paperplane.fill")
                            Text(isSendingTest ? "发送中..." : "立即发送测试提醒")
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(palette.accentSoft, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.accentBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(isSendingTest)

                    Spacer()

                    Button("完成") {
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.accent)
                }
            }
            .padding(22)
        }
        .frame(width: 480, height: 440)
        .onAppear {
            Task {
                await notificationManager.refreshAuthorizationStatus()
                notificationManager.refreshLaunchAtLoginStatus()
            }
        }
        .onChange(of: notificationManager.config) { _, _ in
            Task {
                await notificationManager.reschedule(counts: store.counts)
            }
        }
    }

    @ViewBuilder
    private func permissionBadge(palette: AuroraPalette) -> some View {
        switch notificationManager.authorizationStatus {
        case .authorized, .provisional:
            Label("通知已授权", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.success)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.success.opacity(0.16), in: Capsule())
        case .denied:
            Label("权限未开", systemImage: "xmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.danger)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.danger.opacity(0.16), in: Capsule())
        default:
            Label("待授权", systemImage: "clock.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.warning)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(palette.warning.opacity(0.16), in: Capsule())
        }
    }

    private func slotRow(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        slot: Binding<ReminderSlot>,
        palette: AuroraPalette
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(iconColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.mutedText)
            }

            Spacer()

            DatePicker(
                "",
                selection: Binding(
                    get: {
                        Calendar.current.date(from: DateComponents(hour: slot.wrappedValue.hour, minute: slot.wrappedValue.minute)) ?? Date()
                    },
                    set: { newDate in
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                        slot.wrappedValue.hour = comps.hour ?? slot.wrappedValue.hour
                        slot.wrappedValue.minute = comps.minute ?? slot.wrappedValue.minute
                    }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .datePickerStyle(.stepperField)
            .frame(width: 82)
            .disabled(!slot.wrappedValue.isEnabled)

            Toggle("", isOn: slot.isEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(palette.accent)
        }
        .padding(12)
        .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(slot.wrappedValue.isEnabled ? palette.accentBorder.opacity(0.55) : palette.border, lineWidth: 1)
        )
    }
}
