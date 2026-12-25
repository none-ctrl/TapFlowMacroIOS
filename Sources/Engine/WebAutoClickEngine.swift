import Foundation
import Combine
import WebKit
import CoreGraphics

/// Bộ thực thi thao tác trên WKWebView tích hợp trong ứng dụng.
/// Tuân thủ đầy đủ quy định App Store (chỉ tác động lên trang Web đang mở bên trong app, không dùng private API).
@MainActor
final class WebAutoClickEngine: ObservableObject {
    weak var webView: WKWebView?

    func execute(
        step: MacroStep,
        startPoint: CGPoint,
        endPoint: CGPoint,
        settings: MacroSettings
    ) async {
        guard let webView else { return }

        switch step.action {
        case .tap:
            await dispatchTap(in: webView, at: startPoint, durationMs: max(20, step.durationMs))

        case .doubleTap:
            await dispatchTap(in: webView, at: startPoint, durationMs: 30)
            try? await Task.sleep(nanoseconds: 90_000_000)
            await dispatchTap(in: webView, at: startPoint, durationMs: 30)

        case .longPress:
            await dispatchTap(in: webView, at: startPoint, durationMs: max(300, step.durationMs))

        case .swipe:
            await dispatchSwipe(
                in: webView,
                from: startPoint,
                to: endPoint,
                durationMs: max(120, step.durationMs)
            )

        case .scroll:
            let behavior = settings.smoothScroll ? "smooth" : "auto"
            let js = "window.scrollBy({ top: \(step.scrollDeltaY), left: 0, behavior: '\(behavior)' });"
            _ = try? await webView.evaluateJavaScript(js)

        case .wait:
            // Độ trễ chờ chính được MacroRunner xử lý ngay sau bước này.
            break

        case .refresh:
            webView.reload()

        case .cssClick:
            await dispatchCSSClick(in: webView, selector: step.cssSelector)
        }
    }

    private func dispatchTap(in webView: WKWebView, at point: CGPoint, durationMs: Int) async {
        let x = String(format: "%.2f", point.x)
        let y = String(format: "%.2f", point.y)
        let hold = max(16, durationMs)

        let js = """
        (function() {
            const el = document.elementFromPoint(\(x), \(y));
            if (!el) return false;
            const opts = { bubbles: true, cancelable: true, view: window, clientX: \(x), clientY: \(y), pointerId: 1, pointerType: 'touch', isPrimary: true };
            el.dispatchEvent(new PointerEvent('pointerdown', opts));
            el.dispatchEvent(new MouseEvent('mousedown', opts));
            setTimeout(() => {
                el.dispatchEvent(new PointerEvent('pointerup', opts));
                el.dispatchEvent(new MouseEvent('mouseup', opts));
                if (typeof el.click === 'function') {
                    el.click();
                } else {
                    el.dispatchEvent(new MouseEvent('click', opts));
                }
            }, \(hold));
            return true;
        })();
        """
        _ = try? await webView.evaluateJavaScript(js)
        try? await Task.sleep(nanoseconds: UInt64(hold) * 1_000_000)
    }

    private func dispatchSwipe(in webView: WKWebView, from start: CGPoint, to end: CGPoint, durationMs: Int) async {
        let sx = String(format: "%.2f", start.x)
        let sy = String(format: "%.2f", start.y)
        let ex = String(format: "%.2f", end.x)
        let ey = String(format: "%.2f", end.y)
        let dy = Double(start.y - end.y)
        let dx = Double(start.x - end.x)

        let js = """
        (function() {
            const target = document.elementFromPoint(\(sx), \(sy)) || document.body;
            const mk = (type, x, y) => ({ bubbles: true, cancelable: true, view: window, clientX: x, clientY: y, pointerId: 1, pointerType: 'touch', isPrimary: true });
            target.dispatchEvent(new PointerEvent('pointerdown', mk('pointerdown', \(sx), \(sy))));
            const steps = 8;
            for (let i = 1; i <= steps; i++) {
                const t = i / steps;
                const cx = \(sx) + (\(ex) - \(sx)) * t;
                const cy = \(sy) + (\(ey) - \(sy)) * t;
                setTimeout(() => {
                    target.dispatchEvent(new PointerEvent('pointermove', mk('pointermove', cx, cy)));
                }, Math.round((\(durationMs) / steps) * i));
            }
            setTimeout(() => {
                target.dispatchEvent(new PointerEvent('pointerup', mk('pointerup', \(ex), \(ey))));
                window.scrollBy({ top: \(dy), left: \(dx), behavior: 'smooth' });
            }, \(durationMs));
            return true;
        })();
        """
        _ = try? await webView.evaluateJavaScript(js)
        try? await Task.sleep(nanoseconds: UInt64(durationMs) * 1_000_000)
    }

    private func dispatchCSSClick(in webView: WKWebView, selector: String) async {
        let trimmed = selector.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        guard let encodedData = try? JSONEncoder().encode(trimmed),
              let selectorJSON = String(data: encodedData, encoding: .utf8) else {
            return
        }

        let js = """
        (function() {
            const selector = \(selectorJSON);
            const el = document.querySelector(selector);
            if (!el) return false;
            el.scrollIntoView({ behavior: 'smooth', block: 'center' });
            el.focus && el.focus();
            el.click();
            return true;
        })();
        """
        _ = try? await webView.evaluateJavaScript(js)
    }
}
