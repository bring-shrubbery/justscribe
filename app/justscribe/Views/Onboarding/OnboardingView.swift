//
//  OnboardingView.swift
//  justscribe
//
//  Created by Antoni Silvestrovic on 25/01/2026.
//
//  Copyright (C) 2026 Quassum MB
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see <https://www.gnu.org/licenses/>.
//

import SwiftUI

struct OnboardingView: View {
    @Binding var isPresented: Bool
    @Bindable var settings: AppSettings

    @State private var currentStep: OnboardingStep = .welcome
    @State private var isDownloading = false
    @State private var downloadProgress: Double = 0
    @State private var downloadError: String?
    @State private var selectedModel: UnifiedModelInfo?
    @State private var requestingMicrophone = false
    @State private var requestedAccessibility = false

    private var downloadService: ModelDownloadService { ModelDownloadService.shared }
    private var permissionsService: PermissionsService { PermissionsService.shared }

    enum OnboardingStep {
        case welcome
        case selectModel
        case downloading
        case permissions
        case complete
    }

    var body: some View {
        VStack(spacing: 0) {
            // Content
            Group {
                switch currentStep {
                case .welcome:
                    welcomeStep
                case .selectModel:
                    selectModelStep
                case .downloading:
                    downloadingStep
                case .permissions:
                    permissionsStep
                case .complete:
                    completeStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 480, height: 400)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Welcome Step

    private var welcomeStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(Color.accentColor)

            VStack(spacing: 8) {
                Text("Welcome to JustScribe")
                    .font(.title)
                    .fontWeight(.semibold)

                Text("Voice transcription at your fingertips")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Text("To get started, you'll need to download a transcription model. This only takes a minute.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()

            Button {
                withAnimation {
                    currentStep = .selectModel
                }
            } label: {
                Text("Get Started")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 60)
            .padding(.bottom, 32)
        }
    }

    // MARK: - Select Model Step

    private var selectModelStep: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                Text("Choose a Model")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("We recommend starting with Base for a good balance of speed and accuracy.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 24)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(recommendedModels) { model in
                        ModelSelectionRow(
                            model: model,
                            isSelected: selectedModel?.id == model.id,
                            onSelect: { selectedModel = model }
                        )
                    }
                }
                .padding(.horizontal, 24)
            }

            if let error = downloadError {
                VStack(spacing: 4) {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)

                    if error.contains("hostname") || error.contains("network") {
                        Text("Check your internet connection and VPN settings")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal)
            }

            HStack(spacing: 12) {
                Button("Back") {
                    withAnimation {
                        currentStep = .welcome
                    }
                }
                .buttonStyle(.bordered)

                Button {
                    startDownload()
                } label: {
                    Text("Download")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedModel == nil)
            }
            .padding(.horizontal, 60)
            .padding(.bottom, 24)
        }
    }

    private var recommendedModels: [UnifiedModelInfo] {
        [
            // Parakeet v3 Multilingual is recommended - latest and best
            UnifiedModelInfo(
                provider: .fluidAudio,
                variant: "v3",
                displayName: "Parakeet v3",
                sizeDescription: "~480 MB",
                approximateRAMInMB: 600,
                isRecommended: true,
                languageSupport: .multilingual
            ),
            // Parakeet v2 English-only for maximum English accuracy
            UnifiedModelInfo(
                provider: .fluidAudio,
                variant: "v2",
                displayName: "Parakeet English",
                sizeDescription: "~460 MB",
                approximateRAMInMB: 500,
                isRecommended: false,
                languageSupport: .englishOnly
            ),
            // Whisper Base as fallback option
            UnifiedModelInfo(
                provider: .whisperKit,
                variant: "openai_whisper-base",
                displayName: "Whisper Base",
                sizeDescription: "~142 MB",
                approximateRAMInMB: 350,
                isRecommended: false,
                languageSupport: .multilingual
            ),
        ]
    }

    // MARK: - Downloading Step

    private var downloadingStep: some View {
        VStack(spacing: 24) {
            Spacer()

            ProgressView()
                .scaleEffect(1.5)

            VStack(spacing: 8) {
                Text("Downloading \(selectedModel?.displayName ?? "Model")...")
                    .font(.title3)
                    .fontWeight(.medium)

                Text("\(Int(downloadProgress * 100))%")
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: downloadProgress)
                .frame(width: 200)

            Text("This may take a few minutes depending on your connection.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()
        }
    }

    // MARK: - Permissions Step

    private var microphoneGranted: Bool { permissionsService.microphoneStatus == .granted }
    private var accessibilityGranted: Bool { permissionsService.accessibilityStatus == .granted }

    private var allRequiredPermissionsGranted: Bool {
        microphoneGranted && accessibilityGranted
    }

    private var permissionsStep: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)

            Image(systemName: allRequiredPermissionsGranted ? "checkmark.shield.fill" : "lock.shield.fill")
                .font(.system(size: 48))
                .foregroundStyle(allRequiredPermissionsGranted ? .green : Color.accentColor)

            VStack(spacing: 6) {
                Text(allRequiredPermissionsGranted ? "Permissions Ready" : "Permissions Required")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text(allRequiredPermissionsGranted
                    ? "You're ready to start transcribing."
                    : "Click Grant for each permission to continue.")
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 10) {
                permissionRow("Microphone", detail: "Records your voice.", icon: "mic.fill",
                              granted: microphoneGranted) {
                    if permissionsService.microphoneStatus == .denied {
                        permissionsService.openMicrophoneSettings()
                    } else {
                        requestingMicrophone = true
                        Task { @MainActor in
                            await permissionsService.ensureMicrophonePermissionRequested()
                            refreshPermissionStatus()
                            requestingMicrophone = false
                        }
                    }
                }

                permissionRow("Accessibility", detail: "Types your text into other apps.", icon: "keyboard",
                              granted: accessibilityGranted) {
                    if requestedAccessibility {
                        permissionsService.openAccessibilitySettings()
                    } else {
                        requestedAccessibility = true
                        permissionsService.requestAccessibilityPermission()
                    }
                }
            }
            .disabled(requestingMicrophone)

            Spacer(minLength: 0)

            Button {
                withAnimation { currentStep = .complete }
            } label: {
                Text("Continue")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!allRequiredPermissionsGranted)

            if !allRequiredPermissionsGranted {
                Button("Skip for Now") {
                    withAnimation { currentStep = .complete }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(requestingMicrophone)
            }
        }
        .padding(.horizontal, 60)
        .padding(.vertical, 24)
        .onAppear { refreshPermissionStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshPermissionStatus()
        }
    }

    private func permissionRow(_ title: String, detail: String, icon: String,
                               granted: Bool, action: @escaping () -> Void) -> some View {
        let row = HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if granted {
                Label("Granted", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Text("Grant")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.accentColor, in: Capsule())
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary))

        return Group {
            if granted {
                row.accessibilityElement(children: .combine)
            } else {
                Button(action: action) { row }
                    .buttonStyle(.plain)
            }
        }
        .accessibilityLabel(granted ? "\(title) granted" : "Grant \(title)")
        .accessibilityHint(detail)
    }

    private func refreshPermissionStatus() {
        permissionsService.checkMicrophonePermission()
        permissionsService.checkAccessibilityPermission()
    }

    // MARK: - Complete Step

    private var completeStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(.green)

            VStack(spacing: 8) {
                Text("You're All Set!")
                    .font(.title)
                    .fontWeight(.semibold)

                Text("Press \(shortcutDescription) anywhere to start transcribing.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                isPresented = false
            } label: {
                Text("Start Using JustScribe")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 60)
            .padding(.bottom, 32)
        }
    }

    private var shortcutDescription: String {
        (ShortcutConfig.load() ?? ShortcutConfig.defaultConfig).readableDescription
    }

    // MARK: - Actions

    private func startDownload() {
        guard let model = selectedModel else { return }

        downloadError = nil
        isDownloading = true

        withAnimation {
            currentStep = .downloading
        }

        // Follows the download's progress while it runs; the download itself is awaited below.
        let progressTask = Task {
            while !Task.isCancelled {
                downloadProgress = downloadService.progress(for: model.id)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }

        Task {
            defer { progressTask.cancel() }
            do {
                try await downloadService.downloadModel(modelID: model.id)
                downloadProgress = 1

                // Set as selected model
                settings.selectedModelID = model.id

                // Load the model
                try? await TranscriptionService.shared.loadModel(unifiedID: model.id)

                refreshPermissionStatus()

                withAnimation {
                    currentStep = .permissions
                }
            } catch {
                downloadError = error.localizedDescription
                withAnimation {
                    currentStep = .selectModel
                }
            }

            isDownloading = false
        }
    }
}

struct ModelSelectionRow: View {
    let model: UnifiedModelInfo
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button {
            onSelect()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(model.displayName)
                            .font(.headline)

                        if model.isRecommended {
                            Text("Recommended")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.15))
                                .foregroundStyle(Color.accentColor)
                                .clipShape(Capsule())
                        }

                        // Provider badge
                        Text(model.provider.displayName)
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.15))
                            .foregroundStyle(.secondary)
                            .clipShape(Capsule())
                    }

                    HStack(spacing: 8) {
                        Text(model.sizeDescription)
                        Text("•")
                        if case .englishOnly = model.languageSupport {
                            Text("English only")
                        } else {
                            Text("Multilingual")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(12)
            .background(isSelected ? Color.accentColor.opacity(0.1) : Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var isPresented = true
    @Previewable @State var settings = AppSettings()

    OnboardingView(isPresented: $isPresented, settings: settings)
}
