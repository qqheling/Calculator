import CryptoKit
import Foundation

/// 检测更新：查询 GitHub 最新 Release，下载并校验 IPA。
/// iOS 不允许自签 App 自行替换安装，下载后需交给签名工具安装。
@MainActor
final class UpdateChecker: ObservableObject {
    enum Status: Equatable {
        case idle, checking, upToDate
        case available(ReleaseInfo)
        case failed(String)
    }

    @Published private(set) var status: Status = .idle
    @Published private(set) var downloading = false
    @Published private(set) var downloadError: String?
    @Published private(set) var fileURL: URL?
    /// 自动检查发现新版本时弹出
    @Published var prompt: ReleaseInfo?

    static let autoCheckKey = "update.autoCheck"
    static let autoDownloadKey = "update.autoDownload"
    private let lastCheckKey = "update.lastCheck"
    private let skippedKey = "update.skipped"
    private let endpoint = URL(string: "https://api.github.com/repos/qqheling/Calculator/releases/latest")!
    private let defaults = UserDefaults.standard

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Updates", isDirectory: true)
    }

    /// 打开 App 时调用，成功检查后 12 小时内不再重复
    func autoCheck() async {
        guard defaults.object(forKey: Self.autoCheckKey) as? Bool ?? true else { return }
        let last = defaults.double(forKey: lastCheckKey)
        guard abs(Date().timeIntervalSince1970 - last) > 12 * 3600 else { return }
        await check()
        guard case .available(let release) = status,
              defaults.string(forKey: skippedKey) != release.version else { return }
        if defaults.object(forKey: Self.autoDownloadKey) as? Bool ?? true {
            await download(release)
        }
        prompt = release
    }

    func check() async {
        guard status != .checking, !downloading else { return }
        status = .checking
        do {
            var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 403 || code == 429 {
                status = .failed("查询太频繁，请稍后再试")
                return
            }
            guard code == 200 else { throw URLError(.badServerResponse) }
            let release = try JSONDecoder().decode(ReleaseInfo.self, from: data)
            defaults.set(Date().timeIntervalSince1970, forKey: lastCheckKey)
            downloadError = nil
            if ReleaseInfo.isNewer(release.version, than: currentVersion) {
                let file = localFile(for: release)
                fileURL = FileManager.default.fileExists(atPath: file.path) ? file : nil
                status = .available(release)
            } else {
                fileURL = nil
                try? FileManager.default.removeItem(at: folder)
                status = .upToDate
            }
        } catch {
            status = .failed("无法连接 GitHub，请检查网络后重试")
        }
    }

    func download(_ release: ReleaseInfo) async {
        guard !downloading, fileURL == nil else { return }
        guard let ipa = release.ipa else {
            downloadError = "这个版本没有附带安装包，请到发布页查看"
            return
        }
        downloading = true
        downloadError = nil
        defer { downloading = false }
        do {
            let (temp, response) = try await URLSession.shared.download(from: ipa.browser_download_url)
            defer { try? FileManager.default.removeItem(at: temp) }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let data = try Data(contentsOf: temp)
            guard data.count == ipa.size, Self.matches(data, digest: ipa.digest) else {
                downloadError = "安装包校验失败，请重新下载"
                return
            }
            try? FileManager.default.removeItem(at: folder)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = localFile(for: release)
            try data.write(to: file, options: .atomic)
            fileURL = file
        } catch {
            downloadError = "下载失败，请检查网络后重试"
        }
    }

    func skip(_ release: ReleaseInfo) {
        defaults.set(release.version, forKey: skippedKey)
    }

    private func localFile(for release: ReleaseInfo) -> URL {
        let safe = release.version.filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" }
        return folder.appendingPathComponent("荷凌计算器\(safe).ipa")
    }

    private static func matches(_ data: Data, digest: String?) -> Bool {
        guard let digest, digest.hasPrefix("sha256:") else { return true }
        let hex = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return digest.dropFirst(7).lowercased() == hex
    }
}
