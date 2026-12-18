import SwiftUI
import UIKit

struct RemoteDesktopView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var stream = MjpegStreamClient()

    @State private var selectedMonitor: Int = 0
    @State private var fps: Int = 15
    @State private var quality: Int = 60
    @State private var scale: Int = 75
    @State private var trackpadMode: Bool = false
    @State private var showKeyboardSheet: Bool = false
    @State private var showSystemSheet: Bool = false
    @State private var keyboardText: String = ""
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastDrag: CGPoint? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Top Control Strip
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button {
                            if stream.isStreaming { stream.stop() }
                            else { startStream() }
                        } label: {
                            Label(stream.isStreaming ? "Dừng (\(stream.fpsEstimate) FPS)" : "Xem Màn Hình",
                                  systemImage: stream.isStreaming ? "stop.fill" : "play.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(stream.isStreaming ? .red : .green)
                        .disabled(!appState.isConnected)

                        Picker("Màn hình", selection: $selectedMonitor) {
                            if appState.monitors.isEmpty {
                                Text("Màn hình 1").tag(0)
                            } else {
                                ForEach(appState.monitors) { m in
                                    Text(m.name).tag(m.index)
                                }
                            }
                        }
                        .pickerStyle(.menu)
                        .onChange(of: selectedMonitor) { _ in
                            if stream.isStreaming { startStream() }
                        }

                        Toggle(isOn: $trackpadMode) {
                            Label(trackpadMode ? "Trackpad" : "Chạm trực tiếp", systemImage: "hand.point.up.left")
                        }
                        .toggleStyle(.button)

                        Button { showKeyboardSheet = true } label: {
                            Label("Bàn phím", systemImage: "keyboard")
                        }
                        .buttonStyle(.bordered)

                        Button { showSystemSheet = true } label: {
                            Label("Hệ thống", systemImage: "power")
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .background(.ultraThinMaterial)

                // Live Screen Viewport
                GeometryReader { geo in
                    ZStack {
                        Color.black
                        if let frame = stream.currentFrame {
                            Image(uiImage: frame)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .scaleEffect(zoomScale)
                                .overlay(
                                    GeometryReader { imgGeo in
                                        Color.clear
                                            .contentShape(Rectangle())
                                            .onTapGesture { loc in
                                                guard !trackpadMode else { return }
                                                let nx = max(0, min(1, loc.x / max(1, imgGeo.size.width)))
                                                let ny = max(0, min(1, loc.y / max(1, imgGeo.size.height)))
                                                sendMouse(action: "click", nx: nx, ny: ny)
                                            }
                                            .onLongPressGesture(minimumDuration: 0.45) {
                                                sendMouse(action: "rclick")
                                            }
                                            .gesture(
                                                DragGesture(minimumDistance: 2)
                                                    .onChanged { val in
                                                        if trackpadMode {
                                                            if let prev = lastDrag {
                                                                let dx = (val.location.x - prev.x) * 1.6
                                                                let dy = (val.location.y - prev.y) * 1.6
                                                                sendMouse(action: "move_rel", dx: dx, dy: dy)
                                                            }
                                                            lastDrag = val.location
                                                        } else {
                                                            let nx = max(0, min(1, val.location.x / max(1, imgGeo.size.width)))
                                                            let ny = max(0, min(1, val.location.y / max(1, imgGeo.size.height)))
                                                            sendMouse(action: "move_abs", nx: nx, ny: ny)
                                                        }
                                                    }
                                                    .onEnded { _ in lastDrag = nil }
                                            )
                                    }
                                )
                                .gesture(
                                    MagnificationGesture()
                                        .onChanged { v in zoomScale = max(1.0, min(4.0, v)) }
                                )
                        } else {
                            VStack(spacing: 12) {
                                Image(systemName: "desktopcomputer")
                                    .font(.system(size: 48))
                                    .foregroundColor(.gray)
                                Text(appState.isConnected ? "Bấm 'Xem Màn Hình' để bắt đầu điều khiển \(appState.pcName)" : "Chưa kết nối PC — Vào tab 'Kết nối' để quét QR")
                                    .foregroundColor(.gray)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal)
                            }
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }

                // Quick Mouse + CAD/Windows Hotkeys Bar
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button("Chuột Trái") { sendMouse(action: "click") }.buttonStyle(.borderedProminent)
                        Button("Nhấp Đúp") { sendMouse(action: "dblclick") }.buttonStyle(.bordered)
                        Button("Chuột Phải") { sendMouse(action: "rclick") }.buttonStyle(.bordered)
                        Button("Cuộn ▲") { sendMouse(action: "scroll", wheel: 240) }.buttonStyle(.bordered)
                        Button("Cuộn ▼") { sendMouse(action: "scroll", wheel: -240) }.buttonStyle(.bordered)
                        Divider().frame(height: 22)
                        Button("Esc") { sendHotkey("ESC") }.buttonStyle(.bordered)
                        Button("Ctrl+S") { sendHotkey("CTRL+S") }.buttonStyle(.bordered)
                        Button("Ctrl+Z") { sendHotkey("CTRL+Z") }.buttonStyle(.bordered)
                        Button("Alt+Tab") { sendHotkey("ALT+TAB") }.buttonStyle(.bordered)
                        Button("Win+D") { sendHotkey("WIN+D") }.buttonStyle(.bordered)
                        Button("Enter") { sendHotkey("ENTER") }.buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .background(.ultraThinMaterial)
            }
            .navigationTitle("Điều Khiển Máy Tính")
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear { stream.stop() }
            .sheet(isPresented: $showKeyboardSheet) { keyboardSheet }
            .sheet(isPresented: $showSystemSheet) { systemSheet }
        }
    }

    private var keyboardSheet: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Text("Nhập văn bản tiếng Việt / tiếng Anh để gõ trực tiếp lên PC:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                TextEditor(text: $keyboardText)
                    .frame(height: 120)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.4)))
                HStack {
                    Button("Gửi & Gõ lên PC") {
                        let txt = keyboardText
                        keyboardText = ""
                        Task {
                            await ApiClient.postSignedJson(baseUrl: appState.activeBaseUrl, path: "/api/v1/remote/keyboard", token: appState.authToken, hmacSecret: appState.hmacSecret, payload: ["text": txt])
                        }
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Backspace") { sendHotkey("BACKSPACE") }.buttonStyle(.bordered)
                    Button("Enter") { sendHotkey("ENTER") }.buttonStyle(.bordered)
                }
                Spacer()
            }
            .padding()
            .navigationTitle("Bàn Phím Từ Xa")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Đóng") { showKeyboardSheet = false }
                }
            }
        }
    }

    private var systemSheet: some View {
        NavigationStack {
            List {
                Section("Âm thanh & Media") {
                    HStack {
                        Button("🔉 Giảm") { sendSystem("vol_down") }.buttonStyle(.bordered)
                        Button("🔊 Tăng") { sendSystem("vol_up") }.buttonStyle(.bordered)
                        Button("🔇 Tắt tiếng") { sendSystem("vol_mute") }.buttonStyle(.bordered)
                        Button("⏯ Play/Pause") { sendSystem("media_play") }.buttonStyle(.bordered)
                    }
                }
                Section("Đồng bộ Clipboard 2 chiều") {
                    Button("📋 Gửi Clipboard iPad → PC") {
                        let txt = UIPasteboard.general.string ?? ""
                        Task {
                            await ApiClient.postSignedJson(baseUrl: appState.activeBaseUrl, path: "/api/v1/remote/clipboard", token: appState.authToken, hmacSecret: appState.hmacSecret, payload: ["text": txt])
                        }
                    }
                    Button("📥 Lấy Clipboard PC → iPad") {
                        Task {
                            if let txt = await ApiClient.getClipboard(baseUrl: appState.activeBaseUrl, token: appState.authToken) {
                                UIPasteboard.general.string = txt
                            }
                        }
                    }
                }
                Section("Nguồn máy tính") {
                    Button("🔒 Khóa màn hình Windows") { sendSystem("lock") }
                    Button("🌙 Ngủ (Sleep)") { sendSystem("sleep") }
                    Button("⏻ Hẹn tắt máy (60 giây)", role: .destructive) { sendSystem("shutdown_60") }
                    Button("↩ Hủy lệnh tắt máy") { sendSystem("cancel_shutdown") }
                }
            }
            .navigationTitle("Điều Khiển Hệ Thống")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Đóng") { showSystemSheet = false }
                }
            }
        }
    }

    private func startStream() {
        stream.start(baseUrl: appState.activeBaseUrl, token: appState.authToken, monitor: selectedMonitor, fps: fps, quality: quality, scale: scale)
    }

    private func sendMouse(action: String, nx: Double = -1, ny: Double = -1, dx: Double = 0, dy: Double = 0, wheel: Int = 0) {
        guard appState.isConnected else { return }
        Task {
            await ApiClient.postSignedJson(
                baseUrl: appState.activeBaseUrl,
                path: "/api/v1/remote/mouse",
                token: appState.authToken,
                hmacSecret: appState.hmacSecret,
                payload: ["action": action, "monitor": selectedMonitor, "nx": nx, "ny": ny, "dx": dx, "dy": dy, "wheel": wheel]
            )
        }
    }

    private func sendHotkey(_ combo: String) {
        guard appState.isConnected else { return }
        Task {
            await ApiClient.postSignedJson(baseUrl: appState.activeBaseUrl, path: "/api/v1/remote/hotkey", token: appState.authToken, hmacSecret: appState.hmacSecret, payload: ["combo": combo])
        }
    }

    private func sendSystem(_ cmd: String) {
        guard appState.isConnected else { return }
        Task {
            await ApiClient.postSignedJson(baseUrl: appState.activeBaseUrl, path: "/api/v1/remote/system", token: appState.authToken, hmacSecret: appState.hmacSecret, payload: ["command": cmd])
        }
    }
}
