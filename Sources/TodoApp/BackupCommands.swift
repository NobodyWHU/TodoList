import AppKit
import Foundation
import TodoCore
import UniformTypeIdentifiers

@MainActor
public enum BackupFileManager {
    public static func exportMarkdown(store: TodoStore) {
        let panel = NSSavePanel()
        panel.title = "导出 Markdown 待办文档"
        panel.nameFieldStringValue = "TodoList-\(dateStamp()).md"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.canCreateDirectories = true

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let markdown = BackupService.exportMarkdown(lists: store.lists, tasks: store.tasks)
        do {
            try markdown.write(to: url, atomically: true, encoding: .utf8)
            store.showToast("已导出 Markdown：\(url.lastPathComponent)")
        } catch {
            store.errorMessage = "导出 Markdown 失败：\(error.localizedDescription)"
        }
    }

    public static func exportJSON(store: TodoStore) {
        let panel = NSSavePanel()
        panel.title = "导出 JSON 全量备份"
        panel.nameFieldStringValue = "TodoList-Backup-\(dateStamp()).json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try BackupService.exportJSON(lists: store.lists, tasks: store.tasks)
            try data.write(to: url, options: .atomic)
            store.showToast("已导出 JSON 备份：\(url.lastPathComponent)")
        } catch {
            store.errorMessage = "导出 JSON 失败：\(error.localizedDescription)"
        }
    }

    public static func importJSON(store: TodoStore) {
        let panel = NSOpenPanel()
        panel.title = "从 JSON 备份恢复待办"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let preview = try BackupService.decodeJSON(data)

            let alert = NSAlert()
            alert.messageText = "选择导入恢复模式"
            alert.informativeText = "备份文件包含 \(preview.lists.count) 个清单和 \(preview.tasks.count) 条待办。\n\n• 合并导入：保留现有数据并按 ID 合并更新\n• 覆盖恢复：清空当前数据并完全还原为该备份"
            alert.alertStyle = .informational
            alert.addButton(withTitle: "合并导入")
            alert.addButton(withTitle: "覆盖恢复")
            alert.addButton(withTitle: "取消")

            let response = alert.runModal()
            let mode: ImportMode
            switch response {
            case .alertFirstButtonReturn:
                mode = .merge
            case .alertSecondButtonReturn:
                mode = .replace
            default:
                return
            }

            let summary = try BackupService.restore(from: data, mode: mode, into: store.repository)
            store.reload()
            store.selectedTaskId = store.visibleTasks.first?.id
            let modeText = mode == .merge ? "合并导入" : "覆盖恢复"
            store.showToast("\(modeText)成功：\(summary.listCount) 个清单，\(summary.taskCount) 条待办")
        } catch {
            store.errorMessage = "导入备份失败：\(error.localizedDescription)"
        }
    }

    private static func dateStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmm"
        return formatter.string(from: Date())
    }
}
