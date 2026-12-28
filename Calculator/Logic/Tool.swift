import Foundation

enum Tool: String, CaseIterable, Identifiable, Hashable {
    case standard, scientific, scratch, scan, fraction
    case currency, unit, base
    case relative, formula, chineseAmount
    case bmi, mortgage, tax
    case invest, tip, date
    case time, aa, discount
    case size, random
    case ledger, deposit, energy
    case unitPrice, retire, birthday
    case timeFlow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "标准"
        case .scientific: return "科学"
        case .scratch: return "草稿本"
        case .scan: return "扫描求和"
        case .fraction: return "分数"
        case .currency: return "货币"
        case .unit: return "单位转换"
        case .base: return "进制"
        case .relative: return "亲戚称呼"
        case .formula: return "万能公式"
        case .chineseAmount: return "大写金额"
        case .bmi: return "BMI"
        case .mortgage: return "房贷"
        case .tax: return "个税"
        case .invest: return "理财"
        case .tip: return "小费"
        case .date: return "日期"
        case .time: return "时间计算"
        case .aa: return "AA 分账"
        case .discount: return "折扣叠加"
        case .size: return "尺码对照"
        case .random: return "随机抽签"
        case .ledger: return "记账小本"
        case .deposit: return "存款利息"
        case .energy: return "油耗电费"
        case .unitPrice: return "单价比较"
        case .retire: return "退休年龄"
        case .birthday: return "年龄生日"
        case .timeFlow: return "时光流年"
        }
    }

    /// SF Symbol 名；nil 时用文字图标
    var symbol: String? {
        switch self {
        case .standard: return "plus.forwardslash.minus"
        case .scientific: return "sum"
        case .scratch: return "note.text"
        case .scan: return "doc.viewfinder"
        case .fraction: return "divide.circle"
        case .currency: return "dollarsign.circle"
        case .unit: return "ruler"
        case .base: return nil
        case .relative: return "person.2"
        case .formula: return "function"
        case .chineseAmount: return nil
        case .bmi: return "speedometer"
        case .mortgage: return "house"
        case .tax: return "doc.text"
        case .invest: return "chart.line.uptrend.xyaxis"
        case .tip: return "creditcard"
        case .date: return "calendar"
        case .time: return "clock"
        case .aa: return "person.3"
        case .discount: return "tag"
        case .size: return "tshirt"
        case .random: return "dice"
        case .ledger: return "book.closed"
        case .deposit: return "banknote"
        case .energy: return "fuelpump"
        case .unitPrice: return "cart"
        case .retire: return "figure.walk"
        case .birthday: return "gift"
        case .timeFlow: return "hourglass"
        }
    }

    var textIcon: String {
        switch self {
        case .base: return "01\n10"
        case .chineseAmount: return "壹"
        default: return ""
        }
    }

    /// 搜索时除了名字还能匹配的词
    var keywords: [String] {
        switch self {
        case .standard: return ["计算器", "加减乘除"]
        case .scientific: return ["函数", "三角", "对数", "sin", "根号", "次方"]
        case .scratch: return ["笔记", "逐行", "变量"]
        case .scan: return ["拍照", "小票", "识别", "OCR"]
        case .fraction: return ["约分", "通分"]
        case .currency: return ["汇率", "外币", "美元", "日元"]
        case .unit: return ["长度", "重量", "面积", "体积", "温度", "换算"]
        case .base: return ["二进制", "十六进制", "八进制", "hex"]
        case .relative: return ["称谓", "辈分", "亲属"]
        case .formula: return ["数学", "物理", "面积", "体积"]
        case .chineseAmount: return ["人民币", "发票", "报销"]
        case .bmi: return ["体重", "身高", "肥胖", "健康"]
        case .mortgage: return ["贷款", "月供", "公积金", "提前还款", "按揭"]
        case .tax: return ["工资", "税", "五险一金", "年终奖", "到手"]
        case .invest: return ["复利", "定投", "收益"]
        case .tip: return ["服务费"]
        case .date: return ["天数", "工作日", "节假日", "农历", "倒数日", "纪念日"]
        case .time: return ["时长", "时区", "小时"]
        case .aa: return ["聚餐", "分摊", "平摊"]
        case .discount: return ["满减", "优惠", "打折"]
        case .size: return ["衣服", "鞋码", "裤子"]
        case .random: return ["骰子", "硬币", "随机数"]
        case .ledger: return ["支出", "收入", "花销", "账本"]
        case .deposit: return ["定期", "活期", "银行", "利率"]
        case .energy: return ["加油", "电价", "阶梯", "电车", "充电"]
        case .unitPrice: return ["超市", "划算", "哪个便宜", "比价"]
        case .retire: return ["延迟退休", "养老"]
        case .birthday: return ["生肖", "星座", "属相", "周岁", "农历"]
        case .timeFlow: return ["进度", "今年", "放假", "周末", "假期", "倒计时"]
        }
    }

    /// 按名字、关键词、拼音或拼音首字母匹配
    func matches(_ query: String) -> Bool {
        let q = query.lowercased().filter { !$0.isWhitespace }
        guard !q.isEmpty else { return true }
        if ([title] + keywords).contains(where: { $0.lowercased().filter { !$0.isWhitespace }.contains(q) }) { return true }
        let syllables = Self.pinyin(title)
        return syllables.joined().contains(q) || syllables.compactMap(\.first).map(String.init).joined().contains(q)
    }

    private static func pinyin(_ s: String) -> [String] {
        let latin = s.applyingTransform(.toLatin, reverse: false)?
            .applyingTransform(.stripDiacritics, reverse: false) ?? s
        return latin.lowercased().split(separator: " ").map(String.init)
    }
}
