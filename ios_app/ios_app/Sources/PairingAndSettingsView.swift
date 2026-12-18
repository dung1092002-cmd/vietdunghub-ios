import SwiftUI
import UIKit
import AVFoundation
import UniformTypeIdentifiers

struct PairingAndSettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var lanInput: String = ""
    @State private var tsInput: String = ""
    @State private var pinInput: String = ""
    @State private var cloudKeyInput: String = ""
    @State private var driveLinkInput: String = ""

    @State private var showQrScanner: Bool = false
    @State private var showFileImporter: Bool = false
    @State private var isBusy: Bool = false
    @State private var alertText: String = ""
    @State private var showAlert: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                // 1. ENCRYPTED GOOGLE DRIVE UPDATE (WORKS WITHOUT PC TURNED ON!)
                Section("☁ Cập Nhật Bảo Mật Từ Google Drive (AES-256 + HMAC-SHA256 • Khi Tắt PC)") {
                    SecureField("Khóa Giải Mã Drive 24 ký tự (Tự nhận khi quét QR hoặc dán tay)", text: $cloudKeyInput)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onChange(of: cloudKeyInput) { newVal in
                            appState.cloudSyncKey = newVal.trimmingCharacters(in: .whitespacesAndNewlines)
                        }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("1. Chọn tệp vdhub_secure_update.vdupk từ App Tệp / Google Drive (Riêng tư 100%)", systemImage: "folder.fill.badge.gearshape")
                            .font(.subheadline.bold())
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)

                    TextField("Hoặc dán Link chia sẻ Google Drive của tệp .vdupk...", text: $driveLinkInput)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onChange(of: driveLinkInput) { newVal in
                            appState.driveShareUrl = newVal
                        }

                    Button {
                        isBusy = true
                        Task {
                            let res = await appState.downloadAndApplyEncryptedDriveUrl()
                            isBusy = false
                            switch res {
                            case .success(let msg): alertText = msg
                            case .failure(let err): alertText = err.localizedDescription
                            }
                            showAlert = true
                        }
                    } label: {
                        Label("2. Tải & Giải Mã Bản Cập Nhật Từ Link Google Drive", systemImage: "icloud.and.arrow.down.fill")
                    }
                    .disabled(isBusy || driveLinkInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if !appState.localState.lastCloudSyncSummary.isEmpty {
                        Text(appState.localState.lastCloudSyncSummary)
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }

                // 2. DIRECT PC CONNECTION & QR PAIRING
                Section("🖥 Kết Nối & Cập Nhật Trực Tiếp Qua Máy Tính (LAN / Tailscale)") {
                    HStack {
                        Circle()
                            .fill(appState.isConnected ? Color.green : Color.blue)
                            .frame(width: 12, height: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appState.isConnected ? "Đã kết nối PC: \(appState.pcName)" : "Đang chạy Độc lập 100% Offline")
                                .font(.headline)
                            Text(appState.activeRouteLabel)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button("Đồng bộ PC") {
                            Task { await appState.resolveBestRouteAndSync() }
                        }
                        .buttonStyle(.bordered)
                    }

                    Button {
                        showQrScanner = true
                    } label: {
                        Label("Quét Mã QR Trên Việt Dũng Hub PC (Nhận cả Khóa Drive + Kết nối PC)", systemImage: "qrcode.viewfinder")
                            .font(.subheadline.bold())
                    }
                    .buttonStyle(.borderedProminent)

                    if !appState.statusMessage.isEmpty {
                        Text(appState.statusMessage)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Nhập IP / PIN Thủ Công (Tùy chọn)") {
                    TextField("IP Wi-Fi LAN (VD: http://192.168.1.10:47890)", text: $lanInput)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("IP Tailscale 4G/5G (VD: http://100.x.x.x:47890)", text: $tsInput)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("Mã PIN 6 số dùng 1 lần", text: $pinInput)
                        .keyboardType(.numberPad)

                    Button("Ghép Đôi Thủ Công") {
                        isBusy = true
                        Task {
                            _ = await appState.pairWithPc(lan: lanInput, tailscale: tsInput, pin: pinInput)
                            cloudKeyInput = appState.cloudSyncKey
                            isBusy = false
                        }
                    }
                    .disabled(isBusy)
                }

                Section("Bảo Mật Trên iPad (Keychain & Face ID / Touch ID)") {
                    Toggle(isOn: $appState.requireBiometricLock) {
                        Label("Khóa App bằng Face ID / Touch ID", systemImage: "faceid")
                    }
                    Button(role: .destructive) {
                        appState.unpairAndWipeKeychain()
                    } label: {
                        Label("Hủy Ghép Đôi PC & Xóa Token Khỏi Keychain", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Cập Nhật Drive & Kết Nối PC")
            .onAppear {
                lanInput = appState.lanUrl
                tsInput = appState.tailscaleUrl
                cloudKeyInput = appState.cloudSyncKey
                driveLinkInput = appState.driveShareUrl
            }
            .sheet(isPresented: $showQrScanner) {
                QrScannerSheet { scanned in
                    showQrScanner = false
                    handleQrPayload(scanned)
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.data, .item],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url) {
                        switch appState.applyEncryptedVdupkData(data) {
                        case .success(let msg): alertText = msg
                        case .failure(let err): alertText = err.localizedDescription
                        }
                        showAlert = true
                    }
                case .failure(let err):
                    alertText = "Không mở được tệp: \(err.localizedDescription)"
                    showAlert = true
                }
            }
            .alert("Kết Quả Cập Nhật Bảo Mật", isPresented: $showAlert) {
                Button("Đóng", role: .cancel) {}
            } message: {
                Text(alertText)
            }
        }
    }

    private func handleQrPayload(_ raw: String) {
        guard let data = raw.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            appState.statusMessage = "Mã QR không hợp lệ."
            return
        }
        let lan = dict["l"] as? String ?? ""
        let ts = dict["t"] as? String ?? ""
        let pin = dict["p"] as? String ?? ""
        let ck = dict["k"] as? String ?? ""
        lanInput = lan
        tsInput = ts
        pinInput = pin
        if !ck.isEmpty {
            cloudKeyInput = ck
            appState.cloudSyncKey = ck
        }
        Task {
            _ = await appState.pairWithPc(lan: lan, tailscale: ts, pin: pin, scannedCloudKey: ck)
            cloudKeyInput = appState.cloudSyncKey
        }
    }
}

struct QrScannerSheet: UIViewControllerRepresentable {
    let onScanned: (String) -> Void

    func makeUIViewController(context: Context) -> QrScannerViewController {
        let vc = QrScannerViewController()
        vc.onScanned = onScanned
        return vc
    }

    func updateUIViewController(_ uiViewController: QrScannerViewController, context: Context) {}
}

final class QrScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onScanned: ((String) -> Void)?
    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var handled = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            output.metadataObjectTypes = [.qr]
        }

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.frame = view.bounds
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        previewLayer = preview

        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning { session.stopRunning() }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !handled,
              let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let val = obj.stringValue else { return }
        handled = true
        session.stopRunning()
        onScanned?(val)
    }
}
