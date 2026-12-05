# 计算器（iOS）

SwiftUI 写的 iOS 计算器，在 Windows 上开发，由 GitHub Actions 编译成**未签名 IPA**，再自行签名安装。

## 功能
- 四则运算，先乘除后加减（`1 + 2 × 3 = 7`）
- 连按 `=` 重复上一步运算
- `AC` / `C`、`+/−`、`%`
- 在数字上左右滑动删除最后一位；长按数字可拷贝
- 用 `Decimal` 计算，避免 `0.1 + 0.2` 的浮点误差

## 拿到 IPA
- 推送到 `main` 后，在 Actions → 最新一次 **Build IPA** → Artifacts 下载 `Calculator-unsigned-ipa`
- 或者打一个 `v*` 标签（如 `v1.0`），IPA 会附在对应的 Release 上

下载后用自己的开发者证书签名（Sideloadly、ESign 等），Bundle ID 默认是 `com.cjh.calculator`，可在签名时改掉。

## 结构
- `Calculator/CalculatorEngine.swift`：计算逻辑
- `Calculator/ContentView.swift`：界面
- `project.yml`：XcodeGen 配置（CI 里生成 `.xcodeproj`）
- `scripts/make-icon.swift`：CI 里生成 App 图标
