import SwiftUI

@main
struct VietDungHubApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootContainerView()
                    .environmentObject(appState)
                    .blur(radius: (appState.requireBiometricLock && !appState.isUnlocked) ? 18 : 0)
                    .disabled(appState.requireBiometricLock && !appState.isUnlocked)

                if appState.requireBiometricLock && !appState.isUnlocked {
                    VStack(spacing: 18) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 56))
                            .foregroundColor(.blue)
                        Text("Việt Dũng Hub Đang Khóa Bảo Mật")
                            .font(.title2.bold())
                        Text("Xác thực Face ID / Touch ID hoặc mật mã iPad để mở ứng dụng.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        Button {
                            appState.unlockWithBiometrics()
                        } label: {
                            Label("Mở Khóa Bằng Face ID / Touch ID", systemImage: "faceid")
                                .font(.headline)
                                .padding(.horizontal, 12)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(28)
                    .background(.ultraThickMaterial)
                    .cornerRadius(24)
                    .shadow(radius: 16)
                    .padding()
                }
            }
            .onAppear {
                appState.autoReconnectOnLaunch()
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .background {
                    appState.lockIfRequired()
                } else if newPhase == .active && appState.requireBiometricLock && !appState.isUnlocked {
                    appState.unlockWithBiometrics()
                }
            }
            .onOpenURL { url in
                // Handle iOS Shortcuts Automation: vietdunghub://bank?text=...
                guard url.scheme?.lowercased() == "vietdunghub",
                      url.host?.lowercased() == "bank",
                      let comp = URLComponents(url: url, resolvingAgainstBaseURL: false),
                      let raw = comp.queryItems?.first(where: { $0.name == "text" })?.value else { return }
                _ = appState.importBankAlertsText(raw)
            }
        }
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case learning = "Học Tập"
    case ai = "AI Riêng"
    case expenses = "Thu Chi"
    case remote = "Điều Khiển PC"
    case modules = "Mở Rộng OTA"
    case connection = "Drive & PC"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .learning: return "book.fill"
        case .ai: return "sparkles"
        case .expenses: return "banknote.fill"
        case .remote: return "desktopcomputer"
        case .modules: return "square.grid.2x2.fill"
        case .connection: return "icloud.and.arrow.down.fill"
        }
    }
}

struct RootContainerView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.horizontalSizeClass) var sizeClass
    @State private var selectedTab: AppTab = .learning
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        if sizeClass == .regular {
            // iPad Split-View Layout — Direct Button-based sidebar (100% reliable on iPadOS 16..27)
            NavigationSplitView(columnVisibility: $columnVisibility) {
                List {
                    ForEach(AppTab.allCases) { tab in
                        Button {
                            selectedTab = tab
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: tab.icon)
                                    .frame(width: 22)
                                    .foregroundColor(selectedTab == tab ? .white : .blue)
                                Text(tab.rawValue)
                                    .font(.body.weight(selectedTab == tab ? .semibold : .regular))
                                    .foregroundColor(selectedTab == tab ? .white : .primary)
                                Spacer()
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(selectedTab == tab ? Color.blue : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .navigationTitle("Việt Dũng Hub")
                .safeAreaInset(edge: .bottom) {
                    ConnectionPillBar()
                        .padding(12)
                }
            } detail: {
                tabContent(selectedTab)
                    .id(selectedTab)
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            // iPhone Tab Layout
            TabView(selection: $selectedTab) {
                ForEach(AppTab.allCases) { tab in
                    tabContent(tab)
                        .tabItem {
                            Label(tab.rawValue, systemImage: tab.icon)
                        }
                        .tag(tab)
                }
            }
        }
    }

    @ViewBuilder
    private func tabContent(_ tab: AppTab) -> some View {
        switch tab {
        case .learning:
            LearningHubView()
        case .ai:
            IndependentAiStudioView()
        case .expenses:
            ExpenseTrackerView()
        case .remote:
            RemoteDesktopView()
        case .modules:
            DynamicModulesView()
        case .connection:
            PairingAndSettingsView()
        }
    }
}

struct ConnectionPillBar: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(appState.isConnected ? Color.green : Color.blue)
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(appState.isConnected ? appState.pcName : "Chế độ Độc lập")
                    .font(.caption.bold())
                    .lineLimit(1)
                Text(appState.activeRouteLabel)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(10)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }
}
