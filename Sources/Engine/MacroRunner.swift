import Foundation
import Combine
import CoreGraphics
import UIKit

/// Trạng thái trực quan cho mỗi hiệu ứng chạm phát ra khi Macro chạy.
struct RippleFeedback: Identifiable {
    let id = UUID()
    let point: CGPoint
    let endPoint: CGPoint?
    let action: MacroActionType
    let createdAt: Date = Date()
}

/// Bộ máy thực thi kịch bản Macro bất đồng bộ, độ chính xác cao và an toàn.
@MainActor
final class MacroRunner: ObservableObject {
    enum RunState: String {
        case idle = "Sẵn sàng"
        case countdown = "Đếm ngược"
        case running = "Đang chạy"
        case paused = "Tạm dừng"
    }

    @Published var state: RunState = .idle
    @Published var countdownRemaining: Int = 0
    @Published var currentCycle: Int = 0
    @Published var totalActionsExecuted: Int = 0
    @Published var activeStepID: UUID?
    @Published var elapsedSeconds: TimeInterval = 0
    @Published var currentCPS: Double = 0
    @Published var statusMessage: String = "Sẵn sàng chạy Macro"
    @Published var ripples: [RippleFeedback] = []

    private var runTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private var startTimestamp: Date?
    private var pausedAccumulated: TimeInterval = 0
    private var lastPauseTimestamp: Date?
    private var actionTimestamps: [Date] = []

    var isRunningOrPaused: Bool {
        state == .running || state == .paused || state == .countdown
    }

    func start(
        profile: MacroProfile,
        viewportSize: CGSize,
        executor: @escaping (MacroStep, CGPoint, CGPoint, MacroSettings) async -> Void
    ) {
        stop()

        let activeSteps = profile.steps.filter(\.isEnabled)
        guard !activeSteps.isEmpty else {
            statusMessage = "Không có bước nào đang bật để chạy."
            return
        }

        if profile.settings.keepScreenAwake {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        if profile.settings.enableHaptics {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }

        currentCycle = 0
        totalActionsExecuted = 0
        elapsedSeconds = 0
        currentCPS = 0
        pausedAccumulated = 0
        lastPauseTimestamp = nil
        actionTimestamps.removeAll()

        runTask = Task { [weak self] in
            guard let self else { return }

            // 1. Đếm ngược khởi động
            if profile.settings.startDelaySeconds > 0 {
                self.state = .countdown
                for remaining in stride(from: profile.settings.startDelaySeconds, through: 1, by: -1) {
                    if Task.isCancelled { self.finish(reason: "Đã hủy khi đếm ngược"); return }
                    self.countdownRemaining = remaining
                    self.statusMessage = "Bắt đầu sau \(remaining) giây..."
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }

            if Task.isCancelled { self.finish(reason: "Đã dừng"); return }

            self.state = .running
            self.startTimestamp = Date()
            self.statusMessage = "Đang thực thi \"\(profile.name)\""
            self.startElapsedTimer()

            var cycle = 0
            while !Task.isCancelled {
                cycle += 1
                self.currentCycle = cycle

                if profile.settings.stopMode == .cycles && cycle > profile.settings.maxCycles {
                    self.finish(reason: "Hoàn tất \(profile.settings.maxCycles) vòng lặp")
                    return
                }

                for step in activeSteps {
                    if Task.isCancelled { self.finish(reason: "Đã dừng thủ công"); return }

                    // Chờ nếu người dùng tạm dừng
                    while self.state == .paused && !Task.isCancelled {
                        try? await Task.sleep(nanoseconds: 100_000_000)
                    }
                    if Task.isCancelled { self.finish(reason: "Đã dừng thủ công"); return }

                    // Kiểm tra giới hạn thời gian
                    if profile.settings.stopMode == .duration,
                       self.elapsedSeconds >= Double(profile.settings.maxDurationSeconds) {
                        self.finish(reason: "Đã hết thời gian (\(profile.settings.maxDurationSeconds)s)")
                        return
                    }

                    let repeats = max(1, step.repeatCount)
                    for _ in 0..<repeats {
                        if Task.isCancelled { self.finish(reason: "Đã dừng thủ công"); return }
                        self.activeStepID = step.id

                        let startPt = self.applyJitter(
                            to: step.point.toPoint(in: viewportSize),
                            radiusPx: profile.settings.randomPositionRadiusPx,
                            in: viewportSize
                        )
                        let endPt = self.applyJitter(
                            to: step.endPoint.toPoint(in: viewportSize),
                            radiusPx: profile.settings.randomPositionRadiusPx,
                            in: viewportSize
                        )

                        if step.action.needsTargetPoint {
                            self.emitRipple(point: startPt, endPoint: step.action == .swipe ? endPt : nil, action: step.action)
                        }

                        await executor(step, startPt, endPt, profile.settings)

                        self.recordActionExecuted()

                        // Tính độ trễ sau bước + jitter ngẫu nhiên
                        let baseInterval = max(20, step.intervalMs)
                        let jitter = step.customJitterMs ?? profile.settings.randomIntervalJitterMs
                        let offset = jitter > 0 ? Int.random(in: -jitter...jitter) : 0
                        let effectiveMs = max(20, baseInterval + offset)

                        try? await Task.sleep(nanoseconds: UInt64(effectiveMs) * 1_000_000)
                    }
                }
            }

            self.finish(reason: "Đã dừng")
        }
    }

    func togglePause() {
        switch state {
        case .running:
            state = .paused
            lastPauseTimestamp = Date()
            statusMessage = "Đang tạm dừng"
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .paused:
            if let lastPause = lastPauseTimestamp {
                pausedAccumulated += Date().timeIntervalSince(lastPause)
                lastPauseTimestamp = nil
            }
            state = .running
            statusMessage = "Tiếp tục chạy Macro"
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        default:
            break
        }
    }

    func stop() {
        runTask?.cancel()
        runTask = nil
        timerTask?.cancel()
        timerTask = nil
        activeStepID = nil
        countdownRemaining = 0
        state = .idle
        UIApplication.shared.isIdleTimerDisabled = false
        statusMessage = "Đã dừng"
    }

    private func finish(reason: String) {
        timerTask?.cancel()
        timerTask = nil
        runTask = nil
        activeStepID = nil
        countdownRemaining = 0
        state = .idle
        UIApplication.shared.isIdleTimerDisabled = false
        statusMessage = reason
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func startElapsedTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard let self else { return }
                if self.state == .running, let start = self.startTimestamp {
                    self.elapsedSeconds = max(0, Date().timeIntervalSince(start) - self.pausedAccumulated)
                    let cutoff = Date().addingTimeInterval(-2.0)
                    self.actionTimestamps.removeAll { $0 < cutoff }
                    self.currentCPS = Double(self.actionTimestamps.count) / 2.0
                }
            }
        }
    }

    private func recordActionExecuted() {
        totalActionsExecuted += 1
        actionTimestamps.append(Date())
    }

    private func applyJitter(to point: CGPoint, radiusPx: Int, in size: CGSize) -> CGPoint {
        guard radiusPx > 0 else { return point }
        let dx = Double.random(in: -Double(radiusPx)...Double(radiusPx))
        let dy = Double.random(in: -Double(radiusPx)...Double(radiusPx))
        return CGPoint(
            x: min(max(Double(point.x) + dx, 4), max(4, Double(size.width) - 4)),
            y: min(max(Double(point.y) + dy, 4), max(4, Double(size.height) - 4))
        )
    }

    private func emitRipple(point: CGPoint, endPoint: CGPoint?, action: MacroActionType) {
        let ripple = RippleFeedback(point: point, endPoint: endPoint, action: action)
        ripples.append(ripple)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 450_000_000)
            self?.ripples.removeAll { $0.id == ripple.id }
        }
    }
}
