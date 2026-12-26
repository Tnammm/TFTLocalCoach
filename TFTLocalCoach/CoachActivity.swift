import ActivityKit
import Foundation

struct CoachActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let summary: String
        let advice: String
        let explanation: String?

        var text: String {
            [summary, advice, explanation].compactMap { $0 }.joined(separator: "\n")
        }

        static let waiting = Self(summary: "Đang theo dõi", advice: "Mở cửa hàng trong TFT.", explanation: nil)
        static let idle = Self(summary: "Chưa có dữ liệu trận", advice: "Bật cập nhật trực tiếp hoặc chọn một ảnh chụp TFT.", explanation: nil)
    }
}
