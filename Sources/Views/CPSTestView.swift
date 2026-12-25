import SwiftUI
import UIKit

/// Màn hình kiểm tra tốc độ chạm (CPS Test) và đo độ đều nhịp bấm.
struct CPSTestView: View {
    @State private var durationOption: Int = 5
    @State private var tapCount: Int = 0
    @State private var timeRemaining: Double = 5
    @State private var isRunning: Bool = false
    @State private var isFinished: Bool = false
    @State private var bestCPS: Double = UserDefaults.standard.double(forKey: "tapflow_best_cps")
    @State private var timer: Timer?

    private let durations = [1, 5, 10, 30]

    private var currentCPS: Double {
        let elapsed = max(0.1, Double(durationOption) - timeRemaining)
        return isRunning || isFinished ? Double(tapCount) / (isFinished ? Double(durationOption) : elapsed) : 0
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Picker("Thời gian đo", selection: $durationOption) {
                    ForEach(durations, id: \.self) { sec in
                        Text("\(sec)s").tag(sec)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(isRunning)
                .onChange(of: durationOption) { _, newValue in
                    resetTest(newDuration: newValue)
                }

                HStack(spacing: 16) {
                    metricCard(title: "Số lần chạm", value: "\(tapCount)")
                    metricCard(title: "Tốc độ", value: String(format: "%.2f CPS", currentCPS))
                    metricCard(title: "Kỷ lục", value: String(format: "%.2f", bestCPS))
                }

                Button {
                    handleTap()
                } label: {
                    VStack(spacing: 10) {
                        Image(systemName: isRunning ? "hand.tap.fill" : (isFinished ? "flag.checkered" : "play.circle.fill"))
                            .font(.system(size: 48))
                        Text(isRunning ? "Chạm liên tục!" : (isFinished ? "Hoàn tất • Chạm để reset" : "Chạm vào đây để bắt đầu"))
                            .font(.title3.bold())
                        Text(String(format: "Còn lại: %.1f giây", max(0, timeRemaining)))
                            .font(.subheadline.monospacedDigit())
                            .opacity(0.85)
                    }
                    .frame(maxWidth: .infinity, maxHeight: 320)
                    .background(isRunning ? Color.accentColor : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
                    .foregroundStyle(isRunning ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)

                if isRunning || isFinished {
                    Button(role: .destructive) {
                        resetTest(newDuration: durationOption)
                    } label: {
                        Label("Đặt lại", systemImage: "arrow.counterclockwise")
                    }
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Kiểm tra CPS")
            .onDisappear {
                timer?.invalidate()
            }
        }
    }

    private func metricCard(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func handleTap() {
        if isFinished {
            resetTest(newDuration: durationOption)
            return
        }

        if !isRunning {
            isRunning = true
            timeRemaining = Double(durationOption)
            let start = Date()
            timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { t in
                let elapsed = Date().timeIntervalSince(start)
                let rem = Double(durationOption) - elapsed
                if rem <= 0 {
                    t.invalidate()
                    timeRemaining = 0
                    isRunning = false
                    isFinished = true
                    let finalCPS = Double(tapCount) / Double(durationOption)
                    if finalCPS > bestCPS {
                        bestCPS = finalCPS
                        UserDefaults.standard.set(bestCPS, forKey: "tapflow_best_cps")
                    }
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                } else {
                    timeRemaining = rem
                }
            }
        }

        tapCount += 1
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func resetTest(newDuration: Int) {
        timer?.invalidate()
        timer = nil
        tapCount = 0
        timeRemaining = Double(newDuration)
        isRunning = false
        isFinished = false
    }
}
