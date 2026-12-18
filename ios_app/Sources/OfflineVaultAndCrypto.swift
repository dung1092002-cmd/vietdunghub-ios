import Foundation
import CryptoKit
import CommonCrypto

// =========================================================================
// 1. STANDALONE SEED & CLOUD SYNC MODELS
// =========================================================================
struct StandaloneDayVocab: Codable {
    let day: Int
    var words: [VocabCardItem]
}

struct StandaloneSeedBundle: Codable {
    let version: String
    var vocabDays: [StandaloneDayVocab]
    var papers: [ScientificPaperItem]
    var machineLessons: [EngineeringLessonItem]
    var moldLessons: [EngineeringLessonItem]
}

struct CloudSyncPayload: Codable {
    let format: String
    let deviceId: String?
    let seq: Int
    let exportedAtUnix: Int
    let pcName: String
    let expenses: [PersonalExpenseItem]?
    let deletedExpenseIds: [String]?
    let masteredTerms: [String]?
    let completedLessons: [String]?
    let papers: [ScientificPaperItem]?
}

struct SyncAuditEntry: Codable, Identifiable {
    let id: String
    let timestamp: Date
    let source: String
    let summary: String
    let ok: Bool
}

struct LocalUserProgressState: Codable {
    var masteredTerms: Set<String> = []
    var completedLessonIds: Set<String> = []
    var expenses: [PersonalExpenseItem] = []
    var deletedExpenseIds: Set<String> = []
    var localSeq: Int = 0
    var peerLastSeenSeq: [String: Int] = [:]
    var lastAppliedCloudSeq: Int = 0
    var lastCloudSyncSummary: String = ""
    var auditLog: [SyncAuditEntry] = []

    enum CodingKeys: String, CodingKey {
        case masteredTerms, completedLessonIds, expenses, deletedExpenseIds
        case localSeq, peerLastSeenSeq, lastAppliedCloudSeq, lastCloudSyncSummary, auditLog
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        masteredTerms = (try? c.decode(Set<String>.self, forKey: .masteredTerms)) ?? []
        completedLessonIds = (try? c.decode(Set<String>.self, forKey: .completedLessonIds)) ?? []
        expenses = (try? c.decode([PersonalExpenseItem].self, forKey: .expenses)) ?? []
        deletedExpenseIds = (try? c.decode(Set<String>.self, forKey: .deletedExpenseIds)) ?? []
        localSeq = (try? c.decode(Int.self, forKey: .localSeq)) ?? 0
        peerLastSeenSeq = (try? c.decode([String: Int].self, forKey: .peerLastSeenSeq)) ?? [:]
        lastAppliedCloudSeq = (try? c.decode(Int.self, forKey: .lastAppliedCloudSeq)) ?? 0
        lastCloudSyncSummary = (try? c.decode(String.self, forKey: .lastCloudSyncSummary)) ?? ""
        auditLog = (try? c.decode([SyncAuditEntry].self, forKey: .auditLog)) ?? []
    }
}

// =========================================================================
// 2. 51,177-WORD OFFLINE CAMBRIDGE BILINGUAL DICTIONARY ENGINE
// =========================================================================
final class OfflineCambridgeDictionary {
    static let shared = OfflineCambridgeDictionary()

    private struct RawRecord {
        let headword: String
        let lower: String
        let ukIpa: String
        let pos: String
        let cefr: String
        let rawSenses: String
    }

    private var records: [RawRecord] = []
    private var exactMap: [String: Int] = [:]
    private var isLoaded = false
    private let lock = NSLock()

    func preloadInBackground() {
        DispatchQueue.global(qos: .userInitiated).async {
            self.ensureLoaded()
        }
    }

    func ensureLoaded() {
        lock.lock()
        defer { lock.unlock() }
        guard !isLoaded else { return }
        isLoaded = true

        guard let url = Bundle.main.url(forResource: "cambridge_bilingual_51k", withExtension: "tsv"),
              let content = try? String(contentsOf: url, encoding: .utf8) else { return }

        let lines = content.components(separatedBy: .newlines)
        records.reserveCapacity(52000)
        for line in lines {
            if line.isEmpty || line.hasPrefix("#") { continue }
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false)
            if cols.count < 5 { continue }
            let word = String(cols[0])
            let lower = word.lowercased()
            let rec = RawRecord(
                headword: word,
                lower: lower,
                ukIpa: String(cols[1]),
                pos: String(cols[2]),
                cefr: String(cols[3]),
                rawSenses: String(cols[4])
            )
            let idx = records.count
            records.append(rec)
            if exactMap[lower] == nil {
                exactMap[lower] = idx
            }
        }
    }

    func lookupOffline(query: String) -> DictLookupResponse {
        ensureLoaded()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)
        let lower = q.lowercased()
        guard !lower.isEmpty else {
            return DictLookupResponse(ok: true, query: q, entry: nil, suggestions: [])
        }

        var matchedIdx = exactMap[lower]
        // Basic English morphological stemming (-s, -es, -ies, -ed, -ing)
        if matchedIdx == nil {
            let candidates = stemCandidates(lower)
            for c in candidates {
                if let hit = exactMap[c] {
                    matchedIdx = hit
                    break
                }
            }
        }

        var entry: DictEntryItem? = nil
        if let idx = matchedIdx {
            entry = parseEntry(records[idx])
        }

        // Prefix suggestions (web-style live autocomplete)
        var suggestions: [DictSuggestionItem] = []
        for rec in records {
            if rec.lower.hasPrefix(lower) {
                let shortVi = extractFirstMeaningVi(rec.rawSenses)
                suggestions.append(DictSuggestionItem(word: rec.headword, ipa: rec.ukIpa, meaningVi: shortVi))
                if suggestions.count >= 12 { break }
            }
        }

        return DictLookupResponse(ok: true, query: q, entry: entry, suggestions: suggestions)
    }

    private func stemCandidates(_ w: String) -> [String] {
        var out: [String] = []
        if w.hasSuffix("ies"), w.count > 4 { out.append(String(w.dropLast(3)) + "y") }
        if w.hasSuffix("es"), w.count > 3 { out.append(String(w.dropLast(2))) }
        if w.hasSuffix("s"), w.count > 2 { out.append(String(w.dropLast(1))) }
        if w.hasSuffix("ied"), w.count > 4 { out.append(String(w.dropLast(3)) + "y") }
        if w.hasSuffix("ed"), w.count > 3 {
            out.append(String(w.dropLast(2)))
            out.append(String(w.dropLast(1)))
        }
        if w.hasSuffix("ing"), w.count > 4 {
            let base = String(w.dropLast(3))
            out.append(base)
            out.append(base + "e")
        }
        return out
    }

    private func extractFirstMeaningVi(_ raw: String) -> String {
        let firstBlock = raw.components(separatedBy: "\u{2016}").first ?? raw
        let parts = firstBlock.components(separatedBy: "\u{00A6}")
        return parts.count >= 4 ? parts[3] : ""
    }

    private func parseEntry(_ rec: RawRecord) -> DictEntryItem {
        let blocks = rec.rawSenses.components(separatedBy: "\u{2016}")
        var senses: [DictSenseItem] = []
        for b in blocks {
            let p = b.components(separatedBy: "\u{00A6}")
            if p.count >= 4 {
                let exPair = p.count >= 5 ? p[4].components(separatedBy: "::") : []
                let exEn = exPair.first ?? ""
                let exVi = exPair.count >= 2 ? exPair[1] : ""
                senses.append(DictSenseItem(
                    pos: p[0],
                    definitionEn: p[2],
                    meaningVi: p[3],
                    exampleEn: exEn,
                    exampleVi: exVi
                ))
            }
        }
        return DictEntryItem(
            headword: rec.headword,
            ukIpa: rec.ukIpa,
            usIpa: rec.ukIpa,
            pos: rec.pos,
            cefr: rec.cefr,
            senses: senses
        )
    }
}

// =========================================================================
// 3. MILITARY-GRADE .VDUPK CLOUD DRIVE DECRYPTOR (AES-256-CBC + HMAC-SHA256)
// =========================================================================
enum VdupkCloudCrypto {
    private static let magic = Array("VDUPK001".utf8)
    private static let saltSize = 16
    private static let ivSize = 16
    private static let macSize = 32
    private static let kdfIterations = 20000

    /// Converts any Google Drive share link (`https://drive.google.com/file/d/<ID>/view...`)
    /// into a direct binary download URL (`https://drive.google.com/uc?export=download&id=<ID>`).
    static func normalizeGoogleDriveDownloadUrl(_ rawUrl: String) -> URL? {
        let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let range = trimmed.range(of: "/file/d/") {
            let after = trimmed[range.upperBound...]
            if let slash = after.firstIndex(of: "/") {
                let fileId = String(after[..<slash])
                return URL(string: "https://drive.google.com/uc?export=download&confirm=t&id=\(fileId)")
            } else {
                let fileId = String(after)
                return URL(string: "https://drive.google.com/uc?export=download&confirm=t&id=\(fileId)")
            }
        }
        if !trimmed.contains("://") {
            // User pasted raw Google Drive File ID directly
            return URL(string: "https://drive.google.com/uc?export=download&confirm=t&id=\(trimmed)")
        }
        return URL(string: trimmed)
    }

    static func deriveDomainKey256(secret: String, salt: Data, domainLabel: String) -> Data {
        let secretBytes = Array(secret.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        let domainBytes = Array(domainLabel.utf8)
        let saltBytes = Array(salt)

        var seed = Data(capacity: domainBytes.count + 1 + saltBytes.count + 1 + secretBytes.count)
        seed.append(contentsOf: domainBytes)
        seed.append(0)
        seed.append(contentsOf: saltBytes)
        seed.append(0)
        seed.append(contentsOf: secretBytes)

        var h = Data(SHA256.hash(data: seed))
        var roundBuf = Data(count: 32 + saltBytes.count)
        roundBuf.replaceSubrange(32..<(32 + saltBytes.count), with: saltBytes)

        for _ in 1..<kdfIterations {
            roundBuf.replaceSubrange(0..<32, with: h)
            h = Data(SHA256.hash(data: roundBuf))
        }
        return h
    }

    /// Verifies `HMAC-SHA256` FIRST (Encrypt-then-MAC), then decrypts `AES-256-CBC-PKCS7`.
    static func decryptVdupk(data: Data, secret: String) throws -> CloudSyncPayload {
        let minLen = 8 + saltSize + ivSize + 16 + macSize
        guard !secret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NSError(domain: "VDHubCrypto", code: 1, userInfo: [NSLocalizedDescriptionKey: "Chưa nhập Khóa Giải Mã Google Drive (24 ký tự). Hãy quét QR trên PC hoặc dán khóa vào ô Khóa Giải Mã."])
        }
        guard data.count >= minLen else {
            throw NSError(domain: "VDHubCrypto", code: 2, userInfo: [NSLocalizedDescriptionKey: "Tệp tải về không đúng định dạng .vdupk (có thể link Google Drive chưa bật quyền chia sẻ 'Bất kỳ ai có đường liên kết' hoặc bạn hãy chọn file trực tiếp từ App Tệp)."])
        }

        let header = Array(data.prefix(8))
        guard header == magic else {
            throw NSError(domain: "VDHubCrypto", code: 3, userInfo: [NSLocalizedDescriptionKey: "Tệp không có chữ ký nhận dạng VDUPK001 (nếu tải qua link Drive, hãy ưu tiên mở qua nút 'Chọn tệp .vdupk từ App Tệp / Google Drive')."])
        }

        let salt = data.subdata(in: 8..<24)
        let iv = data.subdata(in: 24..<40)
        let preMacLen = data.count - macSize
        let ciphertext = data.subdata(in: 40..<preMacLen)
        let tag = data.subdata(in: preMacLen..<data.count)

        let kEnc = deriveDomainKey256(secret: secret, salt: salt, domainLabel: "VDHUB-AES256-CBC-ENC-V1")
        let kMac = deriveDomainKey256(secret: secret, salt: salt, domainLabel: "VDHUB-HMAC-SHA256-MAC-V1")

        // 1. Constant-time HMAC-SHA256 Verification BEFORE touching AES decryptor
        let macKey = SymmetricKey(data: kMac)
        let isValidMac = HMAC<SHA256>.isValidAuthenticationCode(tag, authenticating: data.prefix(preMacLen), using: macKey)
        guard isValidMac else {
            throw NSError(domain: "VDHubCrypto", code: 401, userInfo: [NSLocalizedDescriptionKey: "CẢNH BÁO BẢO MẬT: Chữ ký HMAC-SHA256 KHÔNG KHỚP! Khóa giải mã không đúng hoặc tệp trên Google Drive đã bị chỉnh sửa trái phép."])
        }

        // 2. AES-256-CBC-PKCS7 Decryption via Apple CommonCrypto
        var outLength: Int = 0
        var outBytes = [UInt8](repeating: 0, count: ciphertext.count + kCCBlockSizeAES128)
        let status = kEnc.withUnsafeBytes { keyPtr in
            iv.withUnsafeBytes { ivPtr in
                ciphertext.withUnsafeBytes { cipherPtr in
                    CCCrypt(
                        CCOperation(kCCDecrypt),
                        CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionPKCS7Padding),
                        keyPtr.baseAddress, kCCKeySizeAES256,
                        ivPtr.baseAddress,
                        cipherPtr.baseAddress, ciphertext.count,
                        &outBytes, outBytes.count,
                        &outLength
                    )
                }
            }
        }

        guard status == kCCSuccess else {
            throw NSError(domain: "VDHubCrypto", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Giải mã AES-256 thất bại (Mã lỗi \(status))."])
        }

        let plainData = Data(bytes: outBytes, count: outLength)
        return try JSONDecoder().decode(CloudSyncPayload.self, from: plainData)
    }

    /// Encrypt-then-MAC (VDUPK001 + 16B Salt + 16B IV + AES-256-CBC-PKCS7 + 32B HMAC-SHA256)
    /// 100% compatible with PC C# EncryptedCloudDriveService.DecryptBundleVdupk!
    static func encryptVdupk(payload: CloudSyncPayload, secret: String) throws -> Data {
        let trimmed = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NSError(domain: "VDHubCrypto", code: 10, userInfo: [NSLocalizedDescriptionKey: "Chưa có Khóa Giải Mã Cloud 256-bit."])
        }
        let plainData = try JSONEncoder().encode(payload)
        var saltBytes = [UInt8](repeating: 0, count: saltSize)
        var ivBytes = [UInt8](repeating: 0, count: ivSize)
        guard SecRandomCopyBytes(kSecRandomDefault, saltSize, &saltBytes) == errSecSuccess,
              SecRandomCopyBytes(kSecRandomDefault, ivSize, &ivBytes) == errSecSuccess else {
            throw NSError(domain: "VDHubCrypto", code: 11, userInfo: [NSLocalizedDescriptionKey: "Không sinh được số ngẫu nhiên CSPRNG."])
        }
        let salt = Data(saltBytes)
        let iv = Data(ivBytes)

        let kEnc = deriveDomainKey256(secret: trimmed, salt: salt, domainLabel: "VDHUB-AES256-CBC-ENC-V1")
        let kMac = deriveDomainKey256(secret: trimmed, salt: salt, domainLabel: "VDHUB-HMAC-SHA256-MAC-V1")

        var outLength: Int = 0
        var outBytes = [UInt8](repeating: 0, count: plainData.count + kCCBlockSizeAES128)
        let status = kEnc.withUnsafeBytes { keyPtr in
            iv.withUnsafeBytes { ivPtr in
                plainData.withUnsafeBytes { plainPtr in
                    CCCrypt(
                        CCOperation(kCCEncrypt),
                        CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionPKCS7Padding),
                        keyPtr.baseAddress, kCCKeySizeAES256,
                        ivPtr.baseAddress,
                        plainPtr.baseAddress, plainData.count,
                        &outBytes, outBytes.count,
                        &outLength
                    )
                }
            }
        }
        guard status == kCCSuccess else {
            throw NSError(domain: "VDHubCrypto", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Mã hóa AES-256 thất bại (\(status))."])
        }

        let cipherData = Data(bytes: outBytes, count: outLength)
        var output = Data(capacity: 8 + saltSize + ivSize + cipherData.count + macSize)
        output.append(contentsOf: magic)
        output.append(salt)
        output.append(iv)
        output.append(cipherData)

        let macKey = SymmetricKey(data: kMac)
        let tag = HMAC<SHA256>.authenticationCode(for: output, using: macKey)
        output.append(contentsOf: tag)
        return output
    }
}
