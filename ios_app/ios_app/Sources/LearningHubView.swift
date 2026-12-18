import SwiftUI
import AVFoundation

struct LearningHubView: View {
    @EnvironmentObject var appState: AppState
    @State private var section: Int = 0 // 0=Vocab, 1=Papers, 2=Cambridge Dict 51K Offline, 3=Machine/Mold
    @State private var speechSynth = AVSpeechSynthesizer()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mục học", selection: $section) {
                    Text("Từ Vựng 90N").tag(0)
                    Text("Bài Đọc 2 Cột").tag(1)
                    Text("Từ Điển 51K").tag(2)
                    Text("Máy & Khuôn").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                Group {
                    switch section {
                    case 0: VocabStudySubView(speak: speakEnglish)
                    case 1: BilingualPaperSubView(speak: speakEnglish)
                    case 2: CambridgeDictSubView(speak: speakEnglish)
                    default: EngineeringHandbookSubView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("Học Tập (100% Offline)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if appState.isConnected {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            Task { await appState.syncLearningBundle(day: appState.currentDay) }
                        } label: {
                            Label("Đồng bộ PC", systemImage: "arrow.triangle.2.circlepath")
                        }
                    }
                }
            }
        }
    }

    private func speakEnglish(_ text: String) {
        speechSynth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-GB") ?? AVSpeechSynthesisVoice(language: "en-US")
        u.rate = 0.48
        speechSynth.speak(u)
    }
}

private struct VocabStudySubView: View {
    @EnvironmentObject var appState: AppState
    let speak: (String) -> Void
    @State private var cardIndex: Int = 0
    @State private var showBack: Bool = false

    private var words: [VocabCardItem] { appState.learningBundle?.vocab ?? [] }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Stepper("Ngày \(appState.currentDay)/90", value: Binding(
                    get: { appState.currentDay },
                    set: { newDay in
                        cardIndex = 0
                        showBack = false
                        appState.rebuildActiveLearningBundle(day: newDay)
                    }
                ), in: 1...90)
                Spacer()
                Text("Đã thuộc: \(appState.localState.masteredTerms.count) từ")
                    .font(.caption.bold())
                    .foregroundColor(.green)
            }
            .padding(.horizontal)

            if words.isEmpty {
                Spacer()
                ProgressView("Đang nạp kho 3.000 từ vựng Oxford...")
                Spacer()
            } else {
                let idx = min(cardIndex, words.count - 1)
                let w = words[idx]

                VStack(spacing: 12) {
                    HStack {
                        Text("Thẻ \(idx + 1) / \(words.count)  •  \(w.pos)  •  \(w.cefr)")
                            .font(.caption.bold())
                            .foregroundColor(.secondary)
                        if w.mastered {
                            Text("✓ ĐÃ THUỘC")
                                .font(.caption2.bold())
                                .foregroundColor(.green)
                        }
                    }
                    Text(w.term)
                        .font(.system(size: 34, weight: .bold))
                    Text(w.ipa)
                        .font(.title3)
                        .foregroundColor(.blue)
                    Button {
                        speak(w.term)
                    } label: {
                        Label("Nghe Phát Âm Chuẩn", systemImage: "speaker.wave.2.fill")
                    }
                    .buttonStyle(.borderedProminent)

                    if showBack {
                        Divider()
                        Text(w.meaningVi)
                            .font(.title2.bold())
                            .foregroundColor(.green)
                            .multilineTextAlignment(.center)
                        if !w.exampleEn.isEmpty {
                            Text(w.exampleEn)
                                .font(.body)
                                .multilineTextAlignment(.center)
                            Text(w.exampleVi)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    } else {
                        Text("Chạm vào thẻ để lật xem nghĩa & ví dụ")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .padding(.top, 12)
                    }
                }
                .padding(24)
                .frame(maxWidth: 640, minHeight: 285)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(20)
                .onTapGesture { withAnimation { showBack.toggle() } }
                .padding(.horizontal)

                HStack(spacing: 12) {
                    Button("« Trước") {
                        cardIndex = max(0, idx - 1)
                        showBack = false
                    }.buttonStyle(.bordered)

                    Button(w.mastered ? "↺ Ôn lại" : "✓ Đã thuộc") {
                        appState.markVocabMasteredLocallyAndSync(w, mastered: !w.mastered)
                        cardIndex = (idx + 1) % words.count
                        showBack = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(w.mastered ? .orange : .green)

                    Button("Tiếp »") {
                        cardIndex = (idx + 1) % words.count
                        showBack = false
                    }.buttonStyle(.bordered)
                }
                Spacer()
            }
        }
        .padding(.top, 8)
    }
}

private struct BilingualPaperSubView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.horizontalSizeClass) var sizeClass
    let speak: (String) -> Void
    @State private var selectedIdx: Int = 0
    @State private var showTranslation: Bool = true
    @State private var quickLookupWord: String = ""
    @State private var quickLookupEntry: DictEntryItem?

    private var papers: [ScientificPaperItem] { appState.learningBundle?.papers ?? [] }

    var body: some View {
        if papers.isEmpty {
            VStack { Spacer(); ProgressView("Đang nạp 36+ bài báo khoa học song ngữ..."); Spacer() }
        } else {
            let p = papers[min(selectedIdx, papers.count - 1)]
            VStack(spacing: 8) {
                HStack {
                    Picker("Chọn bài đọc", selection: $selectedIdx) {
                        ForEach(0..<papers.count, id: \.self) { i in
                            Text(papers[i].titleVi.isEmpty ? papers[i].titleEn : papers[i].titleVi).tag(i)
                        }
                    }
                    .pickerStyle(.menu)
                    Spacer()
                    Toggle(showTranslation ? "Ẩn Bản Dịch" : "Hiện Bản Dịch", isOn: $showTranslation)
                        .toggleStyle(.button)
                }
                .padding(.horizontal)

                if let entry = quickLookupEntry {
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(entry.headword).font(.headline).foregroundColor(.blue)
                                Text(entry.ukIpa).font(.subheadline).foregroundColor(.secondary)
                                Text("[\(entry.pos)] \(entry.cefr)").font(.caption).foregroundColor(.orange)
                            }
                            if let s0 = entry.senses.first {
                                Text("→ \(s0.meaningVi)").font(.subheadline.bold()).foregroundColor(.green)
                                if !s0.definitionEn.isEmpty {
                                    Text(s0.definitionEn).font(.caption).foregroundColor(.secondary).lineLimit(2)
                                }
                            }
                        }
                        Spacer()
                        Button { speak(entry.headword) } label: { Image(systemName: "speaker.wave.2.fill") }
                            .buttonStyle(.bordered)
                        Button { quickLookupEntry = nil } label: { Image(systemName: "xmark.circle.fill") }
                            .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(12)
                    .padding(.horizontal)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(p.titleEn).font(.headline)
                        Text("\(p.titleVi) • \(p.journal)").font(.subheadline).foregroundColor(.blue)

                        HStack {
                            TextField("Gõ nhanh từ bất kỳ trong bài để dịch + xem IPA...", text: $quickLookupWord)
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .onSubmit {
                                    quickLookupEntry = OfflineCambridgeDictionary.shared.lookupOffline(query: quickLookupWord).entry
                                }
                            Button("Dịch nhanh") {
                                quickLookupEntry = OfflineCambridgeDictionary.shared.lookupOffline(query: quickLookupWord).entry
                            }
                            .buttonStyle(.bordered)
                        }

                        ForEach(0..<p.paragraphsEn.count, id: \.self) { i in
                            let en = p.paragraphsEn[i]
                            let vi = i < p.paragraphsVi.count ? p.paragraphsVi[i] : ""
                            if showTranslation && sizeClass == .regular {
                                HStack(alignment: .top, spacing: 16) {
                                    Text("[P\(i+1)] \(en)")
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Divider()
                                    Text("[P\(i+1)] \(vi)")
                                        .foregroundColor(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(12)
                                .background(Color(.secondarySystemBackground))
                                .cornerRadius(12)
                            } else {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("[P\(i+1)] \(en)")
                                        .textSelection(.enabled)
                                    if showTranslation {
                                        Divider()
                                        Text(vi).foregroundColor(.secondary)
                                    }
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.secondarySystemBackground))
                                .cornerRadius(12)
                            }
                        }

                        if !p.glossary.isEmpty {
                            Text("★ Từ Mới & Từ Khó Trong Bài (Chạm để xem IPA, giải thích Cambridge & nghe phát âm)")
                                .font(.headline)
                                .padding(.top, 8)
                            ForEach(p.glossary) { g in
                                let cam = OfflineCambridgeDictionary.shared.lookupOffline(query: g.term).entry
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(g.term).bold().foregroundColor(.blue)
                                        if let ipa = cam?.ukIpa, !ipa.isEmpty {
                                            Text(ipa).font(.caption).foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        Text(g.meaningVi).bold().foregroundColor(.green)
                                    }
                                    if let def = cam?.senses.first?.definitionEn, !def.isEmpty {
                                        Text(def).font(.caption).foregroundColor(.secondary)
                                    }
                                }
                                .padding(10)
                                .background(Color(.tertiarySystemBackground))
                                .cornerRadius(10)
                                .onTapGesture {
                                    speak(g.term)
                                    if let c = cam { quickLookupEntry = c }
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
        }
    }
}

/// 100% Offline 51,177-word Cambridge Bilingual Dictionary with live autocomplete suggestions!
private struct CambridgeDictSubView: View {
    let speak: (String) -> Void
    @State private var query: String = ""
    @State private var result: DictLookupResponse?

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                TextField("Tra Offline 51.177 từ Cambridge Anh–Việt + IPA...", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onChange(of: query) { newVal in
                        performOfflineLookup(newVal)
                    }
                    .onSubmit { performOfflineLookup(query) }
                if !query.isEmpty {
                    Button {
                        query = ""
                        result = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let sugs = result?.suggestions, !sugs.isEmpty, result?.entry?.headword.lowercased() != query.lowercased() {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(sugs) { sug in
                                    Button {
                                        query = sug.word
                                        performOfflineLookup(sug.word)
                                    } label: {
                                        Text("\(sug.word) \(sug.ipa)")
                                            .font(.caption.bold())
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }

                    if let entry = result?.entry {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.headword).font(.largeTitle.bold())
                                Text("UK \(entry.ukIpa)   •   \(entry.pos)   •   \(entry.cefr)")
                                    .font(.subheadline)
                                    .foregroundColor(.blue)
                            }
                            Spacer()
                            Button { speak(entry.headword) } label: {
                                Image(systemName: "speaker.wave.2.fill").font(.title2)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        ForEach(entry.senses) { s in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("[\(s.pos)]  →  \(s.meaningVi)").font(.headline).foregroundColor(.green)
                                if !s.definitionEn.isEmpty {
                                    Text(s.definitionEn).font(.body)
                                }
                                if !s.exampleEn.isEmpty {
                                    Text("VD: \(s.exampleEn)").font(.subheadline).italic().foregroundColor(.secondary)
                                }
                                if !s.exampleVi.isEmpty {
                                    Text("    \(s.exampleVi)").font(.caption).foregroundColor(.secondary)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(12)
                        }
                    } else if !query.isEmpty, let sugs = result?.suggestions, !sugs.isEmpty {
                        Text("Từ gợi ý gần nhất:").font(.headline)
                        ForEach(sugs) { sug in
                            HStack {
                                Text(sug.word).bold()
                                Text(sug.ipa).font(.caption).foregroundColor(.blue)
                                Spacer()
                                Text(sug.meaningVi).font(.caption).foregroundColor(.secondary).lineLimit(1)
                            }
                            .padding(10)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(10)
                            .onTapGesture {
                                query = sug.word
                                performOfflineLookup(sug.word)
                            }
                        }
                    } else {
                        Text("💡 Kho từ điển 51.177 từ Cambridge (Anh–Anh–Việt + IPA) đã được nhúng sẵn 100% Offline trên iPad — bạn tra cứu tức thì mọi lúc mọi nơi kể cả khi không có Wi-Fi và không bật máy tính.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .padding(.top, 8)
                    }
                }
                .padding()
            }
        }
    }

    private func performOfflineLookup(_ q: String) {
        let trimmed = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            result = nil
            return
        }
        result = OfflineCambridgeDictionary.shared.lookupOffline(query: trimmed)
    }
}

private struct EngineeringHandbookSubView: View {
    @EnvironmentObject var appState: AppState
    @State private var track: Int = 1 // 1=Machine, 2=Mold

    private var lessons: [EngineeringLessonItem] {
        if track == 1 { return appState.learningBundle?.machineLessons ?? [] }
        return appState.learningBundle?.moldLessons ?? []
    }

    var body: some View {
        VStack(spacing: 8) {
            Picker("Chuyên ngành", selection: $track) {
                Text("Thiết Kế Máy & JIG (30 Bài)").tag(1)
                Text("Thiết Kế Khuôn (30 Bài)").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            List(lessons) { lesson in
                NavigationLink {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("CHUYÊN ĐỀ \(lesson.day)/30: \(lesson.title)")
                                    .font(.title3.bold())
                                Spacer()
                                Button(lesson.completed ? "✓ Đã xong" : "Đánh dấu xong") {
                                    appState.toggleEngineeringLessonCompleted(lesson, track: track)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(lesson.completed ? .green : .blue)
                            }
                            Text(lesson.source)
                                .font(.caption)
                                .foregroundColor(.blue)
                            Text(lesson.goal)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Divider()
                            Text(lesson.theory)
                                .font(.body)
                                .textSelection(.enabled)
                        }
                        .padding()
                    }
                    .navigationTitle("Bài \(lesson.day)")
                } label: {
                    HStack {
                        Image(systemName: lesson.completed ? "checkmark.circle.fill" : "doc.text.fill")
                            .foregroundColor(lesson.completed ? .green : .blue)
                        VStack(alignment: .leading) {
                            Text("Bài \(lesson.day): \(lesson.title)").font(.headline)
                            Text(lesson.goal).font(.caption).foregroundColor(.secondary).lineLimit(2)
                        }
                    }
                }
            }
        }
    }
}
