# 荷凌计算器（iOS）

SwiftUI 写的 iOS 计算器，在 Windows 上开发，由 GitHub Actions 编译成**未签名 IPA**，再自行签名安装。

## 功能
**计算页**
- 算式输入，先乘除后加减，支持括号和百分号（`200+10%` = 220），输入时实时预览结果
- 历史记录：自动保存，可搜索、加备注、编辑算式；点一条把结果接到当前算式
- 6 套主题，可跟随系统深浅色自动切换；液态玻璃效果（iOS 26+）
- 自动检查更新：从 GitHub Releases 发现新版本并下载 IPA，再交给签名工具安装（iOS 不允许自签 App 自行替换安装）；GitHub 连不上时自动换备用线路（自建镜像、jsDelivr）
- 粘贴算式：从别处复制「128+56×3」，点剪贴板按钮直接算
- 手机横屏变科学计算器；支持 iPad
- 长辈模式（大字、大按键）、朗读按键和结果；支持旁白
- 自定义主题：自选颜色或用照片做背景
- 按键震动、按键音；iCloud 同步历史（需签名时开启 iCloud 能力）

**首页工具**
- 标准、科学、草稿本（逐行计算、变量、合计）、扫描求和（拍照识别小票数字）
- 分数、货币（在线汇率）、单位转换、进制、亲戚称呼、万能公式、大写金额
- BMI、房贷（商贷/公积金/组合贷、提前还款）、个税（五险一金比例、年终奖）、理财、小费
- 日期（法定节假日与调休、农历、倒数日）、时间计算（时长加减、时区）、AA 分账、折扣叠加、尺码对照、随机抽签

- 记账小本（分类图表、导出表格）、存款利息、油耗电费（含阶梯电价）、单价比较、退休年龄、年龄生日（生肖、农历生日）、时光流年（今年过了多少、离放假几天）
- 首页可收藏工具、显示最近使用，支持中文和拼音搜索
- 房贷和理财图表；历史记录、还款明细、账单可导出表格，AA 分账可生成图片

**系统集成**
- 桌面 / 锁屏小组件：最近结果（中号带草稿本、扫描求和、汇率入口）、时光流年、本月支出（可直接记一笔）、倒数日
- 控制中心按钮（iOS 18+）：打开计算器、扫描求和
- 快捷指令 / Siri：「用荷凌计算器扫描求和」等
- 链接：`helingcalc://calc`、`helingcalc://tool/<工具名>`（如 `tool/scratch`）

## 下载
到 [Releases](https://github.com/qqheling/Calculator/releases/latest) 下载 `Calculator-unsigned.ipa`，用自己的证书签名后安装（见下方「签名须知」）。

每次推送到 `main` 都会自动编译，最新构建也可以在 Actions → **Build IPA** → Artifacts 里下载。打 `v*` 标签会自动发布 Release。

## 自己编译
不需要 Mac：fork 本仓库后，GitHub Actions 会用 macOS runner 自动编译。在 Mac 上可以：
```sh
brew install xcodegen
swift scripts/flatten-icon.swift assets/AppIcon-source.png Calculator/Assets.xcassets/AppIcon.appiconset/icon.png
xcodegen generate
open Calculator.xcodeproj
```

## 签名须知
IPA 里有两个需要签名的部分：
| 部分 | Bundle ID（可整体换前缀） |
|---|---|
| App | `com.cjh.calculator` |
| 小组件扩展 | `com.cjh.calculator.widget` |

- 小组件显示「最近结果」需要两者都开启 **App Group** `group.com.cjh.calculator`；没开也能用，只是显示默认内容
- iCloud 同步历史需要 App 开启 **iCloud（Key-Value 存储）**

## 结构
- `Calculator/`：App 源码（`Tools/` 下是首页各工具）
- `Calculator/Logic/`：不依赖界面的计算逻辑；`Tests/`：对应的测试，CI 每次编译前运行
- `release-notes.md`：Release 说明，App 里的更新弹窗显示「本次更新」一节；`scripts/make-mirror.py` 生成 jsDelivr 备用线路
- `server/`：自建镜像服务器的同步脚本、systemd 定时器和 nginx 配置
- `Widget/`：小组件和控制中心按钮
- `Shared/`：App 与小组件共用（数据桥、快捷指令 Intent）
- `project.yml`：XcodeGen 配置（CI 里生成 `.xcodeproj`）
- `assets/AppIcon-source.png`：App 图标原图；`scripts/flatten-icon.swift` 压平透明通道
- `design/icons/`：图标设计稿
- 节假日数据来自开源项目 [NateScarlet/holiday-cn](https://github.com/NateScarlet/holiday-cn)，汇率来自 [ExchangeRate-API](https://www.exchangerate-api.com)

## 开源协议
[MIT](LICENSE)。App 图标与 `design/icons/` 中的图标设计同样按 MIT 协议提供。
