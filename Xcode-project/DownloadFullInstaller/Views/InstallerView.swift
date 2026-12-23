//
//  InstallerView.swift
//
//  Created by Armin Briegel on 2021-06-15
//  Modified by Emilio P Egido on 2025-12-03
//

import SwiftUI

struct InstallerView: View {
    @ObservedObject var product: Product
    @ObservedObject var multiDownloadManager = MultiDownloadManager.shared
    @State var isCreatingInstaller = false
    @State private var activeAlert: AppAlertType?
    @State private var isDownloaded = false

    /// Computed property for the installer filename
    var installerFilename: String {
        "InstallAssistant-\(product.productVersion ?? "V")-\(product.buildVersion ?? "B").pkg"
    }

    private var isDownloading: Bool {
        multiDownloadManager.isDownloading(filename: installerFilename)
    }

    /// Check if the installer has been downloaded
    /// This checks the file system and should only be called after sandbox is initialized
    private func checkIfDownloaded() {
        // A finished download is moved here before it is listed as completed, so the disk is enough
        isDownloaded = Prefs.downloadedFileExists(named: installerFilename)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                IconView(product: product)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(product.title ?? "<no title>")
                            .font(.title3.weight(.semibold))
                            .lineLimit(1)
                        Text(product.productVersion ?? "<no version>")
                            .font(.title3)
                            .fixedSize()
                        Text(product.buildVersion ?? "<no build>")
                            .font(.body)
                            .fixedSize()
                        Spacer(minLength: 4)

                        Button(action: download) {
                            Label(
                                NSLocalizedString(
                                    "Download",
                                    comment: "Download button"
                                ),
                                systemImage: "arrow.down.circle"
                            )
                        }
                        .help(
                            String(
                                format: NSLocalizedString(
                                    "Download %@ %@ (%@) Installer",
                                    comment: ""
                                ),
                                product.osName ?? "",
                                product.productVersion ?? "",
                                product.buildVersion ?? ""
                            )
                        )
                        .disabled(isDownloading)
                        .buttonStyle(.borderedProminent)
                        .opacity(isDownloading ? 0.4 : 1.0)
                    }

                    HStack(spacing: 8) {
                        if isDownloaded {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.green)
                                .help(
                                    NSLocalizedString(
                                        "This installer has been downloaded",
                                        comment: ""
                                    )
                                )
                        }
                        Text(product.postDate, style: .date)
                        Text(
                            Prefs.byteFormatter.string(
                                fromByteCount: Int64(
                                    product.installAssistantSize
                                )
                            )
                        )
                        Spacer()

                        Button(action: createInstallerApp) {
                            if isCreatingInstaller {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .frame(width: 20, height: 20)
                            } else {
                                Label(
                                    NSLocalizedString(
                                        "Create Installer App",
                                        comment: "Create installer action"
                                    ),
                                    systemImage:
                                        "square.and.arrow.down.on.square"
                                )
                            }
                        }
                        .help(
                            String(
                                format: NSLocalizedString(
                                    "Create Installer App from %@ %@ (%@)",
                                    comment: ""
                                ),
                                product.osName ?? "<no os>",
                                product.productVersion ?? "<no version>",
                                product.buildVersion ?? "<no build>"
                            )
                        )
                        .disabled(isDownloading || isCreatingInstaller)
                        .buttonStyle(.bordered)
                        .opacity(
                            isDownloading || isCreatingInstaller ? 0.4 : 1.0
                        )
                    }
                    .font(.body)
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 16)
        .contentShape(Rectangle())
        .contextMenu {
            Button(action: {
                if let text = product.installAssistantURL?.absoluteString {
                    print("InstallAssistant URL copied to clipboard")
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(text, forType: .string)
                }
            }) {
                Image(systemName: "doc.on.clipboard")
                let package =
                    (product.installAssistantURL?.absoluteString.components(
                        separatedBy: "/"
                    ).last ?? "")
                Text(
                    String(
                        format: NSLocalizedString(
                            "Copy %@ %@ (%@) %@ URL",
                            comment: ""
                        ),
                        product.osName ?? "",
                        product.productVersion ?? "",
                        product.buildVersion ?? "",
                        package
                    )
                )
            }
        }
        .routedAlert(item: $activeAlert) { alert in
            if case .replaceFile(let filename) = alert {
                startDownload(filename: filename, replacing: true)
            }
        }
        .onAppear {
            // Check if downloaded after view appears, ensuring sandbox is fully initialized
            checkIfDownloaded()
        }
        .onChangeCompat(of: multiDownloadManager.completedDownloads) {
            // Update download status when downloads complete
            checkIfDownloaded()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .downloadPathChanged)
        ) { _ in
            checkIfDownloaded()
        }
    }

    private func download() {
        let filename = installerFilename
        if let shortage = DiskSpace.shortage(
            forDownloadSize: Int64(product.installAssistantSize)
        ) {
            activeAlert = shortage
            return
        }
        guard multiDownloadManager.canStartNewDownload else {
            activeAlert = .maxDownloads
            print(
                "Maximum concurrent downloads reached (3). Please wait for a download to complete"
            )
            return
        }
        guard !multiDownloadManager.isDownloading(filename: filename) else {
            return
        }
        if Prefs.downloadedFileExists(named: filename) {
            activeAlert = .replaceFile(filename: filename)
        } else {
            startDownload(filename: filename, replacing: false)
        }
    }

    private func startDownload(filename: String, replacing: Bool) {
        do {
            _ = try multiDownloadManager.startDownload(
                url: product.installAssistantURL,
                filename: filename,
                replacing: replacing
            )
        } catch {
            activeAlert = .downloadError(message: error.localizedDescription)
        }
    }

    func createInstallerApp() {
        let filename = installerFilename
        let destination = Prefs.downloadURL
        let pkgPath = destination.appendingPathComponent(filename).path

        let accessStarted = Prefs.startAccessingDownloadURL()

        guard FileManager.default.fileExists(atPath: pkgPath) else {
            Prefs.stopAccessingDownloadURL(accessStarted)
            let folderName = destination.lastPathComponent
            activeAlert = .installerCreation(
                title: NSLocalizedString(
                    "Error Creating Installer",
                    comment: ""
                ),
                message: String(
                    format: NSLocalizedString(
                        "The installer package %@ does not exist in the %@ folder. Please download it first.",
                        comment: ""
                    ),
                    filename,
                    folderName
                )
            )
            return
        }

        isCreatingInstaller = true

        let pkgURL = URL(fileURLWithPath: pkgPath)
        NSWorkspace.shared.open(
            pkgURL,
            configuration: NSWorkspace.OpenConfiguration()
        ) { _, error in
            Prefs.stopAccessingDownloadURL(accessStarted)

            Task { @MainActor in
                isCreatingInstaller = false

                if let error {
                    activeAlert = .installerCreation(
                        title: NSLocalizedString(
                            "Error Creating Installer",
                            comment: ""
                        ),
                        message: String(
                            format: NSLocalizedString(
                                "Failed to create installer app. Error: %@",
                                comment: ""
                            ),
                            error.localizedDescription
                        )
                    )
                }
            }
        }
    }
}

struct FirmwareView: View {
    let firmware: FirmwareProduct
    @ObservedObject var multiDownloadManager = MultiDownloadManager.shared
    @State private var activeAlert: AppAlertType?
    @State private var isDownloaded = false

    private var isDownloading: Bool {
        multiDownloadManager.isDownloading(filename: firmware.filename)
    }

    private func checkIfDownloaded() {
        // A finished download is moved here before it is listed as completed, so the disk is enough
        isDownloaded = Prefs.downloadedFileExists(named: firmware.filename)
    }

    private func download() {
        if let shortage = DiskSpace.shortage(
            forDownloadSize: Int64(firmware.size)
        ) {
            activeAlert = shortage
            return
        }
        guard multiDownloadManager.canStartNewDownload else {
            activeAlert = .maxDownloads
            return
        }
        guard !isDownloading else { return }
        if Prefs.downloadedFileExists(named: firmware.filename) {
            activeAlert = .replaceFile(filename: firmware.filename)
        } else {
            startDownload(replacing: false)
        }
    }

    private func startDownload(replacing: Bool) {
        do {
            _ = try multiDownloadManager.startDownload(
                url: firmware.url,
                filename: firmware.filename,
                replacing: replacing
            )
        } catch {
            activeAlert = .downloadError(message: error.localizedDescription)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                FirmwareIconView(firmware: firmware)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text("macOS \(firmware.osName)")
                            .font(.title3.weight(.semibold))
                            .lineLimit(1)
                        Text(firmware.productVersion)
                            .font(.title3)
                            .fixedSize()
                        Text(firmware.buildVersion)
                            .font(.body)
                            .fixedSize()
                        Spacer(minLength: 4)

                        Button(action: download) {
                            Label(
                                NSLocalizedString(
                                    "Download",
                                    comment: "Download button"
                                ),
                                systemImage: "arrow.down.circle"
                            )
                        }
                        .help(
                            String(
                                format: NSLocalizedString(
                                    "Download %@ %@ (%@) Firmware",
                                    comment: ""
                                ),
                                firmware.osName,
                                firmware.productVersion,
                                firmware.buildVersion
                            )
                        )
                        .disabled(isDownloading)
                        .buttonStyle(.borderedProminent)
                        .opacity(isDownloading ? 0.4 : 1.0)
                    }

                    HStack(spacing: 8) {
                        if isDownloaded {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.green)
                                .help(
                                    NSLocalizedString(
                                        "This firmware has been downloaded",
                                        comment: ""
                                    )
                                )
                        }
                        Text(firmware.postDate, style: .date)
                        Text(
                            Prefs.byteFormatter.string(
                                fromByteCount: Int64(firmware.size)
                            )
                        )
                        Spacer()
                    }
                    .font(.body)
                }
            }
            .padding(16)
            .glassCard(cornerRadius: 16)
            .contentShape(Rectangle())
            .contextMenu {
                Button(action: {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(firmware.url.absoluteString, forType: .string)
                }) {
                    Image(systemName: "doc.on.clipboard")
                    Text(
                        String(
                            format: NSLocalizedString(
                                "Copy %@ %@ (%@) %@ URL",
                                comment: ""
                            ),
                            firmware.osName,
                            firmware.productVersion,
                            firmware.buildVersion,
                            firmware.filename
                        )
                    )
                }
            }
            .routedAlert(item: $activeAlert) { alert in
                if case .replaceFile = alert { startDownload(replacing: true) }
            }
            .onAppear {
                checkIfDownloaded()
            }
            .onChangeCompat(of: multiDownloadManager.completedDownloads) {
                checkIfDownloaded()
            }
            .onReceive(
                NotificationCenter.default.publisher(for: .downloadPathChanged)
            ) { _ in
                checkIfDownloaded()
            }
        }
    }

    struct FirmwareIconView: View {
        let firmware: FirmwareProduct

        private var isBetaBuild: Bool {
            firmware.buildVersion.range(
                of: "[a-z]$",
                options: .regularExpression
            ) != nil
        }

        var body: some View {
            OSIcon(name: iconName(forOS: firmware.osName), isBeta: isBetaBuild)
        }
    }

    struct InstallerView_Previews: PreviewProvider {
        static var previews: some View {
            let catalog = SUCatalog()

            if let preview_product = catalog.installers.first {
                InstallerView(product: preview_product)
            }
        }
    }
}
