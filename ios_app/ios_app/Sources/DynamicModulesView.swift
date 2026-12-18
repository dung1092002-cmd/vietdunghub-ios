import SwiftUI
import WebKit

struct DynamicModulesView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationStack {
            List {
                Section("Tính Năng Mở Rộng Cập Nhật Từ Máy Tính (Đã Ký Số HMAC-SHA256)") {
                    if appState.otaModules.isEmpty {
                        Text("Bấm 'Cập nhật từ PC' để tải các chức năng mở rộng đã ký bảo mật từ Việt Dũng Hub PC.")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(appState.otaModules) { mod in
                            NavigationLink {
                                OtaModuleRunnerView(module: mod)
                            } label: {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(mod.title).font(.headline)
                                        Text("\(mod.subtitle) • v\(mod.version) • ✓ HMAC-256")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: mod.icon)
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Mở Rộng & Update OTA")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await appState.refreshOtaModules() }
                    } label: {
                        Label("Cập nhật từ PC", systemImage: "arrow.down.circle")
                    }
                    .disabled(!appState.isConnected)
                }
            }
        }
    }
}

struct OtaModuleRunnerView: View {
    @EnvironmentObject var appState: AppState
    let module: OtaModuleInfo
    @State private var verifiedHtml: String?
    @State private var securityError: String?

    var body: some View {
        Group {
            if let err = securityError {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 52))
                        .foregroundColor(.red)
                    Text("Đã Chặn Gói OTA Không An Toàn")
                        .font(.title3.bold())
                    Text(err)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
            } else if let html = verifiedHtml {
                SandboxedOtaWebView(
                    baseUrl: appState.activeBaseUrl,
                    token: appState.authToken,
                    hmacSecret: appState.hmacSecret,
                    verifiedHtml: html
                )
            } else {
                ProgressView("Đang xác thực chữ ký HMAC-SHA256 từ PC...")
            }
        }
        .navigationTitle(module.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let res = await ApiClient.fetchVerifiedOtaHtml(
                baseUrl: appState.activeBaseUrl,
                token: appState.authToken,
                hmacSecret: appState.hmacSecret,
                moduleId: module.id
            )
            switch res {
            case .success(let html):
                verifiedHtml = html
            case .failure(let err):
                securityError = err.localizedDescription
            }
        }
    }
}

/// Strictly sandboxed WKWebView:
/// 1. Only executes HTML whose HMAC-SHA256 signature was verified in Swift CryptoKit.
/// 2. Routes `window.vdhubPost` through native Swift HMAC signing (never exposes `hmacSecret` to JavaScript!).
/// 3. Blocks all navigation to external domains via `WKNavigationDelegate`.
struct SandboxedOtaWebView: UIViewRepresentable {
    let baseUrl: String
    let token: String
    let hmacSecret: String
    let verifiedHtml: String

    func makeCoordinator() -> Coordinator {
        Coordinator(baseUrl: baseUrl, token: token, hmacSecret: hmacSecret)
    }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        let clean = ApiClient.cleanBase(baseUrl)
        cfg.userContentController.add(context.coordinator, name: "vdhubSignedPost")

        // Note: `hmacSecret` is NEVER injected into JavaScript! Signed POSTs go through native Swift message handler.
        let js = """
        window.vdhubApi = function(path) {
            return fetch('\(clean)' + path, { headers: { 'X-VDHub-Token': '\(token)' } }).then(r => r.json());
        };
        window.vdhubPost = function(path, body) {
            window.webkit.messageHandlers.vdhubSignedPost.postMessage({ path: path, body: body || {} });
            return Promise.resolve({ ok: true });
        };
        """
        cfg.userContentController.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let web = WKWebView(frame: .zero, configuration: cfg)
        web.navigationDelegate = context.coordinator
        web.loadHTMLString(verifiedHtml, baseURL: URL(string: clean))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let baseUrl: String
        let token: String
        let hmacSecret: String

        init(baseUrl: String, token: String, hmacSecret: String) {
            self.baseUrl = baseUrl
            self.token = token
            self.hmacSecret = hmacSecret
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "vdhubSignedPost",
                  let dict = message.body as? [String: Any],
                  let path = dict["path"] as? String,
                  let body = dict["body"] as? [String: Any] else { return }
            Task {
                await ApiClient.postSignedJson(baseUrl: baseUrl, path: path, token: token, hmacSecret: hmacSecret, payload: body)
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url {
                let cleanHost = URL(string: ApiClient.cleanBase(baseUrl))?.host
                if url.scheme == "about" || url.host == cleanHost {
                    decisionHandler(.allow)
                    return
                }
            }
            decisionHandler(.cancel)
        }
    }
}
