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
    @Published var isUnlocked: Bool = true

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

    // MARK: - Standalone Tasks Management
    func addPersonalTask(title: String, category: String, mission: String, notes: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "dd/MM/yyyy"
        let item = PersonalTaskItem(
            id: UUID().uuidString,
            title: title,
            category: category.isEmpty ? "Cá nhân" : category,
            mission: mission,
            workDate: fmt.string(from: Date()),
            notes: notes,
            done: false
        )
        localState.tasks.insert(item, at: 0)
        saveLocalUserState()
    }

    func toggleTaskDone(id: String) {
        if let idx = localState.tasks.firstIndex(where: { $0.id == id }) {
            localState.tasks[idx].done.toggle()
            saveLocalUserState()
        }
    }

    func deleteTasks(ids: [String]) {
        let set = Set(ids)
        localState.tasks.removeAll { set.contains($0.id) }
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
            if let pcTasks = payload.tasks {
                var existingIds = Set(localState.tasks.map { $0.id })
                for pt in pcTasks {
                    if let idx = localState.tasks.firstIndex(where: { $0.id == pt.id }) {
                        localState.tasks[idx] = pt
                    } else if !existingIds.contains(pt.id) {
                        localState.tasks.append(pt)
                        existingIds.insert(pt.id)
                    }
                }
            }
            if let newPapers = payload.papers, !newPapers.isEmpty, var seed = seedBundle {
                seed.papers = newPapers
                self.seedBundle = seed
            }

            localState.lastAppliedCloudSeq = payload.seq
            let dateStr = DateFormatter.localizedString(from: Date(timeIntervalSince1970: TimeInterval(payload.exportedAtUnix)), dateStyle: .short, timeStyle: .short)
            let summary = "✓ Đã cập nhật gói mã hóa #\(payload.seq) từ \(payload.pcName) (\(dateStr)): \(localState.masteredTerms.count) từ thuộc, \(localState.tasks.count) công việc, \(seedBundle?.papers.count ?? 0) bài báo."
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
        guard !authToken.isEmpty else { return }
        Task { await resolveBestRouteAndSync() }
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
