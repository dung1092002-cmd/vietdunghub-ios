# 📱 Việt Dũng Hub v2.0 — Ứng Dụng Cá Nhân Độc Lập Cho iPad & iPhone (`.ipa`)

Ứng dụng Native SwiftUI Universal (iPadOS 16+ & iOS 16+) hoạt động **100% độc lập không cần bật máy tính**, kết hợp **AI riêng trực tiếp trên iPad**, **đồng bộ bảo mật 2 chiều qua Google Drive mã hóa quân sự (`AES-256 + HMAC-SHA256`)** và **điều khiển máy tính từ xa (`Wi-Fi LAN + Tailscale Zero-Trust`)**.

## ⬇️ Tải Về Trực Tiếp File Cài Đặt `.IPA`
👉 Bấm vào mục **[Releases (Phiên bản mới nhất)](../../releases/latest)** ở khung bên phải (hoặc bấm trực tiếp tệp **`VietDungHubMobile.ipa`** trong bản phát hành `v2.0.0`) để tải về iPad / máy tính và mở bằng **AltStore** hoặc **Sideloadly**.

## ✨ Tính Năng Nổi Bật
1. **Dùng Độc Lập 100% Ngay Sau Khi Cài (Không Cần Bật Máy Tính)**:
   - **90 Ngày Từ Vựng Oxford 3000** (~3.400+ từ, Flashcard lật thẻ, phát âm chuẩn Anh–Anh/Anh–Mỹ Offline).
   - **Từ Điển Cambridge 51.177 Từ Nhúng Sẵn 100% Offline** (Gợi ý trực tiếp khi gõ, phiên âm IPA, giải thích tiếng Anh & nghĩa tiếng Việt).
   - **36+ Bài Báo Nghiên Cứu Khoa Học Song Ngữ 2 Cột** (Tâm lý học • Y học • Khoa học, có nút Ẩn/Hiện bản dịch & bảng từ khó bên dưới).
   - **60 Sổ Tay Thiết Kế Máy/JIG & Thiết Kế Khuôn** (Đầy đủ lý thuyết, công thức, bảng tra xưởng & ví dụ tính toán).
   - **Quản Lý Công Việc & Ghi Chú Cá Nhân** độc lập ngay trên iPad.
2. **Kết Nối AI Riêng Trực Tiếp Trên iPad (Khi Tắt PC)**:
   - Hỗ trợ **Google Gemini** (`gemini-2.5-flash` / `gemini-2.5-pro`) và **OpenAI / DeepSeek / Groq**.
   - Khóa API lưu mã hóa cứng trong chip bảo mật **Apple Hardware Keychain** (`WhenUnlockedThisDeviceOnly`).
3. **Cập Nhật Bảo Mật Kép (Google Drive `AES-256 + HMAC-SHA256` & Máy Tính)**:
   - Trên PC bấm **`☁ Đẩy Cập Nhật Lên Google Drive`** → xuất gói `.vdupk` mã hóa `AES-256-CBC` + ký toàn vẹn `HMAC-SHA256` (Encrypt-then-MAC).
   - Trên iPad chọn trực tiếp tệp `.vdupk` từ ứng dụng **Tệp / Google Drive** (hoặc dán Link Drive) để giải mã và cập nhật mọi lúc mọi nơi mà không cần bật PC.
4. **Điều Khiển Từ Xa Máy Tính Windows & Bảo Mật 7 Lớp**:
   - Ghép đôi QR cửa sổ 120 giây (PIN 1 lần), khóa Brute-Force 15 phút, ký lệnh `HMAC-SHA256`, khóa ứng dụng bằng **Face ID / Touch ID**.
