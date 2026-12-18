import SwiftUI
import UIKit
import CryptoKit

// =========================================================================
// 1. PERSONAL EXPENSE MODEL & VIETNAMESE BANK NOTIFICATION AUTO-PARSER
// =========================================================================
struct PersonalExpenseItem: Codable, Identifiable {
    var id: String
    var timestampUnix: Int
    var dateKey: String       // yyyy-MM-dd
    var isIncome: Bool        // true = Thu (+), false = Chi (-)
    var amountVnd: Int64
    var category: String
    var bankName: String
    var note: String
    var source: String        // "manual", "bank_auto", "paste"
    var dedupHash: String
}

enum BankAlertParser {
    static func parse(_ rawText: String) -> PersonalExpenseItem? {
        let text = rawText
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let lower = text.lowercased()

        var isIncome: Bool? = nil
        var amount: Int64 = 0

        // Match signed amount first: +5,000,000VND / -150.000đ / - 45,000 VND
        if let signed = firstMatch(
            pattern: "([+\\-−])\\s*(\\d{1,3}(?:[.,]\\d{3})+|\\d{4,12})\\s*(?:VND|VNĐ|đ|d\\b)?",
            in: text
        ), signed.count >= 3 {
            isIncome = (signed[1] == "+")
            amount = digitsToInt64(signed[2])
        } else if let plain = firstMatch(
            pattern: "(\\d{1,3}(?:[.,]\\d{3})+|\\d{4,12})\\s*(?:VND|VNĐ|đ)\\b",
            in: text
        ), plain.count >= 2 {
            amount = digitsToInt64(plain[1])
        }

        guard amount > 0 else { return nil }

        if isIncome == nil {
            if containsAny(lower, ["nhận tiền", "vừa nhận", "cộng", "được cộng", "chuyển đến", "ghi có", "received", "refund", "hoàn tiền", "lương"]) {
                isIncome = true
            } else {
                isIncome = false
            }
        }

        let bank = detectBank(lower)
        let note = extractNote(text)
        let category = autoCategorize(lower + " " + note.lowercased(), isIncome: isIncome ?? false)

        let hashInput = "\(isIncome == true ? "+" : "-")|\(amount)|\(bank)|\(lower)"
        let digest = SHA256.hash(data: Data(hashInput.utf8))
        let dedup = digest.prefix(12).map { String(format: "%02x", $0) }.joined()

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        let todayKey = fmt.string(from: Date())

        return PersonalExpenseItem(
            id: "bnk_\(dedup)",
            timestampUnix: Int(Date().timeIntervalSince1970),
            dateKey: todayKey,
            isIncome: isIncome ?? false,
            amountVnd: amount,
            category: category,
            bankName: bank,
            note: String(note.prefix(180)),
            source: "bank_auto",
            dedupHash: dedup
        )
    }

    static func parseBatch(_ multiLine: String) -> [PersonalExpenseItem] {
        let chunks = multiLine.components(separatedBy: .newlines)
        var out: [PersonalExpenseItem] = []
        var seen = Set<String>()
        for line in chunks {
            if let item = parse(line), seen.insert(item.dedupHash).inserted {
                out.append(item)
            }
        }
        if out.isEmpty, let single = parse(multiLine) {
            out.append(single)
        }
        return out
    }

    private static func firstMatch(pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let m = regex.firstMatch(in: text, options: [], range: range) else { return nil }
        var groups: [String] = []
        for i in 0..<m.numberOfRanges {
            let r = m.range(at: i)
            if r.location != NSNotFound, let sr = Range(r, in: text) {
                groups.append(String(text[sr]))
            } else {
                groups.append("")
            }
        }
        return groups
    }

    private static func digitsToInt64(_ raw: String) -> Int64 {
        let digits = raw.filter { $0.isNumber }
        return Int64(digits) ?? 0
    }

    private static func detectBank(_ lower: String) -> String {
        if containsAny(lower, ["vietcombank", "vcb"]) { return "Vietcombank" }
        if containsAny(lower, ["techcombank", "tcb"]) { return "Techcombank" }
        if containsAny(lower, ["mbbank", "mb bank", "mb "]) { return "MB Bank" }
        if containsAny(lower, ["bidv"]) { return "BIDV" }
        if containsAny(lower, ["vietinbank", "ctg"]) { return "VietinBank" }
        if containsAny(lower, ["acb"]) { return "ACB" }
        if containsAny(lower, ["tpbank", "tpb"]) { return "TPBank" }
        if containsAny(lower, ["vpbank", "vpb"]) { return "VPBank" }
        if containsAny(lower, ["agribank"]) { return "Agribank" }
        if containsAny(lower, ["sacombank"]) { return "Sacombank" }
        if containsAny(lower, ["vib"]) { return "VIB" }
        if containsAny(lower, ["cake"]) { return "Cake" }
        if containsAny(lower, ["momo"]) { return "MoMo" }
        if containsAny(lower, ["zalopay"]) { return "ZaloPay" }
        return "Ngân hàng"
    }

    private static func extractNote(_ text: String) -> String {
        if let m = firstMatch(pattern: "(?:ND|Noi dung|Nội dung|Ref|Content)\\s*[:\\-]\\s*(.+)$", in: text), m.count >= 2 {
            let s = m[1].trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
            if !s.isEmpty { return s }
        }
        return String(text.prefix(120))
    }

    private static func autoCategorize(_ lower: String, isIncome: Bool) -> String {
        if isIncome {
            if containsAny(lower, ["luong", "lương", "salary", "thuong", "thưởng", "bonus"]) { return "Lương & Thưởng" }
            if containsAny(lower, ["hoan tien", "hoàn tiền", "refund"]) { return "Hoàn tiền" }
            return "Thu nhập khác"
        }
        if containsAny(lower, ["grabfood", "shopeefood", "highlands", "phuc long", "starbucks", "kfc", "cafe", "coffee", "tra sua", "trà sữa", "com ", "cơm ", "pho ", "phở ", "bun ", "bún ", "nha hang", "winmart", "circle k", "gs25"]) { return "Ăn uống" }
        if containsAny(lower, ["grab", "be ", "xanh sm", "xang", "xăng", "petrolimex", "ve xe", "gui xe", "vetc", "epass", "vietjet"]) { return "Di chuyển" }
        if containsAny(lower, ["shopee", "lazada", "tiki", "tiktok", "uniqlo", "mua sam", "dien may", "cellphones"]) { return "Mua sắm" }
        if containsAny(lower, ["evn", "dien luc", "tiền điện", "tien dien", "nuoc", "nước", "internet", "fpt", "viettel", "vnpt", "thue nha", "thuê nhà"]) { return "Hóa đơn & Nhà" }
        if containsAny(lower, ["hoc", "học", "sach", "sách", "ielts", "course", "udemy"]) { return "Học tập" }
        return "Chi tiêu khác"
    }

    private static func containsAny(_ hay: String, _ needles: [String]) -> Bool {
        for n in needles {
            if hay.contains(n) { return true }
        }
        return false
    }
}

// =========================================================================
// 2. DAILY INCOME & EXPENSE TRACKER UI (iPHONE & iPAD)
// =========================================================================
struct ExpenseTrackerView: View {
    @EnvironmentObject var appState: AppState
    @State private var filterMode: Int = 0 // 0=All, 1=Thu (+), 2=Chi (-)
    @State private var showAddSheet: Bool = false
    @State private var showPasteSheet: Bool = false
    @State private var showAutoGuideSheet: Bool = false

    @State private var newIsIncome: Bool = false
    @State private var newAmountStr: String = ""
    @State private var newCategory: String = "Ăn uống"
    @State private var newBank: String = "Tiền mặt"
    @State private var newNote: String = ""
    @State private var pasteBuffer: String = ""
    @State private var toastMsg: String = ""

    private let expenseCats = ["Ăn uống", "Di chuyển", "Mua sắm", "Hóa đơn & Nhà", "Học tập", "Chi tiêu khác"]
    private let incomeCats = ["Lương & Thưởng", "Hoàn tiền", "Thu nhập khác"]

    private var currentMonthPrefix: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM"
        return fmt.string(from: Date())
    }

    private var todayKey: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date())
    }

    private var monthIncome: Int64 {
        appState.localState.expenses
            .filter { $0.isIncome && $0.dateKey.hasPrefix(currentMonthPrefix) }
            .reduce(0) { $0 + $1.amountVnd }
    }

    private var monthExpense: Int64 {
        appState.localState.expenses
            .filter { !$0.isIncome && $0.dateKey.hasPrefix(currentMonthPrefix) }
            .reduce(0) { $0 + $1.amountVnd }
    }

    private var filteredItems: [PersonalExpenseItem] {
        appState.localState.expenses
            .filter { item in
                if filterMode == 1 { return item.isIncome }
                if filterMode == 2 { return !item.isIncome }
                return true
            }
            .sorted { $0.timestampUnix > $1.timestampUnix }
    }

    private func formatVnd(_ value: Int64) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        return (f.string(from: NSNumber(value: value)) ?? "\(value)") + " đ"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // KPI Summary Cards
                HStack(spacing: 10) {
                    kpiCard(title: "Thu tháng này", value: "+\(formatVnd(monthIncome))", color: .green)
                    kpiCard(title: "Chi tháng này", value: "-\(formatVnd(monthExpense))", color: .red)
                    kpiCard(title: "Cân đối", value: formatVnd(monthIncome - monthExpense), color: (monthIncome - monthExpense) >= 0 ? .blue : .orange)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                // Quick Bank Notification Action Bar
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button {
                            if let clip = UIPasteboard.general.string, !clip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                let added = appState.importBankAlertsText(clip)
                                toastMsg = added > 0 ? "✓ Đã tự ghi \(added) giao dịch từ Clipboard!" : "Không thấy số tiền ngân hàng trong Clipboard."
                            } else {
                                showPasteSheet = true
                            }
                        } label: {
                            Label("Dán nhanh SMS Ngân hàng", systemImage: "doc.on.clipboard.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)

                        Button {
                            showPasteSheet = true
                        } label: {
                            Label("Nhập hàng loạt", systemImage: "text.badge.plus")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            showAutoGuideSheet = true
                        } label: {
                            Label("Bật Tự Động Bắt Thông Báo", systemImage: "bolt.fill")
                        }
                        .buttonStyle(.bordered)
                        .tint(.orange)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }

                if !toastMsg.isEmpty {
                    Text(toastMsg)
                        .font(.caption.bold())
                        .foregroundColor(.green)
                        .padding(.bottom, 4)
                }

                Picker("Lọc", selection: $filterMode) {
                    Text("Tất cả (\(appState.localState.expenses.count))").tag(0)
                    Text("Khoản Thu (+)").tag(1)
                    Text("Khoản Chi (-)").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

                if filteredItems.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "banknote.fill")
                            .font(.system(size: 46))
                            .foregroundColor(.secondary)
                        Text("Chưa có giao dịch thu chi nào.\nBấm '+ Thêm' hoặc 'Dán nhanh SMS Ngân hàng' / 'Bật Tự Động Bắt Thông Báo' để app tự ghi nhận cộng/trừ tiền!")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    Spacer()
                } else {
                    List {
                        ForEach(filteredItems) { item in
                            HStack(spacing: 12) {
                                Image(systemName: item.isIncome ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(item.isIncome ? .green : .red)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.note.isEmpty ? item.category : item.note)
                                        .font(.subheadline.bold())
                                        .lineLimit(2)
                                    HStack(spacing: 6) {
                                        Text(item.category)
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.15))
                                            .cornerRadius(6)
                                        if !item.bankName.isEmpty {
                                            Text(item.bankName)
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                        Text(item.dateKey)
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                        if item.source == "bank_auto" {
                                            Text("AUTO")
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundColor(.green)
                                        }
                                    }
                                }
                                Spacer()
                                Text((item.isIncome ? "+" : "-") + formatVnd(item.amountVnd))
                                    .font(.subheadline.bold())
                                    .foregroundColor(item.isIncome ? .green : .red)
                            }
                            .padding(.vertical, 3)
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { filteredItems[$0].id }
                            appState.deleteExpenses(ids: ids)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Thu Chi Hằng Ngày")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Label("Thêm", systemImage: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) { addExpenseSheet }
            .sheet(isPresented: $showPasteSheet) { pasteBankSheet }
            .sheet(isPresented: $showAutoGuideSheet) { autoShortcutGuideSheet }
        }
    }

    private func kpiCard(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption2.bold()).foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private var addExpenseSheet: some View {
        NavigationStack {
            Form {
                Picker("Loại giao dịch", selection: $newIsIncome) {
                    Text("Khoản Chi (-)").tag(false)
                    Text("Khoản Thu (+)").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: newIsIncome) { inc in
                    newCategory = inc ? "Lương & Thưởng" : "Ăn uống"
                }

                TextField("Số tiền (VND, VD: 50000)", text: $newAmountStr)
                    .keyboardType(.numberPad)

                Picker("Danh mục", selection: $newCategory) {
                    ForEach(newIsIncome ? incomeCats : expenseCats, id: \.self) { c in
                        Text(c).tag(c)
                    }
                }

                TextField("Nguồn / Ngân hàng (VD: Vietcombank, MB, Tiền mặt)", text: $newBank)
                TextField("Ghi chú (VD: Ăn trưa, Tiền xăng...)", text: $newNote)
            }
            .navigationTitle("Ghi Khoản Thu / Chi")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { showAddSheet = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        let digits = newAmountStr.filter { $0.isNumber }
                        guard let amt = Int64(digits), amt > 0 else { return }
                        appState.addManualExpense(isIncome: newIsIncome, amountVnd: amt, category: newCategory, bankName: newBank, note: newNote)
                        newAmountStr = ""
                        newNote = ""
                        showAddSheet = false
                    }
                }
            }
        }
    }

    private var pasteBankSheet: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("Dán 1 hoặc nhiều tin nhắn / thông báo cộng trừ tiền ngân hàng (hỗ trợ VCB, TCB, MB, BIDV, VietinBank, ACB, TPBank, VPBank, Agribank, MoMo, ZaloPay):")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                TextEditor(text: $pasteBuffer)
                    .frame(height: 180)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.4)))
                Button("Phân Tích & Tự Động Ghi Sổ") {
                    let count = appState.importBankAlertsText(pasteBuffer)
                    toastMsg = count > 0 ? "✓ Đã ghi tự động \(count) giao dịch ngân hàng!" : "Không tìm thấy giao dịch hợp lệ hoặc bị trùng."
                    pasteBuffer = ""
                    showPasteSheet = false
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                Spacer()
            }
            .padding()
            .navigationTitle("Nhập Thông Báo Ngân Hàng")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Đóng") { showPasteSheet = false } }
            }
        }
    }

    private var autoShortcutGuideSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("⚡ Cách Bật Tự Động Ghi Nhận Thông Báo Ngân Hàng (An Toàn 100% Chuẩn Apple)")
                        .font(.headline)
                    Text("Vì Apple bảo mật không cho app bên thứ 3 tự đọc lén SMS, bạn chỉ cần tạo **1 Tự động hóa (Automation)** trong ứng dụng **Phím tắt (Shortcuts)** có sẵn của iPhone/iPad (mất đúng 30 giây):")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("1. Mở app **Phím tắt (Shortcuts)** → chọn tab **Tự động hóa (Automation)** → bấm dấu **+**.")
                        Text("2. Chọn **Tin nhắn (Message)** → ô *Tin nhắn chứa (Message Contains)* gõ: `VND` (hoặc tạo thêm 1 cái cho chữ `đ`).")
                        Text("3. Tích chọn **Chạy ngay lập tức (Run Immediately)** → bấm **Tiếp (Next)**.")
                        Text("4. Chọn **Thêm tác vụ** → tìm **Mã hóa URL (URL Encode)** cho *Nội dung tin nhắn (Shortcut Input)*.")
                        Text("5. Thêm tác vụ **Mở URL (Open URLs)** với địa chỉ:")
                        Text("vietdunghub://bank?text=[Văn bản đã mã hóa URL]")
                            .font(.system(.footnote, design: .monospaced))
                            .padding(8)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(8)
                            .textSelection(.enabled)
                    }
                    .font(.subheadline)

                    Divider()
                    Button("Thử nghiệm ngay bằng tin nhắn mẫu Vietcombank (+5.000.000 đ)") {
                        _ = appState.importBankAlertsText("Vietcombank TK 0123xxx +5,000,000 VND. ND: LUONG THANG 12")
                        toastMsg = "✓ Đã ghi thử nghiệm khoản Thu +5.000.000 đ!"
                        showAutoGuideSheet = false
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
            }
            .navigationTitle("Tự Động Hóa Ngân Hàng")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Đóng") { showAutoGuideSheet = false } }
            }
        }
    }
}
