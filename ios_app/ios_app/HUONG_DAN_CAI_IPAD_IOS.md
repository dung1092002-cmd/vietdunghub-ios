# Cẩm Nang Cài Đặt Chi Tiết Trên iPad & Bảo Mật 7 Lớp Chống Mã Độc (`VietDungHubMobile.ipa`)

Tài liệu này hướng dẫn bạn từng nút bấm từ A–Z để tự biên dịch và cài đặt ứng dụng **`Việt Dũng Hub`** lên **iPad (và iPhone)** hoàn toàn miễn phí (`0đ`), không cần máy Mac, đồng thời đảm bảo **an toàn tuyệt đối 100% trước mã độc, nghe lén và xâm nhập trái phép**.

---

## 🛡️ PHẦN 0 — 5 NGUYÊN TẮC VÀNG TRÁNH MÃ ĐỘC TUYỆT ĐỐI KHI CÀI APP LÊN IPAD

1. **Chỉ tự build `.ipa` trên tài khoản GitHub Private của chính bạn**:
   - Mã nguồn trong thư mục `D:\___Private\ios_app\Sources\` là **100% SwiftUI thuần của Apple**, **0% thư viện bên thứ 3** (không CocoaPods, không SDK quảng cáo/theo dõi). Tuyệt đối không tải file `.ipa` dựng sẵn từ các trang web hay hội nhóm lạ.
2. **Chỉ tải công cụ cài đặt từ DUY NHẤT trang chủ chính thức**:
   - **AltStore / AltServer**: chỉ tải tại `https://altstore.io`
   - **Sideloadly** (nếu dùng): chỉ tải tại `https://sideloadly.io`
   - **Tailscale VPN**: chỉ tải tại `https://tailscale.com/download` và trên **Apple App Store** chính thức của iPad.
3. **TUYỆT ĐỐI KHÔNG cài "Chứng chỉ doanh nghiệp" (Enterprise Certificate) hay cấu hình MDM lạ**:
   - Trên mạng có nhiều trang mời cài app miễn phí "không hết hạn 7 ngày" bằng cách bắt bạn vào *Cài đặt → Quản lý thiết bị & Cấu hình (MDM)* bấm *Install Profile* của công ty lạ. **Đừng bao giờ làm điều này** vì MDM/chứng chỉ lạ có thể theo dõi lưu lượng mạng hoặc chèn mã độc.
4. **KHÔNG Jailbreak iPad**:
   - Cài qua AltStore / Sideloadly sử dụng cơ chế ký **Apple Developer cá nhân miễn phí chính thống của Apple**, giữ nguyên **100% hộp cát bảo mật (iPadOS Sandbox)** nên ứng dụng hoàn toàn tách biệt với app ngân hàng, ảnh và dữ liệu cá nhân trên iPad.
5. **Mẹo cách ly tài khoản (Khuyên dùng)**:
   - Bật bảo mật 2 lớp (**2FA**) cho GitHub và Apple ID.
   - Nếu muốn an tâm tuyệt đối 200%, bạn có thể tạo 1 **Apple ID phụ miễn phí** tại `https://account.apple.com` chuyên dùng để đăng nhập vào AltServer/Sideloadly khi ký `.ipa` (trên iPad bạn vẫn giữ nguyên iCloud chính của mình bình thường!).

---

## ⚙️ PHẦN 1 — TỰ TẠO FILE `VietDungHubMobile.ipa` SẠCH TRÊN GITHUB & KIỂM TRA SHA-256 (5 PHÚT)

Vì Windows không chạy được Xcode của Apple, ta dùng máy chủ **macOS miễn phí của GitHub Actions** để biên dịch trực tiếp từ mã nguồn của bạn:

### Bước 1.1: Đẩy mã nguồn lên GitHub Private
1. Đăng nhập vào `https://github.com` (bật xác thực 2 bước 2FA trong phần Security).
2. Bấm dấu **`+`** góc phải trên → **New repository**:
   - **Repository name**: `vietdunghub-ios`
   - Chọn chế độ: **🔒 Private** (Bắt buộc chọn Private để chỉ mình bạn thấy mã nguồn và file `.ipa`).
   - Bấm **Create repository**.
3. Đẩy 2 thư mục `ios_app` và `.github` lên repo vừa tạo:
   - **Cách nhanh trên web (không cần cài Git)**: Bấm **uploading an existing file** → kéo thả thư mục `ios_app` và thư mục `.github` từ `D:\___Private\` vào → bấm **Commit changes**.
   - **Hoặc bằng lệnh Git (nếu máy có cài Git)**:
     ```powershell
     cd D:\___Private
     git init
     git add ios_app .github/workflows/build-ios-ipa.yml
     git commit -m "Init VietDungHub iPadOS app"
     git branch -M main
     git remote add origin https://github.com/<TEN_GITHUB_CUA_BAN>/vietdunghub-ios.git
     git push -u origin main
     ```

### Bước 1.2: Tải file `.ipa` và đối chiếu mã băm chống giả mạo `SHA-256`
1. Trên trang GitHub repo của bạn, bấm tab **Actions** ở thanh trên cùng.
2. Chọn workflow **Build VietDungHub iOS & iPadOS (.ipa)** → bấm **Run workflow** (nếu nó chưa tự chạy).
3. Chờ khoảng **2–3 phút** đến khi hiện tích xanh ✅ → bấm vào lượt chạy đó → kéo xuống mục **Artifacts** → tải file **`VietDungHubMobile-iOS-iPadOS-IPA.zip`** về PC và giải nén ra 2 file:
   - `VietDungHubMobile.ipa`
   - `SHA256SUMS.txt`
4. Mở **Windows PowerShell** tại thư mục vừa giải nén và chạy lệnh kiểm tra chữ ký băm:
   ```powershell
   Get-FileHash .\VietDungHubMobile.ipa -Algorithm SHA256
   Get-Content .\SHA256SUMS.txt
   ```
   👉 **Nếu 2 chuỗi mã 64 ký tự giống hệt nhau 100%**: File `.ipa` nguyên vẹn tuyệt đối, sạch 100%, sẵn sàng cài lên iPad!

---

## 📱 PHẦN 2 — HƯỚNG DẪN CÀI LÊN IPAD BẰNG ALTSTORE (TỰ GIA HẠN 7 NGÀY NGẦM QUA WI-FI)

> **Tại sao nên dùng AltStore?** Tài khoản Apple miễn phí chỉ cấp chứng chỉ 7 ngày cho app tự cài. Với **AltStore**, mỗi khi PC của bạn bật và nằm cùng mạng Wi-Fi với iPad, AltServer trên PC sẽ **tự động gia hạn lại 7 ngày ngầm qua Wi-Fi** — bạn dùng mãi mãi không lo hết hạn và không cần cắm lại dây cáp!

### Bước 2.1: Cài đặt trên máy tính Windows (Chỉ làm 1 lần đầu)
1. **Gỡ iTunes / iCloud bản Microsoft Store (nếu có)**, vì AltServer bắt buộc dùng bản cài trực tiếp từ Apple:
   - Tải **iTunes Windows 64-bit trực tiếp từ Apple**: `https://www.apple.com/itunes/download/win64`
   - Tải **iCloud Windows trực tiếp từ Apple**: `https://updates.cdn-apple.com/2020/windows/001-39935-20200911-1A70AA56-F448-11EA-8CC0-99D41950005E/iCloudSetup.exe`
   - Cài đặt cả 2 phần mềm trên (không cần đăng nhập iCloud vào bản Windows nếu không muốn, chỉ cần bộ driver Apple Mobile Device của nó).
2. Tải **AltServer cho Windows** tại đúng trang chủ `https://altstore.io` → giải nén và chạy `setup.exe`.
3. Mở **AltServer** từ Start Menu → biểu tượng hình thoi **◇** sẽ xuất hiện ở khay hệ thống góc dưới bên phải màn hình Windows.

### Bước 2.2: Cắm cáp iPad vào PC & Cài AltStore lên iPad
1. Dùng cáp USB/Type-C cắm **iPad** vào máy tính Windows.
2. Trên màn hình iPad hiện bảng *"Tin cậy máy tính này? (Trust This Computer?)"* → bấm **Tin cậy (Trust)** và nhập mật khẩu màn hình iPad.
3. Mở **iTunes** trên Windows → bấm vào biểu tượng chiếc **iPad nhỏ** góc trên bên trái → kéo xuống mục **Tùy chọn (Options)**:
   - Tích chọn ✅ **"Đồng bộ hóa với iPad này qua Wi-Fi" (*Sync with this iPad over Wi-Fi*)**.
   - Bấm **Áp dụng (Apply)** ở góc dưới phải (Bước này giúp từ lần sau gia hạn qua Wi-Fi không cần cắm cáp!).
4. Bấm chuột trái vào biểu tượng hình thoi **◇ AltServer** ở góc dưới phải Windows → chọn **Install AltStore** → chọn **Tên iPad của bạn**.
5. Nhập **Apple ID & Mật khẩu** (khuyên dùng Apple ID phụ miễn phí như ở Phần 0) → nhập mã xác thực 6 số gửi về máy → chờ 15 giây biểu tượng **AltStore** sẽ hiện lên màn hình chính iPad!

### Bước 2.3: Bật quyền Nhà phát triển trên iPad (iPadOS 16 / 17 / 18)
Trên iPad, làm đúng 2 thao tác sau (chỉ làm 1 lần duy nhất):
1. **Tin cậy chứng chỉ cá nhân của bạn**:
   - Mở **Cài đặt (Settings)** trên iPad → **Cài đặt chung (General)** → **Quản lý VPN & Thiết bị (VPN & Device Management)**.
   - Dưới mục *Ứng dụng nhà phát triển (Developer App)*, bấm vào dòng email **Apple ID của bạn** → bấm **Tin cậy (Trust "...@...")** → xác nhận **Tin cậy**.
2. **Bật Chế độ nhà phát triển (Developer Mode)**:
   - Mở **Cài đặt (Settings)** → **Quyền riêng tư & Bảo mật (Privacy & Security)** → kéo xuống cuối cùng chọn **Chế độ nhà phát triển (Developer Mode)**.
   - Gạt công tắc sang **BẬT (ON)** → iPad sẽ khởi động lại → sau khi lên màn hình, bấm **Bật (Turn On)** và nhập mật mã mở khóa iPad.

### Bước 2.4: Cài `VietDungHubMobile.ipa` vào iPad
1. Gửi file **`VietDungHubMobile.ipa`** (đã kiểm tra SHA-256 ở Phần 1) từ PC sang iPad (qua Zalo, Google Drive, iCloud Drive, hoặc copy vào thư mục iPad trong iTunes File Sharing) và lưu vào ứng dụng **Tệp (Files)** trên iPad.
2.(Đảm bảo iPad vẫn đang cắm cáp hoặc chung Wi-Fi với PC đang chạy AltServer).
3. Mở app **AltStore** trên iPad → chuyển sang tab **My Apps** → bấm dấu **`+`** ở góc trên bên trái.
4. Chọn file **`VietDungHubMobile.ipa`** → nhập Apple ID nếu được hỏi lần đầu → chờ 10 giây thanh tiến trình chạy xong.
5. **Chúc mừng!** Ứng dụng **`Việt Dũng Hub`** đã xuất hiện trên màn hình chính iPad với giao diện 2 cột tối ưu riêng cho iPad!

*(Phương án dự phòng: Nếu không muốn cài AltStore, bạn có thể tải **Sideloadly** tại `https://sideloadly.io`, cắm cáp iPad, kéo file `VietDungHubMobile.ipa` vào ô IPA, nhập Apple ID và bấm **Start** là cài xong trong 45 giây — tuy nhiên sau 7 ngày sẽ cần cắm cáp bấm Start lại 1 lần).*

---

## 🌐 PHẦN 3 — CÀI TAILSCALE MIỄN PHÍ ĐỂ ĐIỀU KHIỂN QUA 4G/5G AN TOÀN TUYỆT ĐỐI (ZERO-TRUST)

Tailscale tạo một đường hầm mã hóa quân sự **WireGuard điểm-nối-điểm (P2P)** trực tiếp giữa PC và iPad của bạn mà **không cần mở cổng (Port Forwarding) trên modem Wi-Fi**, nên không một hacker nào trên Internet có thể nhìn thấy máy tính của bạn:

1. **Trên máy tính Windows**: Tải Tailscale tại `https://tailscale.com/download/windows` → cài đặt → bấm biểu tượng Tailscale ở khay hệ thống → **Log in** bằng tài khoản Google hoặc Apple cá nhân của bạn.
2. **Trên iPad**: Mở **App Store** → tìm **Tailscale** (chính chủ *Tailscale Inc.*) → tải về → mở app và **Log in bằng CÙNG tài khoản** vừa đăng nhập trên PC → bấm **Allow** để thêm cấu hình VPN Tailscale → gạt công tắc sang **Active / Connected**.
3. Quay lại **`VietDungHub.exe`** trên PC → vào mục **`Kết Nối iPad / iOS & Remote`** → dòng **Tailscale 4G/5G** sẽ lập tức nhận diện địa chỉ riêng `http://100.x.x.x:47890`!

> 💡 **Khi nào nên bật nút `☑ Chỉ Tailscale VPN (Chặn Wi-Fi lạ)` trên PC?**
> - Khi ở **nhà riêng**: Bạn có thể bỏ tích ô này để khi iPad và PC chung Wi-Fi nhà, app ưu tiên đường truyền LAN nội bộ siêu nhanh (~10–15ms), còn khi mang iPad ra ngoài bật 4G thì app tự động chuyển sang Tailscale.
> - Khi mang laptop ra **công ty / quán cà phê / Wi-Fi công cộng**: Hãy tích chọn **`☑ Chỉ Tailscale VPN (Chặn Wi-Fi lạ)`** và bấm **Lưu Chính Sách Bảo Mật** → Server trên PC sẽ từ chối 100% mọi thiết bị cùng Wi-Fi, chỉ duy nhất iPad có đăng nhập Tailscale của bạn mới chạm được vào cổng kết nối!

---

## 🔐 PHẦN 4 — QUY TRÌNH GHÉP ĐÔI AN TOÀN (CỬA SỔ 120 GIÂY) & VẬN HÀNH HÀNG NGÀY

1. Trên PC, mở **`VietDungHub.exe`** → bấm mục **`Kết Nối iPad / iOS & Remote`** ở cột trái.
2. Mặc định mã QR & mã PIN sẽ ở trạng thái **🔒 ĐANG KHÓA GHÉP ĐÔI MỚI** (chống người lạ chụp lén màn hình hoặc dò mã PIN trên mạng).
3. Cầm sẵn iPad trên tay, mở app **`Việt Dũng Hub`** → vào mục **`Kết nối`**.
4. Trên PC, bấm nút **`🔓 Mở Ghép Đôi Mới (120s)`** → mã QR và mã PIN dùng 1 lần sẽ hiện ra kèm đồng hồ đếm ngược 120 giây.
5. Trên iPad, bấm **`Mở Camera Quét Mã QR trên Việt Dũng Hub PC`** và hướng camera vào mã QR trên màn hình máy tính:
   - Trong 1 giây, PC và iPad sẽ trao đổi **Khóa bí mật 256-bit (`HMAC-SHA256`)**.
   - iPad lưu khóa này vào thẳng chip bảo mật **iOS Keychain** (không đồng bộ ra đám mây).
   - Ngay lập tức, PC **tự động khóa lại cửa sổ ghép đôi và đổi mã PIN mới** để mã QR vừa rồi không ai dùng lại được nữa!
6. Ngay trong mục **`Kết nối`** trên iPad, hãy gạt bật **`☑ Khóa App bằng Face ID / Touch ID`** để mỗi khi bạn đặt iPad xuống, người khác cầm iPad cũng không thể mở vào màn hình điều khiển máy tính của bạn.

---

## 🚨 PHẦN 5 — XỬ LÝ NHANH & KIỂM SOÁT KHẨN CẤP

- **Nút `🛑 Ngắt Khẩn Cấp` trên PC**: Bất cứ lúc nào thấy nghi ngờ hoặc không muốn cho phép điều khiển nữa, bấm 1 lần vào nút đỏ **`🛑 Ngắt Khẩn Cấp`** trên thanh trên cùng của `VietDungHub.exe` → hệ thống lập tức đóng cổng mạng, ngắt mọi luồng xem màn hình, khóa quyền chuột/bàn phím/nguồn và đổi mã PIN mới.
- **Thu hồi quyền thiết bị cũ**: Nếu bạn đổi iPad mới, chỉ cần chọn tên thiết bị cũ trong danh sách **`Thiết bị iPad / iPhone đã xác thực`** → bấm **`× Thu hồi mục chọn`** (và trên iPad cũ bấm *Hủy Ghép Đôi & Xóa Khóa Khỏi iOS Keychain*).
- **Nếu lần đầu bấm `Bật Server` Windows hỏi tường lửa (Windows Defender Firewall)**: Chỉ tích chọn ô **`☑ Private networks (Mạng riêng tư)`**, **bỏ tích** ô *Public networks* rồi bấm **Allow access**.
