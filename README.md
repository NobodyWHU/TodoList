# TodoList（macOS 原生 · 极光钛金属版）

一款轻量、零第三方依赖的 macOS 原生待办应用，基于 **Swift 6 + SwiftUI + 系统 SQLite3（WAL）** 构建，采用 **极光钛金属（Aurora Titanium）** 双态视觉设计，同时支持顶部菜单栏快捷面板与三栏 GTD 主工作台。

## 核心特性

- **双入口协同**：顶部系统菜单栏实时显示今日待办计数并支持随时弹窗速记；关闭主窗口后常驻菜单栏不退出，点击即可唤起三栏主工作台。
- **右上角定时提醒与开机自启**：内置 macOS 原生通知中心横幅提醒，默认每天 **12:00（午间检查）** 与 **20:00（晚间复盘）** 自动弹窗提醒检查待办（携带实时进度摘要、点击通知直达「今天」视图），支持自定义时间、立即发送测试通知及一键开启开机自启。
- **GTD 视图与任务管理**：
  - 智能视图：`收集箱`、`今天（含已逾期提醒与一键顺延）`、`即将到来（按日期分组）`、`全部待办`、`已完成`。
  - 自定义清单：支持自定义图标、主题色与删除保护（删除清单时任务自动移回收集箱）。
  - 任务全属性：优先级（高/中/低/普通）、截止日期快捷项与日历选择、子任务拆解与进度统计、备注、全文检索（标题 + 备注 + 子任务）与多维排序。
- **极光钛金属视觉**：支持 **深色极光 / 浅色钛银 / 跟随系统** 三态实时切换。
- **本地存储与数据主权**：
  - 默认落盘于 `~/Library/Application Support/TodoList/todolist.sqlite`（启用 `WAL` 与外键约束），升级重装不丢数据。
  - 支持一键导出标准复选框 **Markdown（`.md`）**，以及 **JSON（`.json`）** 全量备份与「合并导入 / 覆盖恢复」。

---

## 环境要求

- **macOS 14.0 及以上**（支持 Apple Silicon 与 Intel Mac）
- 已安装 Xcode Command Line Tools（无需安装完整版 Xcode）：
  ```bash
  xcode-select --install
  ```

---

## 快速编译与安装

```bash
git clone https://github.com/NobodyWHU/TodoList.git
cd TodoList
./scripts/package_app.sh --install
```

脚本会自动完成：
1. Release 编译本机原生可执行文件；
2. 渲染全尺寸 Retina 极光钛金属 `AppIcon.icns`；
3. 组装并本地签名 `dist/TodoList.app`；
4. 安装到 `/Applications/TodoList.app`。

> 如无 `/Applications` 写入权限，可安装到当前用户目录：
> ```bash
> ./scripts/package_app.sh --install-dir ~/Applications
> ```

---

## 后续升级更新

```bash
git pull
./scripts/package_app.sh --install
```

数据保存在 `~/Library/Application Support/TodoList/todolist.sqlite`，覆盖安装应用不会影响已有待办。

---

## 运行单元测试

```bash
./scripts/test.sh
```

---

## 常用快捷键

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘N` | 聚焦快速新建待办 |
| `⇧⌘N` | 新建自定义清单 |
| `⌘F` | 聚焦全局搜索 |
| `⌘1` ~ `⌘5` | 切换「收集箱 / 今天 / 即将到来 / 全部待办 / 已完成」 |
| `⇧⌘E` | 导出 Markdown 文档 |
| `⌘,` | 打开定时提醒设置（12:00 / 20:00） |
| `⌘⌫` | 删除当前选中待办 |
