import SwiftUI

/// 新版本详情：更新说明、下载、交给签名工具
struct UpdateDetail: View {
    @ObservedObject var updater: UpdateChecker
    let release: ReleaseInfo

    var body: some View {
        Section {
            LabeledContent("最新版本", value: release.version)
            LabeledContent("当前版本", value: updater.currentVersion)
        }
        if !release.notes.isEmpty {
            Section("更新内容") {
                Text(notes).font(.subheadline)
            }
        }
        Section {
            if let file = updater.fileURL {
                ShareLink(item: file) {
                    Label("用签名工具打开安装包", systemImage: "square.and.arrow.up")
                }
            } else if updater.downloading {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("正在下载…").foregroundStyle(.secondary)
                }
            } else {
                Button {
                    Task { await updater.download(release) }
                } label: {
                    Label("下载安装包", systemImage: "arrow.down.circle")
                }
            }
            Link(destination: release.html_url) {
                Label("打开发布页", systemImage: "safari")
            }
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let error = updater.downloadError {
                    Text(error).foregroundStyle(.red)
                }
                Text("安装包未签名，iOS 不允许 App 自己替换安装。下载后选择签名工具，或存到「文件」，用原来的证书和 Bundle ID 签名后覆盖安装，历史记录会保留。")
            }
        }
    }

    private var notes: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: release.notes, options: options)) ?? AttributedString(release.notes)
    }
}

/// 自动检查发现新版本时的弹窗
struct UpdatePrompt: View {
    @ObservedObject var updater: UpdateChecker
    let release: ReleaseInfo
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                UpdateDetail(updater: updater, release: release)
                Section {
                    Button("跳过这个版本", role: .destructive) {
                        updater.skip(release)
                        dismiss()
                    }
                }
            }
            .navigationTitle("发现新版本")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("以后再说") { dismiss() }
                }
            }
        }
    }
}

/// 设置页里的「更新」一节
struct UpdateSettingsSection: View {
    @ObservedObject var updater: UpdateChecker
    @AppStorage(UpdateChecker.autoCheckKey) private var autoCheck = true
    @AppStorage(UpdateChecker.autoDownloadKey) private var autoDownload = true

    var body: some View {
        Section {
            Toggle("自动检查更新", isOn: $autoCheck)
            Toggle("自动下载安装包", isOn: $autoDownload)
                .disabled(!autoCheck)
            if case .available(let release) = updater.status {
                NavigationLink("发现新版本 \(release.version)") {
                    Form { UpdateDetail(updater: updater, release: release) }
                        .navigationTitle("发现新版本")
                }
            }
            Button {
                Task { await updater.check() }
            } label: {
                HStack {
                    Text("检查更新")
                    Spacer()
                    statusView
                }
            }
            .disabled(updater.status == .checking || updater.downloading)
        } header: {
            Text("更新")
        } footer: {
            Text("从 GitHub 获取新版本，连不上时自动换备用线路。安装包下载好后，需要用签名工具签名安装。")
        }
    }

    @ViewBuilder private var statusView: some View {
        switch updater.status {
        case .checking:
            ProgressView()
        case .upToDate:
            Text("已是最新版本").foregroundStyle(.secondary)
        case .failed(let message):
            Text(message).font(.footnote).foregroundStyle(.red)
        case .idle, .available:
            EmptyView()
        }
    }
}
