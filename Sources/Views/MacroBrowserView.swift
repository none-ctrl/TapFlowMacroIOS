import SwiftUI
import WebKit

/// WKWebView bọc trong UIViewRepresentable để nhúng trình duyệt Auto Click hợp lệ trên iOS.
struct EmbeddedMacroWebView: UIViewRepresentable {
    let urlString: String
    let useDesktopMode: Bool
    let engine: WebAutoClickEngine
    @Binding var currentURLText: String
    @Binding var pageTitle: String
    @Binding var isLoading: Bool
    let reloadToken: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        engine.webView = webView
        updateUserAgent(webView)
        loadURL(in: webView, raw: urlString)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        engine.webView = webView
        if context.coordinator.lastDesktopMode != useDesktopMode {
            context.coordinator.lastDesktopMode = useDesktopMode
            updateUserAgent(webView)
            webView.reload()
        }
        if context.coordinator.lastReloadToken != reloadToken {
            context.coordinator.lastReloadToken = reloadToken
            loadURL(in: webView, raw: urlString)
        }
    }

    private func updateUserAgent(_ webView: WKWebView) {
        if useDesktopMode {
            webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        } else {
            webView.customUserAgent = nil
        }
    }

    private func loadURL(in webView: WKWebView, raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let normalized = (trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://")) ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: normalized) else { return }
        webView.load(URLRequest(url: url))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: EmbeddedMacroWebView
        var lastDesktopMode: Bool = false
        var lastReloadToken: Int = 0

        init(_ parent: EmbeddedMacroWebView) {
            self.parent = parent
            self.lastDesktopMode = parent.useDesktopMode
            self.lastReloadToken = parent.reloadToken
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.isLoading = false
            parent.currentURLText = webView.url?.absoluteString ?? parent.currentURLText
            parent.pageTitle = webView.title ?? ""
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.isLoading = false
        }
    }
}

/// Màn hình chính chạy Macro trực quan trên trình duyệt tích hợp.
struct MacroBrowserView: View {
    @EnvironmentObject private var store: MacroStore
    @StateObject private var runner = MacroRunner()
    @StateObject private var webEngine = WebAutoClickEngine()

    @State private var urlBarText: String = "https://example.com"
    @State private var activeURL: String = "https://example.com"
    @State private var pageTitle: String = ""
    @State private var isLoading: Bool = false
    @State private var reloadToken: Int = 0
    @State private var useDesktopMode: Bool = false
    @State private var showPins: Bool = true
    @State private var showEditorSheet: Bool = false
    @State private var viewportSize: CGSize = .zero

    private var activeProfileBinding: Binding<MacroProfile>? {
        guard let id = store.selectedProfileID,
              let idx = store.profiles.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        return $store.profiles[idx]
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Thanh địa chỉ
                addressBar

                // Vùng trình duyệt + Lớp phủ tọa độ Macro
                GeometryReader { geo in
                    ZStack {
                        EmbeddedMacroWebView(
                            urlString: activeURL,
                            useDesktopMode: useDesktopMode,
                            engine: webEngine,
                            currentURLText: $urlBarText,
                            pageTitle: $pageTitle,
                            isLoading: $isLoading,
                            reloadToken: reloadToken
                        )

                        // Vẽ mũi tên vuốt nếu có bước Swipe
                        if showPins, let profile = store.selectedProfile {
                            swipeLinesOverlay(steps: profile.steps, size: geo.size)
                            targetPinsOverlay(size: geo.size)
                        }

                        // Hiệu ứng sóng chạm khi Macro đang chạy
                        ForEach(runner.ripples) { ripple in
                            Circle()
                                .stroke(Color.accentColor.opacity(0.85), lineWidth: 3)
                                .frame(width: 44, height: 44)
                                .position(ripple.point)
                                .transition(.scale.combined(with: .opacity))
                        }

                        // Thông báo đếm ngược
                        if runner.state == .countdown {
                            Text("\(runner.countdownRemaining)")
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(28)
                                .background(.ultraThinMaterial.opacity(0.95), in: Circle())
                                .shadow(radius: 12)
                        }

                        // Thanh điều khiển nổi (Floating Mini Bar)
                        VStack {
                            Spacer()
                            floatingControlBar(viewport: geo.size)
                                .padding(.horizontal, 12)
                                .padding(.bottom, 12)
                        }
                    }
                    .onAppear {
                        viewportSize = geo.size
                        if let target = store.selectedProfile?.targetURL, !target.isEmpty {
                            urlBarText = target
                            activeURL = target
                        }
                    }
                    .onChange(of: geo.size) { _, newSize in
                        viewportSize = newSize
                    }
                    .onChange(of: store.selectedProfileID) { _, _ in
                        runner.stop()
                        if let target = store.selectedProfile?.targetURL, !target.isEmpty {
                            urlBarText = target
                            activeURL = target
                            reloadToken += 1
                        }
                    }
                }
            }
            .navigationTitle(store.selectedProfile?.name ?? "TapFlow Macro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showPins.toggle()
                    } label: {
                        Image(systemName: showPins ? "target" : "eye.slash")
                    }
                    .accessibilityLabel("Ẩn/hiện điểm chạm")
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        useDesktopMode.toggle()
                    } label: {
                        Image(systemName: useDesktopMode ? "desktopcomputer" : "iphone")
                    }
                    .accessibilityLabel("Đổi giao diện máy tính/điện thoại")

                    Button {
                        showEditorSheet = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel("Chỉnh sửa Macro")
                }
            }
            .sheet(isPresented: $showEditorSheet) {
                if let binding = activeProfileBinding {
                    MacroEditorView(profile: binding, onSave: { store.save() })
                }
            }
            .onDisappear {
                runner.stop()
            }
        }
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            Image(systemName: isLoading ? "hourglass" : "globe")
                .foregroundStyle(.secondary)

            TextField("Nhập địa chỉ trang web...", text: $urlBarText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit {
                    navigateToTypedURL()
                }

            Button {
                navigateToTypedURL()
            } label: {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.title3)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground))
    }

    private func navigateToTypedURL() {
        activeURL = urlBarText
        reloadToken += 1
        if var profile = store.selectedProfile {
            profile.targetURL = urlBarText
            store.updateProfile(profile)
        }
    }

    private func swipeLinesOverlay(steps: [MacroStep], size: CGSize) -> some View {
        Canvas { context, _ in
            for step in steps where step.isEnabled && step.action == .swipe {
                let start = step.point.toPoint(in: size)
                let end = step.endPoint.toPoint(in: size)
                var path = Path()
                path.move(to: start)
                path.addLine(to: end)
                context.stroke(
                    path,
                    with: .color(.orange.opacity(0.85)),
                    style: StrokeStyle(lineWidth: 3, dash: [6, 4])
                )
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func targetPinsOverlay(size: CGSize) -> some View {
        if let profileBinding = activeProfileBinding {
            let steps = profileBinding.wrappedValue.steps
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                if step.isEnabled && step.action.needsTargetPoint {
                    pinBadge(
                        number: index + 1,
                        color: runner.activeStepID == step.id ? .green : (step.action == .swipe ? .orange : .accentColor)
                    )
                    .position(step.point.toPoint(in: size))
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                guard !runner.isRunningOrPaused else { return }
                                profileBinding.wrappedValue.steps[index].point = NormalizedPoint.from(value.location, in: size)
                            }
                            .onEnded { _ in
                                store.save()
                            }
                    )

                    if step.action == .swipe {
                        pinBadge(number: index + 1, color: .pink, isEndPin: true)
                            .position(step.endPoint.toPoint(in: size))
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        guard !runner.isRunningOrPaused else { return }
                                        profileBinding.wrappedValue.steps[index].endPoint = NormalizedPoint.from(value.location, in: size)
                                    }
                                    .onEnded { _ in
                                        store.save()
                                    }
                            )
                    }
                }
            }
        }
    }

    private func pinBadge(number: Int, color: Color, isEndPin: Bool = false) -> some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.25))
                .frame(width: 42, height: 42)
            Circle()
                .fill(color)
                .frame(width: 28, height: 28)
            Text(isEndPin ? "→" : "\(number)")
                .font(.caption.bold())
                .foregroundStyle(.white)
        }
        .shadow(radius: 3)
    }

    private func floatingControlBar(viewport: CGSize) -> some View {
        HStack(spacing: 12) {
            if runner.isRunningOrPaused {
                Button {
                    runner.togglePause()
                } label: {
                    Image(systemName: runner.state == .paused ? "play.fill" : "pause.fill")
                        .font(.headline)
                        .frame(width: 38, height: 38)
                        .background(Color.orange, in: Circle())
                        .foregroundStyle(.white)
                }

                Button {
                    runner.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.headline)
                        .frame(width: 38, height: 38)
                        .background(Color.red, in: Circle())
                        .foregroundStyle(.white)
                }
            } else {
                Button {
                    guard let profile = store.selectedProfile else { return }
                    runner.start(profile: profile, viewportSize: viewport) { step, startPt, endPt, settings in
                        await webEngine.execute(step: step, startPoint: startPt, endPoint: endPt, settings: settings)
                    }
                } label: {
                    Label("Chạy", systemImage: "play.fill")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color.accentColor, in: Capsule())
                        .foregroundStyle(.white)
                }

                Button {
                    addNewPin()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                }
                .accessibilityLabel("Thêm điểm chạm")
            }

            Divider()
                .frame(height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(runner.statusMessage)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text("Vòng: \(runner.currentCycle) • Lượt: \(runner.totalActionsExecuted) • \(String(format: "%.1f", runner.currentCPS)) CPS")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
    }

    private func addNewPin() {
        guard let binding = activeProfileBinding else { return }
        let count = binding.wrappedValue.steps.count + 1
        let offset = Double((count - 1) % 5) * 0.06
        let step = MacroStep(
            label: "Điểm \(count)",
            action: .tap,
            point: NormalizedPoint(x: 0.4 + offset, y: 0.4 + offset).clamped(),
            intervalMs: 400
        )
        binding.wrappedValue.steps.append(step)
        store.save()
    }
}
