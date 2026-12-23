//
//  DownloadView.swift
//

import SwiftUI

struct DownloadItemView: View {
    @ObservedObject var downloadItem: DownloadItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ActiveDownloadHeader(
                name: downloadItem.filename ?? "",
                onCancel: { downloadItem.cancel() }
            )
            DownloadProgressView(
                progress: downloadItem.progress,
                sizeText: downloadItem.progressString,
                isRetrying: downloadItem.isRetrying
            )
        }
        .padding(12)
        .glassSubtle(cornerRadius: 12)
    }
}

struct CompletedDownloadItemView: View {
    @ObservedObject var downloadItem: DownloadItem
    @ObservedObject var manager: MultiDownloadManager

    var body: some View {
        CompletedDownloadRow(
            name: downloadItem.filename ?? "",
            onShowInFinder: { downloadItem.revealInFinder() },
            onDismiss: { manager.clearCompleted(downloadItem) }
        )
    }
}

struct MultipartDownloadItemView: View {
    @ObservedObject var group: MultipartDownloadGroup
    @ObservedObject private var coordinator = MultipartDownloadCoordinator
        .shared

    var body: some View {
        if group.isComplete {
            CompletedDownloadRow(
                name: group.title,
                onShowInFinder: revealInFinder,
                onDismiss: { coordinator.dismiss(group) }
            )
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ActiveDownloadHeader(
                    name: group.title,
                    onCancel: { coordinator.cancel(group) }
                )
                // Component progress is not published to this view, so refresh periodically.
                TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                    let progress = group.progress
                    DownloadProgressView(
                        progress: progress,
                        sizeText: sizeText(for: progress),
                        isRetrying: group.isRetrying
                    )
                }
            }
            .padding(12)
            .glassSubtle(cornerRadius: 12)
        }
    }

    private func sizeText(for progress: Double) -> String {
        let formatter = Prefs.byteFormatter
        let downloaded = Int64(Double(group.totalSize) * progress)
        return
            "\(formatter.string(fromByteCount: downloaded))/\(formatter.string(fromByteCount: Int64(group.totalSize)))"
    }

    private func revealInFinder() {
        let access = Prefs.startAccessingDownloadURL()
        defer { Prefs.stopAccessingDownloadURL(access) }
        NSWorkspace.shared.activateFileViewerSelecting([
            Prefs.downloadURL.appendingPathComponent(group.id)
        ])
    }
}

// MARK: - Parts shared by single and multipart downloads

private struct ActiveDownloadHeader: View {
    let name: String
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.circle.fill")
                .foregroundStyle(.blue)
            Text(name)
                .font(.callout.weight(.medium))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button(NSLocalizedString("Cancel", comment: ""), action: onCancel)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(
                    String(
                        format: NSLocalizedString(
                            "Cancel %@ download",
                            comment: ""
                        ),
                        name
                    )
                )
        }
    }
}

private struct DownloadProgressView: View {
    let progress: Double
    let sizeText: String
    let isRetrying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: progress)
            HStack {
                if isRetrying {
                    Text(
                        NSLocalizedString(
                            "Retrying download...",
                            comment: "Retrying a download"
                        )
                    )
                } else {
                    Text(sizeText)
                }
                Spacer()
                Text(
                    progress,
                    format: .percent.precision(.fractionLength(0))
                )
                .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

private struct CompletedDownloadRow: View {
    let name: String
    let onShowInFinder: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text(
                String(
                    format: NSLocalizedString("Downloaded %@", comment: ""),
                    name
                )
            )
            .lineLimit(1)
            .truncationMode(.middle)
            Spacer()
            Button(
                NSLocalizedString("Show in Finder", comment: ""),
                action: onShowInFinder
            )
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .accessibilityLabel(NSLocalizedString("Dismiss", comment: ""))
        }
        .padding(12)
        .glassSubtle(cornerRadius: 12)
    }
}

struct DownloadView: View {
    @ObservedObject private var manager = MultiDownloadManager.shared
    @ObservedObject private var coordinator = MultipartDownloadCoordinator
        .shared
    @State private var activeAlert: AppAlertType?

    private var singleActive: [DownloadItem] {
        manager.activeDownloads.filter { $0.filename?.contains("/") != true }
    }

    private var singleCompleted: [DownloadItem] {
        manager.completedDownloads.filter { $0.filename?.contains("/") != true }
    }

    private var hasDownloads: Bool {
        !singleActive.isEmpty || !singleCompleted.isEmpty
            || !coordinator.groups.isEmpty
    }

    private var listHeight: CGFloat {
        let activeGroups: Int = coordinator.groups.filter { !$0.isComplete }
            .count
        let completedGroups: Int = coordinator.groups.filter { $0.isComplete }
            .count
        let activeRows: Int = (singleActive.count + activeGroups) * 104
        let completedRows: Int = (singleCompleted.count + completedGroups) * 56
        return min(CGFloat(activeRows + completedRows + 4), 220)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    NSLocalizedString(
                        "Downloads",
                        comment: "Download queue heading"
                    ),
                    systemImage: "arrow.down.to.line"
                )
                .font(.headline)
                Spacer()
                Text(
                    "\(manager.activeDownloadCount) / \(MultiDownloadManager.maxConcurrentDownloads)"
                )
                .font(.headline.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel(
                    NSLocalizedString(
                        "Active downloads",
                        comment: "Active download count"
                    )
                )
            }
            if hasDownloads {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(coordinator.groups) { group in
                            MultipartDownloadItemView(group: group)
                        }
                        ForEach(singleActive) { item in
                            DownloadItemView(downloadItem: item)
                        }
                        ForEach(singleCompleted) { item in
                            CompletedDownloadItemView(
                                downloadItem: item,
                                manager: manager
                            )
                        }
                    }
                    .padding(2)
                }
                .frame(height: listHeight)
            } else {
                Text(
                    NSLocalizedString(
                        "No active downloads",
                        comment: "Empty download queue"
                    )
                )
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .onChangeCompat(of: manager.errorMessage) {
            if let message = manager.errorMessage {
                activeAlert = .downloadError(message: message)
                manager.errorMessage = nil
            }
        }
        .routedAlert(item: $activeAlert)
    }
}

extension View {
    /// `onChange` without parameters: new API on macOS 14+, deprecated-form fallback on macOS 13.
    @ViewBuilder
    func onChangeCompat<V: Equatable>(
        of value: V,
        _ action: @escaping () -> Void
    ) -> some View {
        if #available(macOS 14.0, *) {
            self.onChange(of: value) { action() }
        } else {
            self.onChange(of: value) { _ in action() }
        }
    }
}
