# Cẩm Nang Cài Đặt & Sử Dụng Bản Độc Lập Trên iPad (`VietDungHubMobile.ipa` v2.0 — AI Riêng & Cập Nhật Mã Hóa Google Drive)

Ứng dụng **`Việt Dũng Hub v2.0`** trên **iPad & iPhone** giờ đây hoạt động **100% ĐỘC LẬP ngay sau khi cài** (không cần bật máy tính vẫn có sẵn trọn bộ 90 ngày Oxford 3000, Từ điển Cambridge 51.177 từ Offline, 36+ Bài báo khoa học song ngữ 2 cột, 60 Sổ tay Thiết kế Máy/JIG & Khuôn, Công việc cá nhân), kết hợp **AI riêng trực tiếp trên iPad** và **cập nhật 2 kênh bảo mật (Google Drive mã hóa quân sự `AES-256 + HMAC-SHA256` + Máy tính `LAN/Tailscale`)**.

---

## 🚀 BƯỚC 1 — LẤY ĐƯỜNG LINK TẢI TRỰC TIẾP FILE `.IPA` (TỰ ĐỘNG 1 BẤM)

Toàn bộ kho Git, mã nguồn SwiftUI v2.0, bộ dữ liệu Offline, icon chuẩn `1024x1024` và công cụ `Git` + `GitHub CLI` đã được cài đặt & đóng gói sẵn trên máy tính của bạn tại `D:\___Private\github_ios_repo\`.

1. Mở **`VietDungHub.exe`** → vào mục **`Kết Nối iPad / iOS & Remote`** → bấm nút **`🚀 Lấy Link .IPA (GitHub)`** ở góc trên phải *(hoặc nhấp đúp trực tiếp file `D:\___Private\DAY_LEN_GITHUB_LAY_LINK_IPA.cmd`)*.
2. **Chỉ trong lần đầu tiên**: Trình duyệt mở trang đăng nhập chính chủ `https://github.com/login/device`, mã 8 ký tự đã được copy sẵn vào Clipboard → bạn nhấn **`Ctrl + V`** dán mã và bấm **Authorize github**.
3. Cửa sổ tự động thực hiện từ A–Z trong ~2–3 phút:
   - Tự tạo kho lưu trữ `vietdunghub-ios` trên tài khoản GitHub của bạn và đẩy toàn bộ 22 tệp lên.
   - Tự kích hoạt máy chủ **macOS-15** của GitHub Actions biên dịch ra **`VietDungHubMobile.ipa`** kèm chữ ký băm **`SHA256SUMS.txt`**.
   - Tự phát hành trang **GitHub Release `v2.0.0`**, mở thẳng trang tải trên trình duyệt, copy sẵn **Link tải trực tiếp `.IPA`** vào Clipboard và lưu file **`LINK_TAI_APP_IPAD.txt`** vào thẳng **`G:\My Drive\VietDungHub_Sync\LINK_TAI_APP_IPAD.txt`**!
4. Trên iPad, bạn chỉ cần mở Google Drive vào thư mục `VietDungHub_Sync` mở `LINK_TAI_APP_IPAD.txt` → chạm vào đường link `.../releases/download/v2.0.0/VietDungHubMobile.ipa` là tải thẳng ứng dụng về iPad!

---

## 📱 BƯỚC 2 — CÀI LÊN IPAD (MIỄN PHÍ, TỰ GIA HẠN QUA WI-FI, KHÔNG MÃ ĐỘC)

### 5 Nguyên Tắc Vàng Chống Mã Độc 100%
- **Chỉ tải `.ipa` từ đúng đường link GitHub Release trên tài khoản của chính bạn** (0% thư viện bên thứ 3, có file `SHA256SUMS.txt` đối chiếu bằng `Get-FileHash .\VietDungHubMobile.ipa -Algorithm SHA256`).
- **Chỉ tải công cụ cài từ trang chủ duy nhất**: AltStore (`https://altstore.io`) hoặc Sideloadly (`https://sideloadly.io`).
- **Tuyệt đối KHÔNG** cài chứng chỉ doanh nghiệp (Enterprise/MDM) lạ và **KHÔNG** Jailbreak iPad.

### Thao Tác Cài Lên iPad Bằng AltStore (Khuyên Dùng — Tự Gia Hạn 7 Ngày Qua Wi-Fi)
1. **Trên PC Windows (làm 1 lần đầu)**:
   - Cài iTunes bản Apple (`https://www.apple.com/itunes/download/win64`) và iCloud bản Apple, sau đó cài **AltServer** từ `https://altstore.io`.
   - Cắm cáp iPad vào PC → mở iTunes tích chọn ✅ **"Sync with this iPad over Wi-Fi" (Đồng bộ hóa với iPad này qua Wi-Fi)** → bấm **Apply**.
   - Bấm biểu tượng hình thoi **◇ AltServer** ở góc dưới phải Windows → **Install AltStore** → chọn tên iPad của bạn → đăng nhập Apple ID.
2. **Trên iPad (iPadOS 16 / 17 / 18 — làm 1 lần đầu)**:
   - Vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn Apple ID của bạn → bấm **Tin cậy (Trust)**.
   - Vào **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển (Developer Mode)** → gạt **BẬT** và khởi động lại iPad.
3. **Mở app dùng ngay**:
   - Tải **`VietDungHubMobile.ipa`** từ đường link Release của bạn về ứng dụng **Tệp (Files)** trên iPad.
   - Mở **AltStore** trên iPad → tab **My Apps** → bấm dấu **`+`** góc trên trái → chọn **`VietDungHubMobile.ipa`**.
   - Mở **`Việt Dũng Hub`** trên màn hình chính iPad → toàn bộ bài học, từ điển 51.177 từ và công cụ đã sẵn sàng **dùng độc lập 100%** ngay lập tức!

---

## 🤖 BƯỚC 3 — KẾT NỐI AI RIÊNG TRỰC TIẾP TRÊN IPAD (KHI KHÔNG BẬT MÁY TÍNH)

1. Mở ứng dụng **`Việt Dũng Hub`** trên iPad → chọn mục **`AI Riêng`** ở thanh bên trái.
2. Bấm nút **`Cài đặt API Key`** ở góc trên phải:
   - **Google Gemini (Khuyên dùng — có gói miễn phí)**: Mở Safari vào `https://aistudio.google.com/apikey` → bấm *Create API Key* → dán mã `AIza...` vào ô Khóa API (Model mặc định: `gemini-2.5-flash`).
   - **Hoặc OpenAI / DeepSeek / Groq**: Chọn *OpenAI / Tương thích*, dán khóa `sk-...` và Endpoint URL tương ứng.
3. Bấm **`Lưu Keychain`**: Khóa API được mã hóa trực tiếp vào chip bảo mật **Apple Hardware Keychain** của riêng chiếc iPad đó (không bao giờ đẩy lên đám mây) và hoạt động độc lập mọi nơi qua Wi-Fi / 4G cho cả 4 chế độ (*Chấm Writing IELTS*, *Gia sư Tiếng Anh*, *Cố vấn Cơ khí/Khuôn*, *Chat tự do*).

---

## ☁️ BƯỚC 4 — CẬP NHẬT DỮ LIỆU QUA GOOGLE DRIVE MÃ HÓA QUÂN SỰ (`AES-256 + HMAC-SHA256`)

Khi bạn thêm công việc mới, học thêm từ vựng hoặc tải thêm bài báo mới trên máy tính và muốn đẩy lên Google Drive để lát nữa mở iPad cập nhật (kể cả sau khi đã tắt máy tính):

1. **Lần đầu ghép khóa (1 giây)**:
   - Trên PC mở mục **`Kết Nối iPad / iOS & Remote`** → bấm **`🔓 Mở Ghép Đôi Mới (120s)`** → dùng iPad quét mã QR (hoặc bấm **`📋 Copy Khóa`** trên PC để gửi Khóa Giải Mã 24 ký tự sang iPad dán vào ô *Khóa Giải Mã Drive* trong tab **`Drive & PC`**).
2. **Đẩy bản cập nhật từ PC lên Google Drive (1 bấm)**:
   - App trên PC đã tự động nhận ổ **`G:\My Drive\VietDungHub_Sync`**.
   - Bạn chỉ cần bấm nút xanh **`☁ Đẩy Cập Nhật Lên Google Drive`** → PC lập tức đóng gói dữ liệu, mã hóa **`AES-256-CBC`** (dẫn xuất khóa 20.000 vòng SHA-256 có Salt ngẫu nhiên) và ký toàn vẹn **`HMAC-SHA256` (Encrypt-then-MAC)** ra tệp **`vdhub_secure_update.vdupk`**.
3. **Nhận bản cập nhật trên iPad (An toàn tuyệt đối, không cần bật PC)**:
   - **Cách riêng tư 100% (Khuyên dùng — không cần mở link chia sẻ công khai)**: Trên iPad vào tab **`Drive & PC`** → bấm nút xanh **`1. Chọn tệp vdhub_secure_update.vdupk từ App Tệp / Google Drive`** → chọn tệp trong thư mục `VietDungHub_Sync` của Google Drive.
   - **Cách qua Link 1 chạm**: Chuột phải vào tệp `vdhub_secure_update.vdupk` trên Google Drive → copy Link chia sẻ dán vào ô số 2 trên iPad một lần duy nhất → từ lần sau chỉ cần bấm **`2. Tải & Giải Mã Bản Cập Nhật Từ Link Google Drive`**.
   - App trên iPad sẽ **kiểm tra chữ ký `HMAC-SHA256` trước tiên** (nếu tệp bị ai đó chỉnh sửa dù chỉ 1 bit trên Drive sẽ bị chặn ngay lập tức!), sau đó giải mã `AES-256`, kiểm tra chống hạ cấp phiên bản (*Anti-Rollback*) và hợp nhất dữ liệu vào iPad trong 0.5 giây!
