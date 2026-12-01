import AppKit
import SwiftUI

@main
struct ClaudeZhLauncherApp: App {
    @StateObject private var launcher = ClaudeLauncher()

    var body: some Scene {
        WindowGroup {
            LauncherView(launcher: launcher)
                .frame(width: 680, height: 620)
                .preferredColorScheme(nil)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

@MainActor
final class ClaudeLauncher: ObservableObject {
    @Published private(set) var appInstalled = false
    @Published private(set) var appVersion = "未检测到"
    @Published private(set) var chineseResourcesInstalled = false
    @Published private(set) var localeReady = false
    @Published private(set) var signatureValid = false
    @Published private(set) var isWorking = false
    @Published var statusMessage = "正在检查 Claude 中文版…"
    @Published var isShowingError = false

    let localizedAppURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Applications/Claude-zh-CN.app", isDirectory: true)

    private var appResourcesURL: URL {
        localizedAppURL.appendingPathComponent("Contents/Resources", isDirectory: true)
    }

    private var localeConfigURLs: [URL] {
        let support = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support", isDirectory: true)
        return ["Claude", "Claude-3p"].map {
            support.appendingPathComponent($0, isDirectory: true)
                .appendingPathComponent("config.json")
        }
    }

    private var officialAppURL: URL {
        URL(fileURLWithPath: "/Applications/Claude.app", isDirectory: true)
    }

    init() {
        refreshStatus()
    }

    func refreshStatus() {
        let infoURL = localizedAppURL.appendingPathComponent("Contents/Info.plist")
        let info = NSDictionary(contentsOf: infoURL) as? [String: Any] ?? [:]
        appVersion = info["CFBundleShortVersionString"] as? String ?? "未知版本"
        appInstalled = FileManager.default.fileExists(atPath: infoURL.path)

        let frontendArchive = appResourcesURL.appendingPathComponent("ion-dist.asar")
        let languageFile = appResourcesURL.appendingPathComponent("zh-CN.json")
        chineseResourcesInstalled = FileManager.default.fileExists(atPath: frontendArchive.path)
            && FileManager.default.fileExists(atPath: languageFile.path)

        localeReady = localeConfigURLs.allSatisfy { readLocale(from: $0) == "zh-CN" }
        signatureValid = appInstalled && verifyCodeSignature()

        if !appInstalled {
            statusMessage = "找不到 Claude 中文版，请先完成安装。"
        } else if !chineseResourcesInstalled {
            statusMessage = "检测到应用副本，但中文资源不完整。"
        } else if !localeReady {
            statusMessage = "启动时会自动校正为简体中文。"
        } else if signatureValid {
            statusMessage = "简体中文资源与启动设置已就绪。"
        } else {
            statusMessage = "中文资源已安装，签名校验需要检查。"
        }
    }

    func launchCode() {
        launch(route: "claude://code/new?source=desktop_action")
    }

    func launchChat() {
        launch(route: "claude://claude.ai/new?surface=chat&source=desktop_action")
    }

    private func launch(route: String) {
        guard appInstalled else {
            showError("未找到 Claude 中文版。请先确认它位于 ~/Applications/Claude-zh-CN.app。")
            return
        }

        isWorking = true
        do {
            let localeChanged = try setChineseLocale()
            refreshStatus()

            if let officialApp = runningOfficialApp() {
                guard confirmOfficialQuitForChineseLaunch() else {
                    isWorking = false
                    statusMessage = "已取消启动。请退出官方版 Claude 后，再从启动器打开汉化版。"
                    return
                }
                guard officialApp.terminate() else {
                    isWorking = false
                    showError("官方版 Claude 暂时无法退出。请保存工作并退出官方版，再启动汉化版。")
                    return
                }
                waitForExit(of: officialApp, route: route)
                return
            }

            if localeChanged, let runningCopy = runningLocalizedApp() {
                guard confirmRestartForChinese(route: route) else {
                    isWorking = false
                    statusMessage = "简体中文设置已保存。退出 Claude 中文版后，再点击启动即可生效。"
                    return
                }
                guard runningCopy.terminate() else {
                    isWorking = false
                    showError("Claude 中文版暂时无法退出。请先保存任务并退出应用，再重新启动。")
                    return
                }
                waitForExit(of: runningCopy, route: route)
                return
            }

            openApplication(localizedAppURL, route: route)
        } catch {
            isWorking = false
            showError("设置简体中文失败。\n\(error.localizedDescription)")
        }
    }

    private func runningLocalizedApp() -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.anthropic.claudefordesktop")
            .first { $0.bundleURL?.standardizedFileURL == localizedAppURL.standardizedFileURL }
    }

    private func runningOfficialApp() -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.anthropic.claudefordesktop")
            .first { $0.bundleURL?.standardizedFileURL == officialAppURL.standardizedFileURL }
    }

    private func confirmOfficialQuitForChineseLaunch() -> Bool {
        let alert = NSAlert()
        alert.messageText = "请先退出官方版 Claude"
        alert.informativeText = "检测到官方版仍在运行。两个版本分别访问钥匙串时可能连续要求输入密码。请先保存工作，启动器会退出官方版并打开汉化版。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "保存并继续")
        alert.addButton(withTitle: "取消")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func confirmRestartForChinese(route: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = "切换简体中文需要重启 Claude 中文版"
        alert.informativeText = "启动器已更新简体中文语言设置。重启前请保存正在运行的本地任务。"
        alert.alertStyle = .warning
        let restartAction = route.contains("surface=chat")
            ? "重启并打开 Claude 聊天"
            : "重启并启动 Claude Code"
        alert.addButton(withTitle: restartAction)
        alert.addButton(withTitle: "稍后")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func waitForExit(of app: NSRunningApplication, route: String) {
        Task { @MainActor in
            for _ in 0..<50 {
                if app.isTerminated {
                    openApplication(localizedAppURL, route: route)
                    return
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
            isWorking = false
            showError("Claude 中文版尚未退出。保存任务后退出应用，再点击启动 Claude Code。")
        }
    }

    private func openApplication(_ appURL: URL, route: String?) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        if let route {
            process.arguments = ["-a", appURL.path, route]
        } else {
            process.arguments = ["-a", appURL.path]
        }
        process.terminationHandler = { [weak self] process in
            Task { @MainActor in
                self?.isWorking = false
                if process.terminationStatus != 0 {
                    self?.showError("macOS 无法启动 Claude。请检查应用位置和权限。")
                } else {
                    if route?.contains("surface=chat") == true {
                        self?.statusMessage = "已请求打开简体中文聊天首页。"
                    } else if route != nil {
                        self?.statusMessage = "已请求打开简体中文 Code 会话。"
                    } else {
                        self?.statusMessage = "已请求打开 Claude。"
                    }
                }
            }
        }

        do {
            try process.run()
        } catch {
            isWorking = false
            showError("启动 Claude 失败。\n\(error.localizedDescription)")
        }
    }

    private func setChineseLocale() throws -> Bool {
        var changed = false

        for configURL in localeConfigURLs {
            var config: [String: Any] = [:]
            if let data = try? Data(contentsOf: configURL),
               let existing = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                config = existing
            }
            if config["locale"] as? String != "zh-CN" {
                changed = true
            }
            config["locale"] = "zh-CN"

            let data = try JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted, .sortedKeys])
            try FileManager.default.createDirectory(
                at: configURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )

            if FileManager.default.fileExists(atPath: configURL.path), readLocale(from: configURL) != "zh-CN" {
                let backupURL = configURL.appendingPathExtension("backup-before-claude-zh-launcher")
                if !FileManager.default.fileExists(atPath: backupURL.path) {
                    try FileManager.default.copyItem(at: configURL, to: backupURL)
                }
            }
            try data.write(to: configURL, options: .atomic)
        }
        return changed
    }

    private func readLocale(from url: URL) -> String? {
        guard let data = try? Data(contentsOf: url),
              let config = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return config["locale"] as? String
    }

    private func verifyCodeSignature() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        process.arguments = ["--verify", "--deep", "--strict", localizedAppURL.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    private func showError(_ message: String) {
        statusMessage = message
        isShowingError = true
    }
}

struct LauncherView: View {
    @ObservedObject var launcher: ClaudeLauncher

    private let accent = Color(red: 0.82, green: 0.39, blue: 0.27)

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            hero
            statusPanel
            launchActions
            footer
        }
        .padding(30)
        .background(Color(nsColor: .windowBackgroundColor))
        .alert("启动器提示", isPresented: $launcher.isShowingError) {
            Button("好", role: .cancel) {}
        } message: {
            Text(launcher.statusMessage)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(accent.gradient)
                    .frame(width: 44, height: 44)
                Image(systemName: "sparkle")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Claude 中文版")
                    .font(.system(size: 17, weight: .semibold))
                Text("聊天与 Code 模式启动器")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Label("简体中文", systemImage: "character.book.closed.fill")
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(accent.opacity(0.11), in: Capsule())
                .foregroundStyle(accent)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("中文对话，从这里开始。")
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .tracking(-0.5)
            Text("启动后进入 Claude 聊天首页，完整侧栏与项目入口随之显示。")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
            Text("Claude Desktop \(launcher.appVersion)")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.tertiary)
                .padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            LinearGradient(
                colors: [accent.opacity(0.12), accent.opacity(0.035)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("安装状态")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button {
                    launcher.refreshStatus()
                } label: {
                    Label("重新检测", systemImage: "arrow.clockwise")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 12, weight: .medium))
            }

            HStack(spacing: 10) {
                StatusItem(title: "中文版应用", value: launcher.appInstalled && launcher.chineseResourcesInstalled ? "已就绪" : "未就绪", isGood: launcher.appInstalled && launcher.chineseResourcesInstalled)
                StatusItem(title: "简体中文", value: launcher.localeReady ? "已启用" : "启动时校正", isGood: true)
                StatusItem(title: "完整性校验", value: launcher.signatureValid ? "通过" : "需检查", isGood: launcher.signatureValid)
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(.secondary)
                    .padding(.top, 1)
                Text(launcher.statusMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(17)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var launchActions: some View {
        VStack(spacing: 10) {
            Button {
                launcher.launchChat()
            } label: {
                HStack(spacing: 10) {
                    if launcher.isWorking {
                        ProgressView().controlSize(.small).tint(.white)
                    } else {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    Text(launcher.isWorking ? "正在启动…" : "启动 Claude 聊天模式")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .semibold))
                        .opacity(0.8)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(height: 50)
                .background(accent.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(launcher.isWorking || !launcher.appInstalled)
            .keyboardShortcut(.defaultAction)

            Button {
                launcher.launchCode()
            } label: {
                Label("Code 编程模式", systemImage: "chevron.left.forwardslash.chevron.right")
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
            }
            .buttonStyle(.bordered)
            .disabled(launcher.isWorking || !launcher.appInstalled)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 7) {
            Divider()
            Label("汉化版单独运行，启动前会检查官方版。", systemImage: "checkmark.shield")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            Text("钥匙串弹窗选择“始终允许”可记住访问授权。若选择“拒绝”，Claude 仍会启动，但加密保存的密钥不可用。")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct StatusItem: View {
    let title: String
    let value: String
    let isGood: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Label(value, systemImage: isGood ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isGood ? Color.green : Color.orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
