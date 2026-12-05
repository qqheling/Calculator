# 荷凌计算器（iOS）

SwiftUI 写的 iOS 计算器，在 Windows 上开发，由 GitHub Actions 编译成**未签名 IPA**，再自行签名安装。

## 功能
- 算式输入，先乘除后加减（`1+2×3=7`），输入时实时预览结果
- 历史记录：自动保存；点一条把结果接到当前算式，长按复制或删除；左下角 ⌄ 收起/展开
- 按 `=` 后直接按运算符，接着上一个结果算
- `c` 清空当前算式，`←` 退格（长按清空）
- 液态玻璃效果（iOS 26+ 系统 Liquid Glass，可在设置里关闭）
- 6 套主题：雾蓝、暗夜、樱粉、薄荷、纸白、深海
- 设置：保留小数位数（默认 8 位，四舍五入）、按键震动、清空历史
- 用 `Decimal` 计算，避免 `0.1+0.2` 的浮点误差
- 首页工具：科学、分数、货币（在线汇率）、单位转换、进制、亲戚称呼、万能公式、大写金额、BMI、房贷、个税、理财、小费、日期

## 拿到 IPA
- 推送到 `main` 后，在 Actions → 最新一次 **Build IPA** → Artifacts 下载 `Calculator-unsigned-ipa`
- 或者打一个 `v*` 标签（如 `v1.1`），IPA 会附在对应的 Release 上

下载后用自己的开发者证书签名，Bundle ID 默认是 `com.cjh.calculator`，可在签名时改掉。

## 结构
- `Calculator/CalculatorEngine.swift`：算式解析、计算、历史记录
- `Calculator/ContentView.swift`：主界面
- `Calculator/Theme.swift`：主题配色
- `Calculator/SettingsView.swift`：设置页
- `project.yml`：XcodeGen 配置（CI 里生成 `.xcodeproj`）
- `assets/AppIcon-source.png`：App 图标原图（CI 里压平透明通道后使用）
- `scripts/flatten-icon.swift`：压平图标的脚本

