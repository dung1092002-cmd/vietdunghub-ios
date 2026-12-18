import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Least-Privilege Google Drive Sync Folder Manager using Apple Security-Scoped Bookmarks.
/// The app ONLY ever gains access to the SINGLE folder (`VietDungHub_Sync`) explicitly chosen by the user —
/// zero access to other Drive files, Photos, Contacts, Messages, or personal data.
final class AutoSyncFolderManager {
    static let shared = AutoSyncFolderManager()
    private let bookmarkKey = "vdhub_scoped_sync_folder_bookmark"

    var hasAuthorizedFolder: Bool {
        UserDefaults.standard.data(forKey: bookmarkKey) != nil
    }

    func saveBookmark(for folderUrl: URL) -> Bool {
        let accessed = folderUrl.startAccessingSecurityScopedResource()
        defer { if accessed { folderUrl.stopAccessingSecurityScopedResource() } }
        do {
            let data = try folderUrl.bookmarkData(
                options: .minimalBookmark,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(data, forKey: bookmarkKey)
            return true
        } catch {
            return false
        }
    }

    func clearBookmark() {
        UserDefaults.standard.removeObject(forKey: bookmarkKey)
    }

    func resolveFolderUrl() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale) else {
            return nil
        }
        if isStale {
            _ = saveBookmark(for: url)
        }
        return url
    }

    /// Reads all peer `.vdupk` mailboxes inside the single authorized folder (strict 16 MB cap per file).
    func readPeerMailboxes(excluding ownFileName: String) -> [(fileName: String, data: Data)] {
        guard let folder = resolveFolderUrl() else { return [] }
        let accessed = folder.startAccessingSecurityScopedResource()
        defer { if accessed { folder.stopAccessingSecurityScopedResource() } }

        guard let items = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var results: [(String, Data)] = []
        for url in items {
            let name = url.lastPathComponent
            guard name.hasSuffix(".vdupk"), name != ownFileName else { continue }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size > 0 && size <= 16 * 1024 * 1024 else { continue }
            if let data = try? Data(contentsOf: url) {
                results.append((name, data))
            }
        }
        return results
    }

    /// Atomically writes ONLY this device's own encrypted `.vdupk` mailbox (never overwrites PC or peer files!).
    func writeOwnMailbox(fileName: String, data: Data) -> Bool {
        guard let folder = resolveFolderUrl() else { return false }
        let accessed = folder.startAccessingSecurityScopedResource()
        defer { if accessed { folder.stopAccessingSecurityScopedResource() } }

        let target = folder.appendingPathComponent(fileName)
        do {
            try data.write(to: target, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}

struct SyncFolderPickerSheet: UIViewControllerRepresentable {
    let onPicked: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPicked: onPicked) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPicked: (URL) -> Void
        init(onPicked: @escaping (URL) -> Void) { self.onPicked = onPicked }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let first = urls.first {
                onPicked(first)
            }
        }
    }
}
