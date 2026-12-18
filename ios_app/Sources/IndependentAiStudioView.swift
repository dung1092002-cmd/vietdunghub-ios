import SwiftUI

struct AiChatMessage: Codable, Identifiable {
    let id: String
    let role: String // "user" or "assistant"
    let mode: String
    let text: String
    let timestamp: Date
}

enum AiProviderType: String, CaseIterable, Identifiable {
    case gemini = "Google Gemini (Trực tiếp)"
    case openai = "OpenAI / Tương thích (GPT, DeepSeek, Groq)"
    var id: String { rawValue }
}

/// 100% Standalone AI Studio on iPad / iPhone — connects directly to Gemini or OpenAI-compatible APIs
/// WITHOUT needing the Windows PC turned on! API Keys are encrypted inside Apple Hardware Keychain.
struct IndependentAiStudioView: View {
    @State private var provider: AiProviderType = UserDefaults.standard.string(forKey: "vdhub_ai_provider") == "openai" ? .openai : .gemini
    @State private var apiKeyInput: String = KeychainHelper.read(key: "vdhub_standalone_ai_key")
    @State private var modelName: String = UserDefaults.standard.string(forKey: "vdhub_ai_model") ?? "gemini-2.5-flash"
    @State private var customEndpoint: String = UserDefaults.standard.string(forKey: "vdhub_ai_endpoint") ?? "https://api.openai.com/v1/chat/completions"

    @State private var selectedMode: Int = 0
    @State private var promptInput: String = ""
    @State private var isSending: Bool = false
    @State private var showKeyConfig: Bool = false
    @State private var messages: [AiChatMessage] = []

    private let modeTitles = [
        "1. Chấm Writing IELTS",
        "2. Gia Sư Tiếng Anh",
        "3. Cố Vấn Cơ Khí/Khuôn",
        "4. Chat AI Tự Do"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Chế độ AI", selection: $selectedMode) {
                    ForEach(0..<modeTitles.count, id: \.self) { i in
                        Text(modeTitles[i]).tag(i)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                if apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    HStack {
                        Image(systemName: "key.fill").foregroundColor(.orange)
                        Text("Chưa nhập API Key AI riêng — Bấm 'Cài đặt API Key' ở góc phải để dùng AI độc lập khi tắt PC.")
                            .font(.caption)
                        Spacer()
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.15))
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if messages.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("🤖 AI Gia Sư & Cố Vấn Kỹ Thuật Độc Lập Trên iPad")
                                        .font(.headline)
                                    Text("• Hoạt động 100% độc lập qua Wi-Fi / 4G kể cả khi KHÔNG bật máy tính.\n• Hỗ trợ Google Gemini (miễn phí API Key tại aistudio.google.com) hoặc OpenAI / DeepSeek / Groq.\n• API Key được mã hóa an toàn trong chip bảo mật iOS Keychain.")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.secondarySystemBackground))
                                .cornerRadius(14)
                            }

                            ForEach(messages) { m in
                                VStack(alignment: m.role == "user" ? .trailing : .leading, spacing: 4) {
                                    Text(m.role == "user" ? "Bạn • \(m.mode)" : "AI Việt Dũng Hub")
                                        .font(.caption2.bold())
                                        .foregroundColor(.secondary)
                                    Text(m.text)
                                        .padding(12)
                                        .background(m.role == "user" ? Color.blue.opacity(0.18) : Color(.secondarySystemBackground))
                                        .cornerRadius(14)
                                        .textSelection(.enabled)
                                }
                                .frame(maxWidth: .infinity, alignment: m.role == "user" ? .trailing : .leading)
                                .id(m.id)
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }

                Divider()
                HStack(alignment: .bottom, spacing: 10) {
                    TextField(placeholderForMode, text: $promptInput, axis: .vertical)
                        .lineLimit(1...5)
                        .textFieldStyle(.roundedBorder)

                    Button {
                        sendToAi()
                    } label: {
                        if isSending {
                            ProgressView()
                        } else {
                            Image(systemName: "paperplane.fill")
                                .font(.title3)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isSending || promptInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(12)
                .background(.ultraThinMaterial)
            }
            .navigationTitle("AI Riêng (Độc Lập 100%)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !messages.isEmpty {
                        Button("Xóa chat", role: .destructive) {
                            messages.removeAll()
                            saveHistory()
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showKeyConfig = true
                    } label: {
                        Label("Cài đặt API Key", systemImage: "key.radiowaves.forward.fill")
                    }
                }
            }
            .onAppear { loadHistory() }
            .sheet(isPresented: $showKeyConfig) { aiConfigSheet }
        }
    }

    private var placeholderForMode: String {
        switch selectedMode {
        case 0: return "Dán bài viết IELTS Writing Task 1 / Task 2 để AI chấm Band & sửa chi tiết..."
        case 1: return "Nhập câu tiếng Anh, từ vựng hoặc đoạn văn cần giải thích sâu..."
        case 2: return "Hỏi công thức dung sai, chọn vật liệu SKD11/S45C, kết cấu JIG/Khuôn..."
        default: return "Nhập câu hỏi bất kỳ cho AI..."
        }
    }

    private var systemInstructionForMode: String {
        switch selectedMode {
        case 0:
            return "Bạn là Giám khảo IELTS Writing chuẩn Cambridge. Hãy chấm điểm chi tiết theo 4 tiêu chí (Task Response, Coherence & Cohesion, Lexical Resource, Grammatical Range & Accuracy), chỉ ra từng lỗi sai kèm cách sửa, và viết 1 bài mẫu Band 7.5+ rõ ràng bằng tiếng Việt kết hợp tiếng Anh."
        case 1:
            return "Bạn là Gia sư Tiếng Anh học thuật Cambridge & Oxford. Hãy giải thích từ vựng kèm phiên âm IPA, cấu trúc ngữ pháp, sắc thái nghĩa và ví dụ thực tế ngắn gọn, dễ hiểu."
        case 2:
            return "Bạn là Kỹ sư trưởng Thiết kế Máy, Đồ gá JIG & Khuôn ép nhựa (chuẩn JIS / Misumi / Futaba / CATIA V5 / AutoCAD). Hãy trả lời chính xác công thức, vật liệu, dung sai lắp ghép và kinh nghiệm thực chiến tại xưởng."
        default:
            return "Bạn là Trợ lý AI cá nhân thông minh trong ứng dụng Việt Dũng Hub trên iPad. Hãy trả lời rõ ràng, chính xác và súc tích bằng tiếng Việt."
        }
    }

    private var aiConfigSheet: some View {
        NavigationStack {
            Form {
                Section("Chọn Nhà Cung Cấp AI Trực Tiếp Trên iPad") {
                    Picker("Nguồn AI", selection: $provider) {
                        ForEach(AiProviderType.allCases) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    .onChange(of: provider) { newVal in
                        if newVal == .gemini && !modelName.contains("gemini") {
                            modelName = "gemini-2.5-flash"
                        } else if newVal == .openai && modelName.contains("gemini") {
                            modelName = "gpt-4o-mini"
                        }
                    }
                }

                Section("Khóa API (Lưu mã hóa trong Apple Keychain)") {
                    SecureField("Dán API Key (AIza... hoặc sk-...)", text: $apiKeyInput)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("Tên Model (VD: gemini-2.5-flash, gpt-4o-mini, deepseek-chat)", text: $modelName)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    if provider == .openai {
                        TextField("Endpoint URL", text: $customEndpoint)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                }

                Section("Hướng dẫn lấy API Key miễn phí") {
                    Text("• Google Gemini miễn phí: Truy cập https://aistudio.google.com/apikey trên Safari iPad -> bấm 'Create API Key' -> dán vào ô trên.\n• Khóa chỉ lưu duy nhất trong chip bảo mật Keychain trên iPad này, hoạt động mọi nơi không cần bật máy tính.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Cấu Hình AI Độc Lập")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu Keychain") {
                        KeychainHelper.save(key: "vdhub_standalone_ai_key", value: apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines))
                        UserDefaults.standard.set(provider == .openai ? "openai" : "gemini", forKey: "vdhub_ai_provider")
                        UserDefaults.standard.set(modelName.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "vdhub_ai_model")
                        UserDefaults.standard.set(customEndpoint.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "vdhub_ai_endpoint")
                        showKeyConfig = false
                    }
                }
            }
        }
    }

    private func sendToAi() {
        let userText = promptInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !userText.isEmpty else { return }
        guard !key.isEmpty else {
            showKeyConfig = true
            return
        }

        let modeName = modeTitles[selectedMode]
        let sysPrompt = systemInstructionForMode
        messages.append(AiChatMessage(id: UUID().uuidString, role: "user", mode: modeName, text: userText, timestamp: Date()))
        promptInput = ""
        isSending = true
        saveHistory()

        Task {
            let reply = await callAiDirect(provider: provider, apiKey: key, model: modelName, endpoint: customEndpoint, systemPrompt: sysPrompt, userPrompt: userText)
            await MainActor.run {
                messages.append(AiChatMessage(id: UUID().uuidString, role: "assistant", mode: modeName, text: reply, timestamp: Date()))
                isSending = false
                saveHistory()
            }
        }
    }

    private func callAiDirect(provider: AiProviderType, apiKey: String, model: String, endpoint: String, systemPrompt: String, userPrompt: String) async -> String {
        do {
            if provider == .gemini {
                let m = model.isEmpty ? "gemini-2.5-flash" : model
                guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(m):generateContent?key=\(apiKey)") else {
                    return "URL Gemini không hợp lệ."
                }
                var req = URLRequest(url: url, timeoutInterval: 45)
                req.httpMethod = "POST"
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                let body: [String: Any] = [
                    "systemInstruction": ["parts": [["text": systemPrompt]]],
                    "contents": [["role": "user", "parts": [["text": userPrompt]]]],
                    "generationConfig": ["temperature": 0.4]
                ]
                req.httpBody = try JSONSerialization.data(withJSONObject: body)
                let (data, resp) = try await URLSession.shared.data(for: req)
                guard let http = resp as? HTTPURLResponse else { return "Không nhận được phản hồi mạng." }
                if http.statusCode != 200 {
                    let rawErr = String(data: data, encoding: .utf8) ?? ""
                    return "Lỗi Gemini API (HTTP \(http.statusCode)): \(rawErr)"
                }
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let cands = json["candidates"] as? [[String: Any]],
                   let content = cands.first?["content"] as? [String: Any],
                   let parts = content["parts"] as? [[String: Any]],
                   let text = parts.first?["text"] as? String {
                    return text
                }
                return "Không đọc được nội dung trả về từ Gemini."
            } else {
                guard let url = URL(string: endpoint) else { return "Endpoint URL không hợp lệ." }
                var req = URLRequest(url: url, timeoutInterval: 45)
                req.httpMethod = "POST"
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                let body: [String: Any] = [
                    "model": model.isEmpty ? "gpt-4o-mini" : model,
                    "messages": [
                        ["role": "system", "content": systemPrompt],
                        ["role": "user", "content": userPrompt]
                    ],
                    "temperature": 0.4
                ]
                req.httpBody = try JSONSerialization.data(withJSONObject: body)
                let (data, resp) = try await URLSession.shared.data(for: req)
                guard let http = resp as? HTTPURLResponse else { return "Không nhận được phản hồi mạng." }
                if http.statusCode != 200 {
                    let rawErr = String(data: data, encoding: .utf8) ?? ""
                    return "Lỗi AI API (HTTP \(http.statusCode)): \(rawErr)"
                }
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let choices = json["choices"] as? [[String: Any]],
                   let msg = choices.first?["message"] as? [String: Any],
                   let text = msg["content"] as? String {
                    return text
                }
                return "Không đọc được phản hồi từ OpenAI-compatible API."
            }
        } catch {
            return "Lỗi kết nối mạng trên iPad: \(error.localizedDescription)"
        }
    }

    private var historyUrl: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("vdhub_standalone_ai_history.json")
    }

    private func saveHistory() {
        let recent = Array(messages.suffix(60))
        if let data = try? JSONEncoder().encode(recent) {
            try? data.write(to: historyUrl, options: [.atomic, .completeFileProtection])
        }
    }

    private func loadHistory() {
        if let data = try? Data(contentsOf: historyUrl),
           let saved = try? JSONDecoder().decode([AiChatMessage].self, from: data) {
            messages = saved
        }
    }
}
