# LaunchGrace

优雅的 macOS 开机延迟错峰启动管理器 —— **彻底告别重启后一堆软件弹「未获得系统权限」的烦恼，平时 0 内存常驻。**

## 为什么需要它？

在 macOS 上，很多依赖「辅助功能 / 屏幕录制 / 输入监控」的效率工具（如 CleanShot X、PopClip、Paste、Mos、MacGesture 等）放在系统「登录项」里时，会在开机登录第 0 秒同时抢跑。此时系统隐私服务（`tccd`）尚未完全就绪，导致这些软件集体弹窗提示没有权限——但只要手动退出重开就立刻正常。

**LaunchGrace** 通过将这批应用从系统登录项移出，改为登录后延迟几秒再逐个错峰静默启动，从根源避开抢跑，完全不需要重新删除或重授任何系统隐私权限。

## 核心特性

- **双栏可视化对照**：左栏管理延迟启动列表，右栏实时读取 macOS「系统登录项」，支持一键「移入延迟」与一键「移回系统登录项」。
- **支持拖拽与多选添加**：直接把 Finder 里的 `.app` 拖进窗口，或点击「+ 添加应用」批量选择（完整支持 `/Applications/Setapp` 等子目录）。
- **零常驻内存**：界面关闭即完全退出，不驻留菜单栏也不占后台内存。开机时由原生 `LaunchAgent` 调用 `--run-delayed` 静默执行，拉起所有软件后立即退出。
- **可控与可观测**：自由调节「开机初始等待（默认 12 秒）」「应用间隔（默认 0.8 秒）」「后台静默打开（不抢焦点）」，内置「立即测试」和执行日志查看。
- **随时一键无痕还原**：内置「全部还原」按钮，一键把所有应用加回系统登录项并移除 LaunchAgent。

## 系统要求

- macOS 14.0 (Sonoma) 及以上
- 零第三方依赖，纯原生 SwiftUI + AppKit

## 使用方式

1. 将 `LaunchGrace.app` 拖入 `/Applications`（或 `~/Applications`）并打开。
2. 首次读取系统登录项时，macOS 会询问是否允许访问「System Events」，点击「好」即可。
3. 在右侧「系统登录项」中，点击容易弹窗的应用旁边的 **「移入延迟」**。
4. 确认顶部 **「开机服务已启用」** 为绿灯状态，关闭窗口即可。下次重启自动生效。

## 工作原理与文件位置

LaunchGrace 所有数据透明可读，均存放在当前用户的标准目录：

- 配置文件：`~/Library/Application Support/LaunchGrace/config.json`
- 开机触发器：`~/Library/LaunchAgents/com.launchgrace.runner.plist`（仅 `RunAtLoad = true`，拉完即退出）
- 运行日志：`~/Library/Logs/LaunchGrace.log`（自动保留最近 250 行）

## 从源码构建与打包

```bash
chmod +x scripts/build-release.sh
./scripts/build-release.sh
```

构建产物将输出到 `dist/LaunchGrace.app` 与 `dist/LaunchGrace-1.0.0.dmg`。如需使用 Apple Developer ID 签名，可传入环境变量：

```bash
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/build-release.sh
```

## License

MIT
