import SwiftUI

/// Màn hình chỉnh sửa đầy đủ các thông số cơ bản và nâng cao của một kịch bản Macro.
struct MacroEditorView: View {
    @Binding var profile: MacroProfile
    var onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin kịch bản") {
                    TextField("Tên Macro", text: $profile.name)
                    TextField("Ghi chú", text: $profile.note)
                    TextField("URL mục tiêu", text: $profile.targetURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("Điều kiện dừng & Nhịp chạy") {
                    Picker("Chế độ dừng", selection: $profile.settings.stopMode) {
                        ForEach(MacroStopMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }

                    if profile.settings.stopMode == .cycles {
                        Stepper("Số vòng lặp: \(profile.settings.maxCycles)", value: $profile.settings.maxCycles, in: 1...10000)
                    } else if profile.settings.stopMode == .duration {
                        Stepper("Thời gian tối đa: \(profile.settings.maxDurationSeconds)s", value: $profile.settings.maxDurationSeconds, in: 5...7200, step: 5)
                    }

                    Stepper("Đếm ngược bắt đầu: \(profile.settings.startDelaySeconds)s", value: $profile.settings.startDelaySeconds, in: 0...15)
                }

                Section("Cài đặt nâng cao") {
                    VStack(alignment: .leading) {
                        Text("Độ lệch thời gian ngẫu nhiên: ±\(profile.settings.randomIntervalJitterMs) ms")
                            .font(.subheadline)
                        Slider(
                            value: Binding(
                                get: { Double(profile.settings.randomIntervalJitterMs) },
                                set: { profile.settings.randomIntervalJitterMs = Int($0) }
                            ),
                            in: 0...1000,
                            step: 10
                        )
                    }

                    VStack(alignment: .leading) {
                        Text("Độ lệch vị trí ngẫu nhiên: ±\(profile.settings.randomPositionRadiusPx) px")
                            .font(.subheadline)
                        Slider(
                            value: Binding(
                                get: { Double(profile.settings.randomPositionRadiusPx) },
                                set: { profile.settings.randomPositionRadiusPx = Int($0) }
                            ),
                            in: 0...30,
                            step: 1
                        )
                    }

                    Toggle("Cuộn mượt trong trình duyệt", isOn: $profile.settings.smoothScroll)
                    Toggle("Phản hồi rung (Haptics)", isOn: $profile.settings.enableHaptics)
                    Toggle("Giữ màn hình luôn sáng khi chạy", isOn: $profile.settings.keepScreenAwake)
                }

                Section {
                    ForEach($profile.steps) { $step in
                        NavigationLink {
                            StepDetailView(step: $step)
                        } label: {
                            HStack {
                                Toggle("", isOn: $step.isEnabled)
                                    .labelsHidden()
                                Image(systemName: step.action.systemImage)
                                    .foregroundStyle(step.isEnabled ? Color.accentColor : Color.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(step.label)
                                        .font(.headline)
                                    Text("\(step.action.displayName) • Chờ \(step.intervalMs)ms • Lặp ×\(step.repeatCount)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { indices in
                        profile.steps.remove(atOffsets: indices)
                    }
                    .onMove { from, to in
                        profile.steps.move(fromOffsets: from, toOffset: to)
                    }

                    Button {
                        let idx = profile.steps.count + 1
                        profile.steps.append(
                            MacroStep(label: "Bước \(idx)", action: .tap, intervalMs: 350)
                        )
                    } label: {
                        Label("Thêm bước mới", systemImage: "plus.circle.fill")
                    }
                } header: {
                    HStack {
                        Text("Danh sách bước (\(profile.steps.count))")
                        Spacer()
                        EditButton()
                    }
                }
            }
            .navigationTitle("Cấu hình Macro")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        onSave()
                        dismiss()
                    }
                }
            }
        }
    }
}

/// Chi tiết cấu hình cho từng bước hành động trong Macro.
struct StepDetailView: View {
    @Binding var step: MacroStep

    var body: some View {
        Form {
            Section("Cơ bản") {
                TextField("Tên bước", text: $step.label)
                Picker("Loại thao tác", selection: $step.action) {
                    ForEach(MacroActionType.allCases) { type in
                        Label(type.displayName, systemImage: type.systemImage).tag(type)
                    }
                }
                Toggle("Kích hoạt bước này", isOn: $step.isEnabled)
            }

            Section("Thời gian & Lặp lại") {
                Stepper("Chờ sau bước: \(step.intervalMs) ms", value: $step.intervalMs, in: 20...60000, step: 50)
                if step.action == .tap || step.action == .longPress || step.action == .swipe {
                    Stepper("Thời lượng giữ/vuốt: \(step.durationMs) ms", value: $step.durationMs, in: 20...5000, step: 20)
                }
                Stepper("Lặp riêng bước này: ×\(step.repeatCount)", value: $step.repeatCount, in: 1...100)
            }

            if step.action == .scroll {
                Section("Tùy chọn cuộn") {
                    Stepper("Khoảng cách cuộn Y: \(step.scrollDeltaY) px", value: $step.scrollDeltaY, in: -2000...2000, step: 40)
                }
            }

            if step.action == .cssClick {
                Section("Chọn phần tử Web (CSS Selector)") {
                    TextField("Ví dụ: button.submit, #claim-btn", text: $step.cssSelector)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("Chỉ hoạt động với trang Web mở trong trình duyệt tích hợp của TapFlow Macro.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if step.action.needsTargetPoint {
                Section("Tọa độ chuẩn hóa (0.0 → 1.0)") {
                    HStack {
                        Text("Bắt đầu X: \(String(format: "%.2f", step.point.x))")
                        Slider(value: $step.point.x, in: 0.02...0.98)
                    }
                    HStack {
                        Text("Bắt đầu Y: \(String(format: "%.2f", step.point.y))")
                        Slider(value: $step.point.y, in: 0.02...0.98)
                    }
                    if step.action == .swipe {
                        HStack {
                            Text("Kết thúc X: \(String(format: "%.2f", step.endPoint.x))")
                            Slider(value: $step.endPoint.x, in: 0.02...0.98)
                        }
                        HStack {
                            Text("Kết thúc Y: \(String(format: "%.2f", step.endPoint.y))")
                            Slider(value: $step.endPoint.y, in: 0.02...0.98)
                        }
                    }
                }
            }
        }
        .navigationTitle(step.label)
    }
}
