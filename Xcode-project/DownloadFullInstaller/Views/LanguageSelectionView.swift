//
//  LanguageSelectionView.swift
//  Created for language selection dialog implementation
//
//  Created by Emilio P Egido on 2025-08-25
//

import AppKit
import SwiftUI

struct LanguageSelectionView: View {
    @ObservedObject var languageManager: LanguageManager
    @Binding var isPresented: Bool
    @State private var selectedLanguage: String
    @State private var activeAlert: AppAlertType?

    init(languageManager: LanguageManager, isPresented: Binding<Bool>) {
        self.languageManager = languageManager
        _isPresented = isPresented
        _selectedLanguage = State(initialValue: languageManager.currentLanguage)
    }

    var body: some View {
        ZStack {
            GlassBackground()

            VStack(spacing: 0) {
                // Header with globe icon
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(.blue.opacity(0.12))
                            .frame(width: 54, height: 54)
                        Image(systemName: "globe")
                            .font(.system(size: 26, weight: .medium))
                            .foregroundStyle(.blue)
                    }

                    Text(NSLocalizedString("Language Selection", comment: ""))
                        .font(.title3)
                        .fontWeight(.semibold)
                }
                .padding(.top, 28)
                .padding(.bottom, 20)

                // Language list
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 0) {
                        ForEach(languageManager.availableLanguages, id: \.code)
                        { language in
                            LanguageRow(
                                language: language,
                                isSelected: selectedLanguage == language.code,
                                action: {
                                    selectedLanguage = language.code
                                }
                            )
                        }
                    }
                }
                .frame(height: 300)
                .glassCard(cornerRadius: 14)
                .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
                .padding(.horizontal, 24)

                // Action buttons row
                HStack(spacing: 12) {
                    Button(NSLocalizedString("Cancel", comment: "")) {
                        isPresented = false
                    }
                    .keyboardShortcut(.escape)

                    Spacer()

                    Button(NSLocalizedString("Continue", comment: "")) {
                        // Relaunch right away, but ask first if it would
                        // cancel downloads in progress
                        if MultiDownloadManager.shared.activeDownloadCount == 0
                            || confirmRestartWithDownloads()
                        {
                            applyLanguageAndRelaunch()
                        }
                    }
                    .keyboardShortcut(.return)
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        selectedLanguage == languageManager.currentLanguage
                    )
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Divider with clear app settings section
                VStack(spacing: 12) {
                    Divider()
                        .padding(.horizontal, 24)

                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.orange)

                        Text(
                            NSLocalizedString(
                                "Clear app settings?",
                                comment: ""
                            )
                        )
                        .font(.body)
                        .foregroundStyle(.primary)

                        Spacer()

                        Button(NSLocalizedString("Yes", comment: "")) {
                            activeAlert = .warningSettings
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(.regularMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.orange.opacity(0.25), lineWidth: 1)
                    )
                    .padding(.horizontal, 24)
                }
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .frame(width: 420, height: 590)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .onAppear {
            // Load languages when view appears, ensuring sandbox is fully initialized
            languageManager.loadLanguagesIfNeeded()
            // Update selected language to match current language after loading
            selectedLanguage = languageManager.currentLanguage
        }
        .appAlert(item: $activeAlert) { alertType in
            switch alertType {
            case .warningSettings:
                Prefs.delPlist()
                isPresented = false
            default:
                break
            }
        }
    }

    /// Asks before restarting cancels the downloads in progress.
    /// A modal NSAlert is used instead of a SwiftUI alert: download progress
    /// redraws the views several times a second, and a SwiftUI alert inside
    /// this sheet is rebuilt each time, so its buttons stop responding.
    private func confirmRestartWithDownloads() -> Bool {
        let alertType = AppAlertType.restartRequired
        let alert = NSAlert()
        alert.messageText = alertType.title
        alert.informativeText = alertType.message
        alert.addButton(withTitle: alertType.primaryButtonText)
        alert.addButton(withTitle: alertType.dismissButtonText)
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Saves the selected language, closes this sheet and quits and reopens
    /// the app so the language takes effect. If the app cannot relaunch, it
    /// keeps running and the new language applies on the next launch.
    private func applyLanguageAndRelaunch() {
        languageManager.setLanguage(selectedLanguage)
        isPresented = false
        AppRelauncher.relaunch()
    }
}

struct LanguageRow: View {
    let language: SupportedLanguage
    let isSelected: Bool
    let action: () -> Void

    private func flagEmoji(for languageCode: String) -> String {
        switch languageCode {
        case "ar":
            "🇸🇦"
        case "en-US", "en":
            "🇺🇸"
        case "es-ES", "es":
            "🇪🇸"
        case "fr-CA":
            "🇨🇦"
        case "fr-FR", "fr":
            "🇫🇷"
        case "it-IT", "it":
            "🇮🇹"
        case "ko-KR", "ko":
            "🇰🇷"
        case "pt-BR":
            "🇧🇷"
        case "ru-RU", "ru":
            "🇷🇺"
        case "sl-SI", "sl":
            "🇸🇮"
        case "uk-UA", "uk":
            "🇺🇦"
        case "zh-Hans", "zh":
            "🇨🇳"
        default:
            "🇺🇸"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(flagEmoji(for: language.code))
                .font(.system(size: 22))
                .frame(width: 30, alignment: .center)

            VStack(alignment: .leading, spacing: 2) {
                Text(language.nativeName)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)

                if language.nativeName != language.localizedName {
                    Text(language.localizedName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.blue)
                    .font(.system(size: 18))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            isSelected
                ? Color.blue.opacity(0.12)
                : Color.clear
        )
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.15)) {
                action()
            }
        }
        .overlay(
            Rectangle()
                .frame(height: 0.5)
                .foregroundStyle(Color.primary.opacity(0.1)),
            alignment: .bottom
        )
    }
}

struct LanguageSelectionView_Previews: PreviewProvider {
    static var previews: some View {
        LanguageSelectionWrapper()
    }

    struct LanguageSelectionWrapper: View {
        @State private var isPresented = true

        var body: some View {
            LanguageSelectionView(
                languageManager: LanguageManager(),
                isPresented: $isPresented
            )
        }
    }
}
