import Foundation
import CoreGraphics

/// Các loại thao tác hỗ trợ trong một bước Macro.
enum MacroActionType: String, Codable, CaseIterable, Identifiable {
    case tap = "tap"
    case doubleTap = "double_tap"
    case longPress = "long_press"
    case swipe = "swipe"
    case scroll = "scroll"
    case wait = "wait"
    case refresh = "refresh"
    case cssClick = "css_click"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .tap: return "Chạm đơn"
        case .doubleTap: return "Chạm đôi"
        case .longPress: return "Giữ lâu"
        case .swipe: return "Vuốt"
        case .scroll: return "Cuộn trang"
        case .wait: return "Chờ"
        case .refresh: return "Tải lại trang"
        case .cssClick: return "Chạm phần tử Web"
        }
    }

    var systemImage: String {
        switch self {
        case .tap: return "hand.tap.fill"
        case .doubleTap: return "hand.tap"
        case .longPress: return "timer"
        case .swipe: return "hand.draw.fill"
        case .scroll: return "arrow.up.arrow.down"
        case .wait: return "hourglass"
        case .refresh: return "arrow.clockwise"
        case .cssClick: return "curlybraces"
        }
    }

    var needsTargetPoint: Bool {
        switch self {
        case .tap, .doubleTap, .longPress, .swipe:
            return true
        case .scroll, .wait, .refresh, .cssClick:
            return false
        }
    }
}

/// Chế độ dừng vòng lặp.
enum MacroStopMode: String, Codable, CaseIterable, Identifiable {
    case infinite = "infinite"
    case cycles = "cycles"
    case duration = "duration"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .infinite: return "Chạy vô hạn"
        case .cycles: return "Theo số vòng"
        case .duration: return "Theo thời gian"
        }
    }
}

/// Tọa độ chuẩn hóa theo tỷ lệ màn hình (0.0 -> 1.0) để tương thích nhiều đời iPhone.
struct NormalizedPoint: Codable, Equatable {
    var x: Double
    var y: Double

    static let center = NormalizedPoint(x: 0.5, y: 0.5)

    func clamped() -> NormalizedPoint {
        NormalizedPoint(
            x: min(max(x, 0.02), 0.98),
            y: min(max(y, 0.02), 0.98)
        )
    }

    func toPoint(in size: CGSize) -> CGPoint {
        CGPoint(x: x * Double(size.width), y: y * Double(size.height))
    }

    static func from(_ point: CGPoint, in size: CGSize) -> NormalizedPoint {
        guard size.width > 0, size.height > 0 else { return .center }
        return NormalizedPoint(
            x: Double(point.x / size.width),
            y: Double(point.y / size.height)
        ).clamped()
    }
}

/// Một bước hành động đơn lẻ trong kịch bản Macro.
struct MacroStep: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var label: String
    var action: MacroActionType
    var isEnabled: Bool = true

    /// Tọa độ bắt đầu (chuẩn hóa 0..1 theo vùng hiển thị).
    var point: NormalizedPoint = NormalizedPoint(x: 0.5, y: 0.5)
    /// Tọa độ kết thúc (dành cho thao tác Vuốt).
    var endPoint: NormalizedPoint = NormalizedPoint(x: 0.5, y: 0.25)

    /// Thời gian chờ sau bước này (ms).
    var intervalMs: Int = 500
    /// Thời lượng nhấn giữ hoặc vuốt (ms).
    var durationMs: Int = 120
    /// Khoảng cách cuộn trang (px, số dương cuộn xuống, âm cuộn lên).
    var scrollDeltaY: Int = 420
    /// CSS selector dành cho thao tác `cssClick` trong trình duyệt Web tích hợp.
    var cssSelector: String = ""
    /// Số lần lặp lại riêng cho bước này trước khi sang bước tiếp theo.
    var repeatCount: Int = 1

    /// Ghi đè độ ngẫu nhiên thời gian (tùy chọn). nil = dùng cấu hình chung.
    var customJitterMs: Int? = nil
}

/// Thiết lập chạy Macro (cơ bản & nâng cao).
struct MacroSettings: Codable, Equatable {
    var stopMode: MacroStopMode = .infinite
    var maxCycles: Int = 10
    var maxDurationSeconds: Int = 60
    var startDelaySeconds: Int = 2

    /// Độ lệch ngẫu nhiên thời gian chờ (± ms) để nhịp thao tác tự nhiên hơn.
    var randomIntervalJitterMs: Int = 0
    /// Độ lệch ngẫu nhiên vị trí chạm (± px).
    var randomPositionRadiusPx: Int = 0

    /// Tự động ẩn bảng điều khiển mini khi chạy.
    var autoCollapseToolbar: Bool = false
    /// Phản hồi rung nhẹ khi chạy/dừng.
    var enableHaptics: Bool = true
    /// Tự động cuộn mượt khi chạy chế độ trình duyệt.
    var smoothScroll: Bool = true
    /// Giữ màn hình không tự khóa trong lúc chạy Macro.
    var keepScreenAwake: Bool = true
}

/// Hồ sơ Macro đầy đủ có thể lưu, nhân bản, xuất/nhập JSON.
struct MacroProfile: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var note: String = ""
    var targetURL: String = "https://example.com"
    var steps: [MacroStep]
    var settings: MacroSettings = MacroSettings()
    var updatedAt: Date = Date()

    /// Khởi tạo bộ mẫu sẵn khi người dùng mới mở ứng dụng.
    static let defaultPresets: [MacroProfile] = [
        MacroProfile(
            name: "Chạm đơn cơ bản",
            note: "Tự động chạm liên tục 1 điểm ở giữa màn hình.",
            targetURL: "https://clickspeedtest.com",
            steps: [
                MacroStep(
                    label: "Điểm 1",
                    action: .tap,
                    point: NormalizedPoint(x: 0.5, y: 0.52),
                    intervalMs: 250,
                    durationMs: 40
                )
            ],
            settings: MacroSettings(
                stopMode: .cycles,
                maxCycles: 40,
                startDelaySeconds: 2,
                randomIntervalJitterMs: 25,
                randomPositionRadiusPx: 4
            )
        ),
        MacroProfile(
            name: "Combo đa điểm (3 điểm)",
            note: "Lần lượt chạm 3 mục tiêu kèm độ lệch tự nhiên.",
            targetURL: "https://example.com",
            steps: [
                MacroStep(
                    label: "Mục tiêu 1",
                    action: .tap,
                    point: NormalizedPoint(x: 0.28, y: 0.38),
                    intervalMs: 400
                ),
                MacroStep(
                    label: "Mục tiêu 2",
                    action: .doubleTap,
                    point: NormalizedPoint(x: 0.72, y: 0.38),
                    intervalMs: 500
                ),
                MacroStep(
                    label: "Xác nhận",
                    action: .longPress,
                    point: NormalizedPoint(x: 0.5, y: 0.72),
                    intervalMs: 800,
                    durationMs: 450
                )
            ],
            settings: MacroSettings(
                stopMode: .cycles,
                maxCycles: 10,
                randomIntervalJitterMs: 40,
                randomPositionRadiusPx: 6
            )
        ),
        MacroProfile(
            name: "Tự động cuộn đọc báo/truyện",
            note: "Cuộn xuống mượt theo chu kỳ rồi tạm dừng đọc.",
            targetURL: "https://vi.wikipedia.org/wiki/Trang_Chính",
            steps: [
                MacroStep(
                    label: "Cuộn xuống",
                    action: .scroll,
                    intervalMs: 2200,
                    scrollDeltaY: 460
                ),
                MacroStep(
                    label: "Nghỉ đọc",
                    action: .wait,
                    intervalMs: 1200
                )
            ],
            settings: MacroSettings(
                stopMode: .duration,
                maxDurationSeconds: 180,
                randomIntervalJitterMs: 250,
                smoothScroll: true
            )
        ),
        MacroProfile(
            name: "Tự động làm mới trang Web",
            note: "Tải lại trang theo chu kỳ và nhấn phần tử CSS nếu cần.",
            targetURL: "https://example.com",
            steps: [
                MacroStep(
                    label: "Tải lại",
                    action: .refresh,
                    intervalMs: 5000
                ),
                MacroStep(
                    label: "Chờ ổn định",
                    action: .wait,
                    intervalMs: 1000
                ),
                MacroStep(
                    label: "Kiểm tra nút (tùy chọn)",
                    action: .cssClick,
                    isEnabled: false,
                    intervalMs: 800,
                    cssSelector: "button.buy-now, a.primary"
                )
            ],
            settings: MacroSettings(
                stopMode: .cycles,
                maxCycles: 20,
                randomIntervalJitterMs: 400
            )
        )
    ]
}

/// Dữ liệu gói JSON dùng khi chia sẻ hoặc sao lưu toàn bộ Macro.
struct MacroExportBundle: Codable {
    var schemaVersion: Int = 1
    var exportedAt: Date = Date()
    var profiles: [MacroProfile]
}
