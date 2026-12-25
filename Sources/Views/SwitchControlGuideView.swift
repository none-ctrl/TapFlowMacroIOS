import SwiftUI

/// Hướng dẫn chuyển kịch bản Macro thành công thức Điều khiển công tắc (Switch Control) gốc của iOS.
/// Đây là cách DUY NHẤT hợp lệ 100% của Apple để chạm lặp lại bên ngoài ứng dụng mà không jailbreak.
struct SwitchControlGuideView: View {
    @EnvironmentObject private var store: MacroStore

    private var activeSteps: [MacroStep] {
        (store.selectedProfile?.steps ?? []).filter { $0.isEnabled && $0.action.needsTargetPoint }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Tự động chạm trên mọi app/game mà không bị Apple chặn", systemImage: "checkmark.shield.fill")
                            .font(.headline)
                            .foregroundStyle(.green)
                        Text("Vì cơ chế bảo mật sandbox của iOS, không ứng dụng bên thứ ba nào (không jailbreak) được phép chạm vào ứng dụng khác. Do đó, dùng tính năng trợ năng Switch Control có sẵn của Apple là cách chính thức và an toàn nhất.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("Thiết lập Switch Control trên iPhone") {
                    guideRow(step: 1, title: "Mở Trợ năng", detail: "Cài đặt → Trợ năng → Điều khiển công tắc (Switch Control).")
                    guideRow(step: 2, title: "Tạo Công thức (Recipe)", detail: "Chọn Công thức → Tạo công thức mới → đặt tên theo Macro của bạn.")
                    guideRow(step: 3, title: "Gán công tắc Toàn màn hình", detail: "Chọn Gán một công tắc → Toàn màn hình → Cử chỉ tùy chỉnh (Custom Gesture).")
                    guideRow(step: 4, title: "Ghi lại nhịp chạm theo mẫu", detail: "Chạm đúng các vị trí và nhịp chờ hiển thị bên dưới rồi bấm Lưu.")
                    guideRow(step: 5, title: "Đặt Công thức khởi chạy", detail: "Quay lại mục Công thức → Khởi chạy công thức → chọn công thức vừa tạo.")
                    guideRow(step: 6, title: "Bật Phím tắt trợ năng (RẤT QUAN TRỌNG)", detail: "Cài đặt → Trợ năng → Phím tắt trợ năng → tick Điều khiển công tắc. Khi cần bật hoặc tắt khẩn cấp, bấm 3 lần nút nguồn (Side Button).")
                }

                Section("Ánh xạ điểm chạm từ Macro hiện tại") {
                    if activeSteps.isEmpty {
                        Text("Macro đang chọn chưa có bước chạm/vuốt nào. Hãy thêm điểm ở tab Trình duyệt.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(activeSteps.enumerated()), id: \.element.id) { idx, step in
                            HStack(spacing: 12) {
                                Text("\(idx + 1)")
                                    .font(.caption.bold())
                                    .frame(width: 24, height: 24)
                                    .background(Color.accentColor, in: Circle())
                                    .foregroundStyle(.white)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(step.label) • \(step.action.displayName)")
                                        .font(.subheadline.weight(.semibold))
                                    Text("Vị trí: X \(Int(step.point.x * 100))% • Y \(Int(step.point.y * 100))% • Chờ \(step.intervalMs)ms")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Lưu ý an toàn") {
                    Text("• Một số trò chơi trực tuyến có điều khoản cấm tự động hóa (macro/auto click). Dù dùng Switch Control gốc của iOS, bạn vẫn nên kiểm tra quy định của game/ứng dụng.\n• Không sử dụng tính năng này quá lâu khi máy nóng hoặc đang sạc nhanh để bảo vệ pin.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Công thức iOS")
        }
    }

    private func guideRow(step: Int, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(step)")
                .font(.caption.bold())
                .frame(width: 24, height: 24)
                .background(Color.accentColor.opacity(0.15), in: Circle())
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
