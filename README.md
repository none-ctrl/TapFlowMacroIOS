# TapFlow Macro (iOS SwiftUI)

Ứng dụng **Macro Auto Click & Web Automation** dành cho iPhone/iPad (iOS 17+), viết bằng **SwiftUI + WebKit (`WKWebView`)**, **không sử dụng private API**, không yêu cầu jailbreak và tuân thủ quy định App Store.

> **Lưu ý quan trọng về giới hạn iOS:**  
> Vì cơ chế bảo mật sandbox của Apple, **mọi** ứng dụng bên thứ ba hợp lệ trên iPhone (chưa jailbreak) chỉ có thể tự động chạm/cuộn **bên trong trình duyệt tích hợp của chính ứng dụng đó**. Để chạm lặp lại bên ngoài ứng dụng (trên app/game khác), cách chính thức của Apple là dùng **Điều khiển công tắc (Switch Control)** — ứng dụng có sẵn tab **Công thức iOS** để hướng dẫn chuyển đổi từng điểm chạm.

## Tính năng đầy đủ (Cơ bản & Nâng cao)
- **Trình duyệt Macro (`WKWebView`)**: Chạy tự động trực tiếp trên trang web, chuyển đổi giao diện Mobile / Desktop.
- **Đa thao tác**: Chạm đơn, chạm đôi, giữ lâu, vuốt (kéo thả mũi tên trực quan), cuộn trang mượt, chờ, tải lại trang, chạm phần tử theo CSS Selector (`button.submit`, `#claim`, ...).
- **Kéo thả ghim mục tiêu (Floating Target Pins)**: Thêm/di chuyển/ẩn điểm chạm ngay trên màn hình.
- **Thanh điều khiển nổi (Floating Pill)**: Chạy, tạm dừng, tiếp tục, dừng, xem số vòng lặp, lượt chạy, tốc độ CPS thực tế.
- **Điều kiện dừng**: Chạy vô hạn, theo số vòng lặp, theo giới hạn thời gian.
- **Cấu hình nâng cao**:
  - Đếm ngược trước khi bắt đầu (Start delay)
  - Độ lệch thời gian ngẫu nhiên (`±ms`)
  - Độ lệch vị trí chạm ngẫu nhiên (`±px`)
  - Số lần lặp riêng cho từng bước, bật/tắt/sắp xếp lại từng bước
  - Phản hồi rung (Haptics), giữ màn hình luôn sáng khi chạy
- **Thư viện & Sao lưu**: 4 mẫu có sẵn, tạo/nhân bản/xóa, **Xuất / Nhập file `.json`**.
- **Công thức iOS (Switch Control)**: Quy đổi tọa độ % và nhịp chờ sang hướng dẫn ghi cử chỉ gốc trên iPhone.
- **Kiểm tra tốc độ chạm (CPS Test)**: Đo tốc độ 1s / 5s / 10s / 30s, lưu kỷ lục.

## Cách build và cài đặt lên iPhone (Không cần jailbreak)

### Cách 1: Cài trực tiếp bằng Xcode (Khuyên dùng, có Mac)
1. Cài **Xcode 15+** từ Mac App Store và **XcodeGen** (`brew install xcodegen`).
2. Mở Terminal tại thư mục `TapFlowMacroIOS` và chạy:
   ```bash
   xcodegen generate
   open TapFlowMacro.xcodeproj
   ```
3. Chọn Target `TapFlowMacro` → tab **Signing & Capabilities** → chọn **Team** là Apple ID của bạn (tài khoản miễn phí cũng cài được 7 ngày/lần; Apple Developer \$99/năm dùng 1 năm).
4. Đổi `Bundle Identifier` thành tên duy nhất (ví dụ: `com.tenban.tapflowmacro`).
5. Cắm iPhone vào Mac, bật **Chế độ nhà phát triển (Developer Mode)** trong *Cài đặt → Quyền riêng tư & Bảo mật*.
6. Chọn iPhone của bạn ở thanh trên cùng của Xcode rồi nhấn **Run (⌘R)**.
7. Lần đầu mở app trên iPhone, vào *Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị* để **Tin cậy** chứng chỉ Apple ID của bạn.

### Cách 2: Không có Mac (Build IPA qua GitHub Actions + cài qua AltStore / SideStore)
- Đẩy thư mục này lên kho GitHub, cấu hình workflow `macos-latest` chạy `xcodegen` + `xcodebuild archive` để xuất file `.ipa` chưa ký (unsigned), sau đó nạp vào **AltStore** hoặc **SideStore** trên iPhone (cài 1 lần bằng máy tính Windows/Mac, tự làm mới qua Wi-Fi).
