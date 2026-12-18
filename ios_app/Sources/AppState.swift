import Foundation
import SwiftUI
import UIKit
import LocalAuthentication

@MainActor
final class AppState: ObservableObject {
    @Published var lanUrl: String {
        didSet { UserDefaults.standard.set(lanUrl, forKey: "vdhub_lan_url") }
    }
    @Published var tailscaleUrl: String {
        didSet { UserDefaults.standard.set(tailscaleUrl, forKey: "vdhub_ts_url") }
    }
    @Published var driveShareUrl: String {
        didSet { UserDefaults.standard.set(driveShareUrl, forKey: "vdhub_drive_url") }
    }
    @Published var authToken: String {
        didSet { KeychainHelper.save(key: "vdhub_token", value: authToken) }
    }
    @Published var hmacSecret: String {
        didSet { KeychainHelper.save(key: "vdhub_hmac_secret", value: hmacSecret) }
    }
    @Published var cloudSyncKey: String {
        didSet { KeychainHelper.save(key: "vdhub_cloud_sync_key", value: cloudSyncKey) }
    }
    @Published var pcName: String {
        didSet { UserDefaults.standard.set(pcName, forKey: "vdhub_pc_name") }
    }
    @Published var requireBiometricLock: Bool {
        didSet {
            UserDefaults.standard.set(requireBiometricLock, forKey: "vdhub_biometric_lock")
            if !requireBiometricLock { isUnlocked = true }
        }
    }
    @Published var autoSyncEnabled: Bool {
        didSet { UserDefaults.standard.set(autoSyncEnabled, forKey: "vdhub_auto_sync_enabled") }
    }
    @Published var syncScopeLearning: Bool {
        didSet { UserDefaults.standard.set(syncScopeLearning, forKey: "vdhub_scope_learning") }
    }
    @Published var syncScopeExpenses: Bool {
        didSet { UserDefaults.standard.set(syncScopeExpenses, forKey: "vdhub_scope_expenses") }
    }
    @Published var syncScopePapers: Bool {
        didSet { UserDefaults.standard.set(syncScopePapers, forKey: "vdhub_scope_papers") }
    }
    @Published var hasSyncFolder: Bool = false
    @Published var isUnlocked: Bool = true
    let deviceId: String

    @Published var activeBaseUrl: String = ""
    @Published var activeRouteLabel: String = "Độc lập 100% Offline"
    @Published var isConnected: Bool = false
    @Published var monitors: [MonitorInfo] = []
    @Published var statusMessage: String = ""

    // 100% Standalone Embedded Data + User Progress
    @Published var seedBundle: StandaloneSeedBundle?
    @Published var localState: LocalUserProgressState = LocalUserProgressState()
    @Published var learningBundle: LearningBundleResponse?
    @Published var currentDay: Int = 1
    @Published var otaModules: [OtaModuleInfo] = []
    @Published var otaVersion: String = ""

    init() {
        self.lanUrl = UserDefaults.standard.string(forKey: "vdhub_lan_url") ?? ""
        self.tailscaleUrl = UserDefaults.standard.string(forKey: "vdhub_ts_url") ?? ""
        self.driveShareUrl = UserDefaults.standard.string(forKey: "vdhub_drive_url") ?? ""
        self.authToken = KeychainHelper.read(key: "vdhub_token")
        self.hmacSecret = KeychainHelper.read(key: "vdhub_hmac_secret")
        self.cloudSyncKey = KeychainHelper.read(key: "vdhub_cloud_sync_key")
        self.pcName = UserDefaults.standard.string(forKey: "vdhub_pc_name") ?? "PC Windows"
        let bio = UserDefaults.standard.bool(forKey: "vdhub_biometric_lock")
        self.requireBiometricLock = bio
        self.isUnlocked = !bio
        self.autoSyncEnabled = UserDefaults.standard.object(forKey: "vdhub_auto_sync_enabled") == nil ? true : UserDefaults.standard.bool(forKey: "vdhub_auto_sync_enabled")
        self.syncScopeLearning = UserDefaults.standard.object(forKey: "vdhub_scope_learning") == nil ? true : UserDefaults.standard.bool(forKey: "vdhub_scope_learning")
        self.syncScopeExpenses = UserDefaults.standard.object(forKey: "vdhub_scope_expenses") == nil ? true : UserDefaults.standard.bool(forKey: "vdhub_scope_expenses")
        self.syncScopePapers = UserDefaults.standard.object(forKey: "vdhub_scope_papers") == nil ? true : UserDefaults.standard.bool(forKey: "vdhub_scope_papers")
        self.hasSyncFolder = AutoSyncFolderManager.shared.hasAuthorizedFolder

        let savedId = KeychainHelper.read(key: "vdhub_device_id")
        if savedId.isEmpty {
            let prefix = UIDevice.current.userInterfaceIdiom == .pad ? "ios_ipad_" : "ios_iphone_"
            let generated = prefix + String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8)).lowercased()
            KeychainHelper.save(key: "vdhub_device_id", value: generated)
            self.deviceId = generated
        } else {
            self.deviceId = savedId
        }

        loadLocalUserState()
        loadEmbeddedStandaloneSeed()
        OfflineCambridgeDictionary.shared.preloadInBackground()
    }

    // MARK: - 100% Standalone Out-of-the-Box Initialization
    private func loadEmbeddedStandaloneSeed() {
        if let url = Bundle.main.url(forResource: "standalone_seed", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let seed = try? JSONDecoder().decode(StandaloneSeedBundle.self, from: data) {
            self.seedBundle = seed
            rebuildActiveLearningBundle(day: currentDay)
        } else {
            loadLegacyCacheIfNeeded()
        }
    }

    func rebuildActiveLearningBundle(day: Int) {
        currentDay = max(1, min(90, day))
        guard let seed = seedBundle else { return }

        var dayWords = seed.vocabDays.first(where: { $0.day == currentDay })?.words ?? []
        for i in 0..<dayWords.count {
            if localState.masteredTerms.contains(dayWords[i].term.lowercased()) {
                dayWords[i].mastered = true
            }
        }

        var mach = seed.machineLessons
        for i in 0..<mach.count {
            if localState.completedLessonIds.contains(mach[i].id) { mach[i].completed = true }
        }
        var mold = seed.moldLessons
        for i in 0..<mold.count {
            if localState.completedLessonIds.contains(mold[i].id) { mold[i].completed = true }
        }

        self.learningBundle = LearningBundleResponse(
            ok: true,
            day: currentDay,
            masteredCount: localState.masteredTerms.count,
            vocab: dayWords,
            papers: seed.papers,
            machineLessons: mach,
            moldLessons: mold
        )
    }

    func markVocabMasteredLocallyAndSync(_ word: VocabCardItem, mastered: Bool) {
        let key = word.term.lowercased()
        if mastered { localState.masteredTerms.insert(key) }
        else { localState.masteredTerms.remove(key) }
        saveLocalUserState()
        rebuildActiveLearningBundle(day: currentDay)

        if isConnected {
            Task {
                await ApiClient.postSignedJson(
                    baseUrl: activeBaseUrl,
                    path: "/api/v1/learning/progress",
                    token: authToken,
                    hmacSecret: hmacSecret,
                    payload: ["kind": "vocab", "term": word.term, "meaningVi": word.meaningVi, "mastered": mastered]
                )
            }
        }
    }

    func toggleEngineeringLessonCompleted(_ lesson: EngineeringLessonItem, track: Int) {
        let nowDone = !localState.completedLessonIds.contains(lesson.id)
        if nowDone { localState.completedLessonIds.insert(lesson.id) }
        else { localState.completedLessonIds.remove(lesson.id) }
        saveLocalUserState()
        rebuildActiveLearningBundle(day: currentDay)

        if isConnected {
            Task {
                await ApiClient.postSignedJson(
                    baseUrl: activeBaseUrl,
                    path: "/api/v1/learning/progress",
                    token: authToken,
                    hmacSecret: hmacSecret,
                    payload: ["kind": "lesson", "track": track, "day": lesson.day, "completed": nowDone]
                )
            }
        }
    }

    // MARK: - Personal Income & Expense Management (Zero Work Tasks!)
    func addManualExpense(isIncome: Bool, amountVnd: Int64, category: String, bankName: String, note: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        let item = PersonalExpenseItem(
            id: UUID().uuidString,
            timestampUnix: Int(Date().timeIntervalSince1970),
            dateKey: fmt.string(from: Date()),
            isIncome: isIncome,
            amountVnd: amountVnd,
            category: category,
            bankName: bankName,
            note: note,
            source: "manual",
            dedupHash: ""
        )
        localState.expenses.insert(item, at: 0)
        saveLocalUserState()
        if autoSyncEnabled { Task { await performAutoSyncAllChannels() } }
    }

    func importBankAlertsText(_ rawText: String) -> Int {
        let parsed = BankAlertParser.parseBatch(rawText)
        guard !parsed.isEmpty else { return 0 }
        var seenIds = Set(localState.expenses.map { $0.id })
        var seenHashes = Set(localState.expenses.map { $0.dedupHash }.filter { !$0.isEmpty })
        var added = 0
        for p in parsed {
            if localState.deletedExpenseIds.contains(p.id) { continue }
            if seenIds.contains(p.id) || (!p.dedupHash.isEmpty && seenHashes.contains(p.dedupHash)) { continue }
            localState.expenses.insert(p, at: 0)
            seenIds.insert(p.id)
            if !p.dedupHash.isEmpty { seenHashes.insert(p.dedupHash) }
            added += 1
        }
        if added > 0 {
            appendAudit(source: "Ngân hàng", summary: "✓ Tự động ghi nhận +\(added) giao dịch cộng/trừ tiền.", ok: true)
            saveLocalUserState()
            if autoSyncEnabled { Task { await performAutoSyncAllChannels() } }
        }
        return added
    }

    func deleteExpenses(ids: [String]) {
        let set = Set(ids)
        for id in set { localState.deletedExpenseIds.insert(id) }
        localState.expenses.removeAll { set.contains($0.id) }
        saveLocalUserState()
        if autoSyncEnabled { Task { await performAutoSyncAllChannels() } }
    }

    // MARK: - Zero-Knowledge 3-Device Auto-Sync (PC <-> iPhone <-> iPad)
    var ownMailboxFileName: String { "\(deviceId).vdupk" }

    func authorizeSyncFolder(_ url: URL) -> Bool {
        let ok = AutoSyncFolderManager.shared.saveBookmark(for: url)
        self.hasSyncFolder = AutoSyncFolderManager.shared.hasAuthorizedFolder
        if ok {
            appendAudit(source: "Folder", summary: "Đã cấp quyền truy cập DUY NHẤT thư mục \(url.lastPathComponent).", ok: true)
            Task { await performAutoSyncAllChannels() }
        }
        return ok
    }

    func revokeSyncFolder() {
        AutoSyncFolderManager.shared.clearBookmark()
        self.hasSyncFolder = false
        appendAudit(source: "Folder", summary: "Đã thu hồi quyền truy cập thư mục Google Drive.", ok: true)
    }

    private func buildOutgoingSyncPayload() -> CloudSyncPayload {
        localState.localSeq += 1
        saveLocalUserState()
        return CloudSyncPayload(
            format: "VDHUB_PERSONAL_SYNC_V3",
            deviceId: deviceId,
            seq: localState.localSeq,
            exportedAtUnix: Int(Date().timeIntervalSince1970),
            pcName: UIDevice.current.name,
            expenses: syncScopeExpenses ? localState.expenses : nil,
            deletedExpenseIds: syncScopeExpenses ? Array(localState.deletedExpenseIds) : nil,
            masteredTerms: syncScopeLearning ? Array(localState.masteredTerms) : nil,
            completedLessons: syncScopeLearning ? Array(localState.completedLessonIds) : nil,
            papers: syncScopePapers ? seedBundle?.papers : nil
        )
    }

    func performAutoSyncAllChannels() async {
        guard autoSyncEnabled else { return }

        // Channel A: Direct HMAC-signed LAN/Tailscale Delta Sync when PC is ON
        if isConnected && !activeBaseUrl.isEmpty && !authToken.isEmpty && !hmacSecret.isEmpty {
            let outgoing = buildOutgoingSyncPayload()
            if let data = try? JSONEncoder().encode(outgoing),
               let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let ts = String(Int(Date().timeIntervalSince1970))
                if let bodyStr = String(data: data, encoding: .utf8),
                   let url = URL(string: ApiClient.cleanBase(activeBaseUrl) + "/api/v1/sync/delta") {
                    let sig = ApiClient.computeRequestSignature(secret: hmacSecret, method: "POST", path: "/api/v1/sync/delta", timestamp: ts, bodyString: bodyStr)
                    var req = URLRequest(url: url, timeoutInterval: 8.0)
                    req.httpMethod = "POST"
                    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    req.setValue(authToken, forHTTPHeaderField: "X-VDHub-Token")
                    req.setValue(ts, forHTTPHeaderField: "X-VDHub-Ts")
                    req.setValue(sig, forHTTPHeaderField: "X-VDHub-Sig")
                    req.httpBody = data
                    if let (respData, resp) = try? await URLSession.shared.data(for: req),
                       (resp as? HTTPURLResponse)?.statusCode == 200,
                       let merged = try? JSONDecoder().decode(CloudSyncPayload.self, from: respData) {
                        _ = mergeIncomingPayload(merged, sourceLabel: "PC Trực Tiếp")
                    }
                }
            }
        }

        // Channel B: Zero-Knowledge Per-Device Google Drive Mailbox (works even when PC is OFF!)
        if hasSyncFolder && !cloudSyncKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let peers = AutoSyncFolderManager.shared.readPeerMailboxes(excluding: ownMailboxFileName)
            for peer in peers {
                do {
                    let payload = try VdupkCloudCrypto.decryptVdupk(data: peer.data, secret: cloudSyncKey)
                    _ = mergeIncomingPayload(payload, sourceLabel: peer.fileName)
                } catch {
                    appendAudit(source: peer.fileName, summary: "Chặn tệp lỗi HMAC/khóa: \(error.localizedDescription)", ok: false)
                }
            }

            do {
                let myPayload = buildOutgoingSyncPayload()
                let encrypted = try VdupkCloudCrypto.encryptVdupk(payload: myPayload, secret: cloudSyncKey)
                if AutoSyncFolderManager.shared.writeOwnMailbox(fileName: ownMailboxFileName, data: encrypted) {
                    appendAudit(source: ownMailboxFileName, summary: "Đã xuất hộp thư mã hóa #\(myPayload.seq) (AES-256 + HMAC-256).", ok: true)
                }
            } catch {
                appendAudit(source: ownMailboxFileName, summary: "Lỗi mã hóa xuất hộp thư: \(error.localizedDescription)", ok: false)
            }
        }
    }

    private func mergeIncomingPayload(_ payload: CloudSyncPayload, sourceLabel: String) -> String {
        let peerId = payload.deviceId ?? payload.pcName
        if let prev = localState.peerLastSeenSeq[peerId], payload.seq > 0 && payload.seq < prev {
            let warn = "Chặn hạ cấp (Anti-Rollback): \(peerId) #\(payload.seq) < #\(prev)"
            appendAudit(source: sourceLabel, summary: warn, ok: false)
            return warn
        }

        var addedVocab = 0
        var addedLessons = 0
        var addedExpenses = 0

        if syncScopeLearning {
            if let terms = payload.masteredTerms {
                for t in terms {
                    let k = t.lowercased()
                    if localState.masteredTerms.insert(k).inserted { addedVocab += 1 }
                }
            }
            if let lids = payload.completedLessons {
                for l in lids {
                    if localState.completedLessonIds.insert(l).inserted { addedLessons += 1 }
                }
            }
        }

        if syncScopeExpenses {
            if let dels = payload.deletedExpenseIds {
                for d in dels { localState.deletedExpenseIds.insert(d) }
                localState.expenses.removeAll { localState.deletedExpenseIds.contains($0.id) }
            }
            if let incoming = payload.expenses {
                var seenIds = Set(localState.expenses.map { $0.id })
                var seenHashes = Set(localState.expenses.map { $0.dedupHash }.filter { !$0.isEmpty })
                for pe in incoming {
                    if localState.deletedExpenseIds.contains(pe.id) { continue }
                    if seenIds.contains(pe.id) { continue }
                    if !pe.dedupHash.isEmpty && seenHashes.contains(pe.dedupHash) { continue }
                    localState.expenses.append(pe)
                    seenIds.insert(pe.id)
                    if !pe.dedupHash.isEmpty { seenHashes.insert(pe.dedupHash) }
                    addedExpenses += 1
                }
            }
        }

        if syncScopePapers, let newPapers = payload.papers, !newPapers.isEmpty, var seed = seedBundle {
            seed.papers = newPapers
            self.seedBundle = seed
        }

        if payload.seq > 0 {
            localState.peerLastSeenSeq[peerId] = payload.seq
            localState.lastAppliedCloudSeq = max(localState.lastAppliedCloudSeq, payload.seq)
        }
        let summary = "✓ Đồng bộ \(sourceLabel) (#\(payload.seq)): +\(addedVocab) từ, +\(addedLessons) bài, +\(addedExpenses) thu chi."
        localState.lastCloudSyncSummary = summary
        appendAudit(source: sourceLabel, summary: summary, ok: true)
        saveLocalUserState()
        rebuildActiveLearningBundle(day: currentDay)
        return summary
    }

    private func appendAudit(source: String, summary: String, ok: Bool) {
        let entry = SyncAuditEntry(id: UUID().uuidString, timestamp: Date(), source: source, summary: summary, ok: ok)
        localState.auditLog.insert(entry, at: 0)
        if localState.auditLog.count > 25 {
            localState.auditLog = Array(localState.auditLog.prefix(25))
        }
        saveLocalUserState()
    }

    // MARK: - Encrypted Google Drive (.vdupk) Import & Merge
    func applyEncryptedVdupkData(_ data: Data) -> Result<String, Error> {
        do {
            let payload = try VdupkCloudCrypto.decryptVdupk(data: data, secret: cloudSyncKey)
            if payload.seq < localState.lastAppliedCloudSeq {
                return .failure(NSError(domain: "VDHubSync", code: 409, userInfo: [
                    NSLocalizedDescriptionKey: "Cảnh báo chống hạ cấp (Anti-Rollback): Gói trên Drive là bản cũ (#\(payload.seq)), trong khi iPad đang ở bản #\(localState.lastAppliedCloudSeq)."
                ]))
            }

            if let terms = payload.masteredTerms {
                for t in terms { localState.masteredTerms.insert(t.lowercased()) }
            }
            if let lids = payload.completedLessons {
                for l in lids { localState.completedLessonIds.insert(l) }
            }
            if let dels = payload.deletedExpenseIds {
                for d in dels { localState.deletedExpenseIds.insert(d) }
                localState.expenses.removeAll { localState.deletedExpenseIds.contains($0.id) }
            }
            if let incoming = payload.expenses {
                var seenIds = Set(localState.expenses.map { $0.id })
                var seenHashes = Set(localState.expenses.map { $0.dedupHash }.filter { !$0.isEmpty })
                for pe in incoming {
                    if localState.deletedExpenseIds.contains(pe.id) || seenIds.contains(pe.id) { continue }
                    if !pe.dedupHash.isEmpty && seenHashes.contains(pe.dedupHash) { continue }
                    localState.expenses.append(pe)
                    seenIds.insert(pe.id)
                    if !pe.dedupHash.isEmpty { seenHashes.insert(pe.dedupHash) }
                }
            }
            if let newPapers = payload.papers, !newPapers.isEmpty, var seed = seedBundle {
                seed.papers = newPapers
                self.seedBundle = seed
            }

            localState.lastAppliedCloudSeq = payload.seq
            let dateStr = DateFormatter.localizedString(from: Date(timeIntervalSince1970: TimeInterval(payload.exportedAtUnix)), dateStyle: .short, timeStyle: .short)
            let summary = "✓ Đã cập nhật gói mã hóa #\(payload.seq) từ \(payload.pcName) (\(dateStr)): \(localState.masteredTerms.count) từ thuộc, \(localState.expenses.count) giao dịch thu chi, \(seedBundle?.papers.count ?? 0) bài báo."
            localState.lastCloudSyncSummary = summary
            saveLocalUserState()
            rebuildActiveLearningBundle(day: currentDay)
            statusMessage = summary
            return .success(summary)
        } catch {
            statusMessage = error.localizedDescription
            return .failure(error)
        }
    }

    func downloadAndApplyEncryptedDriveUrl() async -> Result<String, Error> {
        guard let url = VdupkCloudCrypto.normalizeGoogleDriveDownloadUrl(driveShareUrl) else {
            return .failure(NSError(domain: "VDHubDrive", code: -1, userInfo: [NSLocalizedDescriptionKey: "Vui lòng dán Link chia sẻ Google Drive của tệp vdhub_secure_update.vdupk."]))
        }
        do {
            var req = URLRequest(url: url, timeoutInterval: 25)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, _) = try await URLSession.shared.data(for: req)
            return applyEncryptedVdupkData(data)
        } catch {
            return .failure(error)
        }
    }

    // MARK: - Biometrics & PC Direct Connection
    func unlockWithBiometrics() {
        guard requireBiometricLock else {
            isUnlocked = true
            return
        }
        let ctx = LAContext()
        var err: NSError?
        if ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) {
            ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Mở khóa Việt Dũng Hub") { ok, _ in
                DispatchQueue.main.async {
                    if ok { self.isUnlocked = true }
                }
            }
        } else {
            isUnlocked = true
        }
    }

    func lockIfRequired() {
        if requireBiometricLock { isUnlocked = false }
    }

    func autoReconnectOnLaunch() {
        if requireBiometricLock && !isUnlocked {
            unlockWithBiometrics()
        }
        Task {
            if !authToken.isEmpty {
                await resolveBestRouteAndSync()
            }
            if autoSyncEnabled {
                await performAutoSyncAllChannels()
            }
        }
    }

    func resolveBestRouteAndSync() async {
        if !lanUrl.isEmpty, await ApiClient.ping(baseUrl: lanUrl, timeout: 1.4) {
            activeBaseUrl = lanUrl
            activeRouteLabel = "Wi-Fi LAN (HMAC-256)"
            await fetchStatusAndData()
            return
        }
        if !tailscaleUrl.isEmpty, await ApiClient.ping(baseUrl: tailscaleUrl, timeout: 2.8) {
            activeBaseUrl = tailscaleUrl
            activeRouteLabel = "Tailscale VPN (Zero-Trust)"
            await fetchStatusAndData()
            return
        }
        isConnected = false
        activeRouteLabel = "Độc lập 100% Offline"
    }

    func pairWithPc(lan: String, tailscale: String, pin: String, scannedCloudKey: String = "") async -> Bool {
        if !scannedCloudKey.isEmpty {
            self.cloudSyncKey = scannedCloudKey
        }
        let candidates = [tailscale, lan].filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !candidates.isEmpty else {
            if !scannedCloudKey.isEmpty {
                statusMessage = "✓ Đã lưu Khóa Giải Mã Google Drive vào Keychain!"
                return true
            }
            statusMessage = "Vui lòng nhập địa chỉ IP hoặc quét QR."
            return false
        }
        for url in candidates {
            if let res = await ApiClient.pair(baseUrl: url, pin: pin, deviceName: UIDevice.current.name) {
                if res.ok, let tok = res.token, let sec = res.hmacSecret {
                    self.authToken = tok
                    self.hmacSecret = sec
                    if let ck = res.cloudKey, !ck.isEmpty { self.cloudSyncKey = ck }
                    self.pcName = res.pcName ?? "PC Windows"
                    self.lanUrl = (res.lanUrl?.isEmpty == false) ? res.lanUrl! : lan
                    self.tailscaleUrl = (res.tailscaleUrl?.isEmpty == false) ? res.tailscaleUrl! : tailscale
                    self.activeBaseUrl = url
                    self.isConnected = true
                    self.activeRouteLabel = url.contains("100.") ? "Tailscale VPN (Zero-Trust)" : "Wi-Fi LAN (HMAC-256)"
                    self.statusMessage = "✓ Ghép đôi bảo mật thành công & đã nhận Khóa Giải Mã Google Drive!"
                    await fetchStatusAndData()
                    return true
                } else if let errMsg = res.error {
                    self.statusMessage = errMsg
                }
            }
        }
        return false
    }

    func unpairAndWipeKeychain() {
        authToken = ""
        hmacSecret = ""
        KeychainHelper.delete(key: "vdhub_token")
        KeychainHelper.delete(key: "vdhub_hmac_secret")
        isConnected = false
        activeBaseUrl = ""
        activeRouteLabel = "Độc lập 100% Offline"
        statusMessage = "Đã hủy ghép đôi PC (Chế độ độc lập Offline vẫn hoạt động đầy đủ)."
    }

    func fetchStatusAndData() async {
        guard !activeBaseUrl.isEmpty, !authToken.isEmpty else { return }
        if let st = await ApiClient.fetchStatus(baseUrl: activeBaseUrl, token: authToken), st.ok {
            self.isConnected = true
            self.pcName = st.pcName ?? self.pcName
            self.monitors = st.monitors ?? []
            self.otaVersion = st.otaVersion ?? ""
            self.statusMessage = "Đã kết nối PC: \(self.pcName)"
        } else {
            self.isConnected = false
            self.activeRouteLabel = "Độc lập 100% Offline"
            return
        }
        await syncLearningBundle(day: currentDay)
        await refreshOtaModules()
    }

    func syncLearningBundle(day: Int) async {
        rebuildActiveLearningBundle(day: day)
        guard isConnected, !activeBaseUrl.isEmpty else { return }
        if let bundle = await ApiClient.fetchLearningBundle(baseUrl: activeBaseUrl, token: authToken, day: day), bundle.ok {
            if let vocab = bundle.vocab {
                for v in vocab where v.mastered {
                    localState.masteredTerms.insert(v.term.lowercased())
                }
            }
            if let papers = bundle.papers, !papers.isEmpty, var seed = seedBundle {
                seed.papers = papers
                self.seedBundle = seed
            }
            saveLocalUserState()
            rebuildActiveLearningBundle(day: day)
        }
    }

    func refreshOtaModules() async {
        guard isConnected, !activeBaseUrl.isEmpty else { return }
        if let m = await ApiClient.fetchOtaManifest(baseUrl: activeBaseUrl, token: authToken), m.ok {
            self.otaModules = m.modules ?? []
            self.otaVersion = m.manifestVersion ?? self.otaVersion
        }
    }

    // MARK: - Local Encrypted File Persistence
    private var localStateUrl: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("vdhub_standalone_user_state.json")
    }

    private func saveLocalUserState() {
        if let data = try? JSONEncoder().encode(localState) {
            try? data.write(to: localStateUrl, options: [.atomic, .completeFileProtection])
        }
    }

    private func loadLocalUserState() {
        if let data = try? Data(contentsOf: localStateUrl),
           let s = try? JSONDecoder().decode(LocalUserProgressState.self, from: data) {
            self.localState = s
        }
    }

    private func loadLegacyCacheIfNeeded() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("vdhub_learning_offline_cache.json")
        if let data = try? Data(contentsOf: url),
           let bundle = try? JSONDecoder().decode(LearningBundleResponse.self, from: data) {
            self.learningBundle = bundle
        }
    }
}
