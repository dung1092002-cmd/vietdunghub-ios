import SwiftUI

struct StandaloneTasksView: View {
    @EnvironmentObject var appState: AppState
    @State private var showAddSheet: Bool = false
    @State private var newTitle: String = ""
    @State private var newCategory: String = "Dự án cá nhân"
    @State private var newMission: String = "2D / 3D"
    @State private var newNotes: String = ""
    @State private var filterDone: Int = 0 // 0=All, 1=Pending, 2=Done

    private var filteredTasks: [PersonalTaskItem] {
        appState.localState.tasks.filter { t in
            if filterDone == 1 { return !t.done }
            if filterDone == 2 { return t.done }
            return true
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Bộ lọc", selection: $filterDone) {
                    Text("Tất cả (\(appState.localState.tasks.count))").tag(0)
                    Text("Chưa làm").tag(1)
                    Text("Đã xong").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                if filteredTasks.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "checklist")
                            .font(.system(size: 46))
                            .foregroundColor(.secondary)
                        Text("Chưa có đầu việc nào.\nBấm '+ Thêm việc' để dùng độc lập trên iPad hoặc cập nhật danh sách dự án từ PC / Google Drive.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    Spacer()
                } else {
                    List {
                        ForEach(filteredTasks) { task in
                            HStack(alignment: .top, spacing: 12) {
                                Button {
                                    appState.toggleTaskDone(id: task.id)
                                } label: {
                                    Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundColor(task.done ? .green : .blue)
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(task.title)
                                        .font(.headline)
                                        .strikethrough(task.done)
                                    HStack(spacing: 8) {
                                        Text(task.category)
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.15))
                                            .cornerRadius(6)
                                        if !task.mission.isEmpty {
                                            Text(task.mission)
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                        if !task.workDate.isEmpty {
                                            Text(task.workDate)
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    if !task.notes.isEmpty {
                                        Text(task.notes)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { filteredTasks[$0].id }
                            appState.deleteTasks(ids: ids)
                        }
                    }
                }
            }
            .navigationTitle("Công Việc & Ghi Chú")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Label("Thêm việc", systemImage: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                NavigationStack {
                    Form {
                        Section("Nội dung công việc / ghi chú kỹ thuật") {
                            TextField("Tên công việc...", text: $newTitle)
                            TextField("Dự án / Phân mục", text: $newCategory)
                            TextField("Nhiệm vụ (VD: 2D, 3D, Khuôn, IELTS)", text: $newMission)
                            TextField("Ghi chú chi tiết", text: $newNotes, axis: .vertical)
                                .lineLimit(2...5)
                        }
                    }
                    .navigationTitle("Thêm Công Việc Mới")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Hủy") { showAddSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Lưu") {
                                let t = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !t.isEmpty else { return }
                                appState.addPersonalTask(title: t, category: newCategory, mission: newMission, notes: newNotes)
                                newTitle = ""
                                newNotes = ""
                                showAddSheet = false
                            }
                        }
                    }
                }
            }
        }
    }
}
