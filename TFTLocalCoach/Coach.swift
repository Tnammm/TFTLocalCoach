import Foundation

enum CoachRegion: String, CaseIterable, Identifiable, Codable {
    case gold, level, experience, shop

    var id: Self { self }

    var title: String {
        switch self {
        case .gold: "Vàng"
        case .level: "Cấp"
        case .experience: "XP"
        case .shop: "Tên tướng trong shop"
        }
    }
}

struct Calibration: Codable {
    let aspectRatio: Double
    var regions: [CoachRegion: CGRect] = [:]

    static let storageKey = "coachCalibration"

    var isReady: Bool {
        regions[.gold] != nil && regions[.level] != nil && regions[.shop] != nil
    }

    static func decode(_ data: Data) -> Self? {
        try? JSONDecoder().decode(Self.self, from: data)
    }
}

struct CoachPlan {
    static let championsKey = "coachChampions"
    static let targetLevelKey = "coachTargetLevel"
    static let reserveKey = "coachGoldReserve"
    static let aiExplanationsKey = "coachAIExplanations"
    static let defaultLevel = 6
    static let defaultReserve = 30

    let champions: String
    let targetLevel: Int
    let reserve: Int

    static func saved(in defaults: UserDefaults = .standard) -> Self {
        Self(
            champions: defaults.string(forKey: championsKey) ?? "",
            targetLevel: defaults.object(forKey: targetLevelKey) as? Int ?? defaultLevel,
            reserve: defaults.object(forKey: reserveKey) as? Int ?? defaultReserve
        )
    }
}

struct CoachReading {
    let gold: Int?
    let level: Int?
    let experienceNeeded: Int?
    let shop: [String]

    struct Advice: Sendable {
        let summary: String
        let detail: String
        let cue: String?

        var text: String { "\(summary)\n\(detail)" }
    }

    init(text: [CoachRegion: [String]]) {
        let goldValues = Set((text[.gold] ?? []).compactMap { Int($0.trimmingCharacters(in: .whitespaces)) })
        gold = goldValues.count == 1 ? goldValues.first.flatMap { (0...999).contains($0) ? $0 : nil } : nil
        let digits = Self.firstMatch(#"^\s*(?:(?:level|lv\.?|cấp)\s*)?([0-9]{1,2})\s*$"#, in: text[.level] ?? [])
        level = digits?.first.flatMap(Int.init).flatMap { (1...11).contains($0) ? $0 : nil }

        let xp = Self.firstMatch(#"\b([0-9]{1,3})\s*/\s*([0-9]{1,3})\b"#, in: text[.experience] ?? [])
        if let xp, xp.count == 2, let current = Int(xp[0]), let total = Int(xp[1]), total > current {
            experienceNeeded = total - current
        } else {
            experienceNeeded = nil
        }
        shop = text[.shop] ?? []
    }

    func recommendation(for plan: CoachPlan) -> Advice {
        let goldLabel = gold.map { String($0) } ?? "?"
        let levelLabel = level.map { String($0) } ?? "?"
        let summary = "\(goldLabel) vàng · Cấp \(levelLabel)"
        let shopNames = Set(shop.map(Self.normalized))
        let targets = plan.champions.split(whereSeparator: { $0 == "," || $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !Self.normalized($0).isEmpty }

        func result(_ text: String, cue: String? = nil) -> Advice {
            Advice(summary: summary, detail: text, cue: cue)
        }
        guard let gold, let level else {
            return result("Chưa đọc chắc vàng hoặc cấp. Kiểm tra vùng đọc.")
        }
        if let target = targets.first(where: { shopNames.contains(Self.normalized($0)) }), gold > 0 {
            return result("Ưu tiên \(target) nếu đủ tiền và vẫn cần tướng này. Kiểm tra giá trên thẻ.",
                          cue: "Có \(target) trong cửa hàng. Kiểm tra giá trước khi mua.")
        }
        guard !targets.isEmpty, !shopNames.subtracting([""]).isEmpty else {
            return result("Nhập tướng mục tiêu và kiểm tra vùng tên tướng trước khi quyết định roll.")
        }
        if level < plan.targetLevel {
            guard let experienceNeeded else {
                return result("Giữ vàng. Cần đọc XP hiện tại để tính chi phí lên cấp.")
            }
            let cost = ((experienceNeeded + 3) / 4) * 4
            if gold - cost >= plan.reserve {
                return result("Có thể lên cấp \(level + 1). Ước tính tốn \(cost) vàng, còn \(gold - cost).",
                              cue: "Có thể lên cấp \(level + 1).")
            }
            return result("Giữ vàng. Lên cấp ngay sẽ khiến vàng còn lại dưới mốc \(plan.reserve).", cue: "Giữ vàng.")
        }
        if level == plan.targetLevel && gold - 2 >= plan.reserve {
            guard shopNames.subtracting([""]).count >= 3 else {
                return result("Chưa đọc đủ tên trong shop để gợi ý roll. Kiểm tra vùng tên tướng.")
            }
            return result("Có thể roll một lần để tìm tướng mục tiêu. Sau đó còn \(gold - 2) vàng.",
                          cue: "Có thể roll một lần.")
        }
        return result("Giữ vàng theo kế hoạch roll cấp \(plan.targetLevel), chừa \(plan.reserve) vàng.", cue: "Giữ vàng.")
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "vi"))
            .filter { $0.isLetter }
    }

    private static func firstMatch(_ pattern: String, in lines: [String]) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
        let matches = Set(lines.compactMap { line -> [String]? in
            guard let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) else { return nil }
            return (1..<match.numberOfRanges).compactMap { index in
                Range(match.range(at: index), in: line).map { String(line[$0]) }
            }
        })
        return matches.count == 1 ? matches.first : nil
    }
}
