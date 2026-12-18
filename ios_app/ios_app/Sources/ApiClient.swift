import Foundation
import CryptoKit

struct PairResponse: Codable {
    let ok: Bool
    let token: String?
    let hmacSecret: String?
    let cloudKey: String?
    let pcName: String?
    let lanUrl: String?
    let tailscaleUrl: String?
    let error: String?
}

struct MonitorInfo: Codable, Identifiable {
    let index: Int
    let name: String
    let width: Int
    let height: Int
    let primary: Bool
    var id: Int { index }
}

struct PcStatusResponse: Codable {
    let ok: Bool
    let pcName: String?
    let monitors: [MonitorInfo]?
    let otaVersion: String?
    let masteredWords: Int?
}

struct VocabCardItem: Codable, Identifiable {
    let term: String
    let ipa: String
    let pos: String
    let cefr: String
    let meaningVi: String
    let exampleEn: String
    let exampleVi: String
    var mastered: Bool
    var id: String { term }
}

struct PaperGlossaryItem: Codable, Identifiable {
    let term: String
    let meaningVi: String
    var id: String { term }
}

struct ScientificPaperItem: Codable, Identifiable {
    let id: String
    let category: String
    let titleEn: String
    let titleVi: String
    let journal: String
    let paragraphsEn: [String]
    let paragraphsVi: [String]
    let glossary: [PaperGlossaryItem]
}

struct EngineeringLessonItem: Codable, Identifiable {
    let id: String
    let day: Int
    let title: String
    let goal: String
    let source: String
    let theory: String
    var completed: Bool
}

struct LearningBundleResponse: Codable {
    let ok: Bool
    let day: Int?
    let masteredCount: Int?
    let vocab: [VocabCardItem]?
    let papers: [ScientificPaperItem]?
    let machineLessons: [EngineeringLessonItem]?
    let moldLessons: [EngineeringLessonItem]?
}

struct DictSenseItem: Codable, Identifiable {
    let pos: String
    let definitionEn: String
    let meaningVi: String
    let exampleEn: String
    let exampleVi: String
    var id: String { pos + definitionEn }
}

struct DictEntryItem: Codable {
    let headword: String
    let ukIpa: String
    let usIpa: String
    let pos: String
    let cefr: String
    let senses: [DictSenseItem]
}

struct DictSuggestionItem: Codable, Identifiable {
    let word: String
    let ipa: String
    let meaningVi: String
    var id: String { word }
}

struct DictLookupResponse: Codable {
    let ok: Bool
    let query: String?
    let entry: DictEntryItem?
    let suggestions: [DictSuggestionItem]?
}

struct OtaModuleInfo: Codable, Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let version: String
}

struct OtaManifestResponse: Codable {
    let ok: Bool
    let manifestVersion: String?
    let modules: [OtaModuleInfo]?
}

struct ClipboardResponse: Codable {
    let ok: Bool
    let text: String?
}

enum ApiClient {
    static func computeHmacSha256Hex(secret: String, data: Data) -> String {
        let key = SymmetricKey(data: Data(secret.utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: data, using: key)
        return mac.map { String(format: "%02x", $0) }.joined()
    }

    static func computeRequestSignature(secret: String, method: String, path: String, timestamp: String, bodyString: String) -> String {
        let normalizedPath = path.split(separator: "?").first.map(String.init) ?? path
        let canonical = "\(method.uppercased())\n\(normalizedPath)\n\(timestamp)\n\(bodyString)"
        return computeHmacSha256Hex(secret: secret, data: Data(canonical.utf8))
    }

    static func ping(baseUrl: String, timeout: TimeInterval) async -> Bool {
        guard let url = URL(string: cleanBase(baseUrl) + "/api/v1/ping") else { return false }
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = "GET"
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            return (resp as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    static func pair(baseUrl: String, pin: String, deviceName: String) async -> PairResponse? {
        guard let url = URL(string: cleanBase(baseUrl) + "/api/v1/pair") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 5.0)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: String] = ["pin": pin, "deviceName": deviceName]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            return try JSONDecoder().decode(PairResponse.self, from: data)
        } catch {
            return nil
        }
    }

    static func fetchStatus(baseUrl: String, token: String) async -> PcStatusResponse? {
        await getJson(baseUrl: baseUrl, path: "/api/v1/status", token: token)
    }

    static func fetchLearningBundle(baseUrl: String, token: String, day: Int) async -> LearningBundleResponse? {
        await getJson(baseUrl: baseUrl, path: "/api/v1/learning/bundle?day=\(day)", token: token)
    }

    static func lookupDictionary(baseUrl: String, token: String, query: String) async -> DictLookupResponse? {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        return await getJson(baseUrl: baseUrl, path: "/api/v1/learning/dict?q=\(encoded)", token: token)
    }

    static func fetchOtaManifest(baseUrl: String, token: String) async -> OtaManifestResponse? {
        await getJson(baseUrl: baseUrl, path: "/api/v1/ota/manifest", token: token)
    }

    static func getClipboard(baseUrl: String, token: String) async -> String? {
        let res: ClipboardResponse? = await getJson(baseUrl: baseUrl, path: "/api/v1/remote/clipboard", token: token)
        return res?.text
    }

    /// Downloads an OTA module HTML payload and cryptographically verifies its `X-VDHub-Ota-Sig` HMAC-SHA256 signature
    /// BEFORE allowing `WKWebView` to execute a single byte of HTML/JS.
    static func fetchVerifiedOtaHtml(baseUrl: String, token: String, hmacSecret: String, moduleId: String) async -> Result<String, Error> {
        let path = "/api/v1/ota/module/\(moduleId)"
        guard let url = URL(string: cleanBase(baseUrl) + path) else {
            return .failure(NSError(domain: "VDHub", code: -1, userInfo: [NSLocalizedDescriptionKey: "URL không hợp lệ."]))
        }
        var req = URLRequest(url: url, timeoutInterval: 8.0)
        req.httpMethod = "GET"
        req.setValue(token, forHTTPHeaderField: "X-VDHub-Token")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                return .failure(NSError(domain: "VDHub", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không tải được gói OTA từ PC."]))
            }
            let serverSig = (http.value(forHTTPHeaderField: "X-VDHub-Ota-Sig") ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let expectedSig = computeHmacSha256Hex(secret: hmacSecret, data: data).lowercased()
            guard !hmacSecret.isEmpty, !serverSig.isEmpty, serverSig == expectedSig else {
                return .failure(NSError(domain: "VDHubSecurity", code: 401, userInfo: [
                    NSLocalizedDescriptionKey: "CẢNH BÁO BẢO MẬT: Chữ ký HMAC-SHA256 của gói OTA không khớp! Đã chặn thực thi để chống chèn mã độc."
                ]))
            }
            let html = String(data: data, encoding: .utf8) ?? ""
            return .success(html)
        } catch {
            return .failure(error)
        }
    }

    static func postSignedJson(baseUrl: String, path: String, token: String, hmacSecret: String, payload: [String: Any]) async {
        guard let url = URL(string: cleanBase(baseUrl) + path),
              let bodyData = try? JSONSerialization.data(withJSONObject: payload),
              let bodyStr = String(data: bodyData, encoding: .utf8) else { return }

        let ts = String(Int(Date().timeIntervalSince1970))
        let sig = computeRequestSignature(secret: hmacSecret, method: "POST", path: path, timestamp: ts, bodyString: bodyStr)

        var req = URLRequest(url: url, timeoutInterval: 5.0)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "X-VDHub-Token")
        req.setValue(ts, forHTTPHeaderField: "X-VDHub-Ts")
        req.setValue(sig, forHTTPHeaderField: "X-VDHub-Sig")
        req.httpBody = bodyData
        _ = try? await URLSession.shared.data(for: req)
    }

    private static func getJson<T: Decodable>(baseUrl: String, path: String, token: String) async -> T? {
        guard let url = URL(string: cleanBase(baseUrl) + path) else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 10.0)
        req.httpMethod = "GET"
        req.setValue(token, forHTTPHeaderField: "X-VDHub-Token")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            return nil
        }
    }

    static func cleanBase(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        if !s.hasPrefix("http://") && !s.hasPrefix("https://") { s = "http://" + s }
        return s
    }
}
