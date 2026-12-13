import SwiftUI
import TodoCore

public struct ListEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appThemeStyle) private var themeStyle
    @AppStorage("listDeletePreference") private var listDeletePrefRaw: String = ListDeletePreference.ask.rawValue

    let store: TodoStore
    let existingList: TodoList?
    var onRequestDelete: ((TodoList) -> Void)? = nil

    @State private var name: String
    @State private var selectedIcon: String
    @State private var selectedColorHex: String

    public init(store: TodoStore, existingList: TodoList?, onRequestDelete: ((TodoList) -> Void)? = nil) {
        self.store = store
        self.existingList = existingList
        self.onRequestDelete = onRequestDelete
        _name = State(initialValue: existingList?.name ?? "")
        _selectedIcon = State(initialValue: existingList?.icon ?? "sparkles")
        _selectedColorHex = State(initialValue: existingList?.colorHex ?? "#A855F7")
    }

    public var body: some View {
        let palette = AuroraPalette(style: themeStyle, colorScheme: colorScheme)
        ZStack {
            AuroraBackgroundView()
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(existingList == nil ? "新建清单" : "编辑清单")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Spacer()
                    // Live Preview Pill
                    HStack(spacing: 6) {
                        Image(systemName: selectedIcon)
                            .foregroundStyle(Color(hex: selectedColorHex))
                        Text(name.trimmingCharacters(in: .whitespaces).isEmpty ? "清单预览" : name)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.primaryText)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.cardFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color(hex: selectedColorHex).opacity(0.45), lineWidth: 1))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("清单名称")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.secondaryText)
                    TextField("例如：核心研发、学习计划、旅行清单...", text: $name)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(palette.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(palette.border, lineWidth: 1)
                        )
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("强调色")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.secondaryText)
                    HStack(spacing: 10) {
                        ForEach(AuroraSwatches.listColors, id: \.hex) { swatch in
                            Button {
                                selectedColorHex = swatch.hex
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: swatch.hex))
                                        .frame(width: 24, height: 24)
                                    if selectedColorHex == swatch.hex {
                                        Circle()
                                            .strokeBorder(Color.white, lineWidth: 2)
                                            .frame(width: 30, height: 30)
                                    }
                                }
                                .frame(width: 32, height: 32)
                            }
                            .buttonStyle(.plain)
                            .help(swatch.name)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("图标")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.secondaryText)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                        ForEach(AuroraSwatches.listIcons, id: \.self) { icon in
                            let isSelected = selectedIcon == icon
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(isSelected ? Color(hex: selectedColorHex) : palette.secondaryText)
                                    .frame(width: 36, height: 34)
                                    .background(
                                        isSelected ? Color(hex: selectedColorHex).opacity(0.18) : palette.cardFill,
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(isSelected ? Color(hex: selectedColorHex).opacity(0.7) : palette.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack {
                    if let existingList {
                        Button(role: .destructive) {
                            let pref = ListDeletePreference(rawValue: listDeletePrefRaw) ?? .ask
                            dismiss()
                            if let onRequestDelete {
                                onRequestDelete(existingList)
                            } else {
                                store.requestDeleteList(existingList, preference: pref)
                            }
                        } label: {
                            Label("删除清单", systemImage: "trash")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.danger)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                    Button(existingList == nil ? "创建清单" : "保存更改") {
                        store.saveList(id: existingList?.id, name: name, icon: selectedIcon, colorHex: selectedColorHex)
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .buttonStyle(.borderedProminent)
                    .tint(Color(hex: selectedColorHex))
                }
            }
            .padding(22)
        }
        .frame(width: 400, height: 350)
    }
}
