//
//  ContentView.swift
//  SpeedUPSI
//
//  Created by Lisa Systaliuk on 6/28/25.
//

import SwiftUI
import PhotosUI
import AVKit
import Photos
import UniformTypeIdentifiers

// MARK: - TransferableVideo
struct TransferableVideo: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { video in
            SentTransferredFile(video.url)
        } importing: { received in
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension("mov")
            try FileManager.default.copyItem(at: received.file, to: destination)
            return TransferableVideo(url: destination)
        }
    }
}

// MARK: - Helpers

#if DEBUG
func printMemory(_ label: String) {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
        }
    }
    if result == KERN_SUCCESS {
        let mb = Double(info.resident_size) / 1_048_576
        print("📊 [\(label)] Memory: \(String(format: "%.1f", mb)) MB")
    }
}
#endif

func cleanSpeedLabel(_ f: Float) -> String {
    let s = String(format: "%.2f", f)
    return s
        .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
        .replacingOccurrences(of: #"\.$"#, with: "", options: .regularExpression)
}

// MARK: - VideoView
struct VideoView: View {
    @Binding var playbackSpeed: Float
    @State private var queueplayer: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?

    let playerItem: AVPlayerItem

    var body: some View {
        VideoPlayer(player: queueplayer)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)
            .padding(.vertical)
            // Adapts to screen size — uses aspect ratio instead of fixed height
            .aspectRatio(16/9, contentMode: .fit)
            .task {
                if queueplayer == nil {
                    let player = AVQueuePlayer()
                    let looper = AVPlayerLooper(player: player, templateItem: playerItem)
                    queueplayer = player
                    self.looper = looper
                    player.play()
                    player.rate = playbackSpeed
                }
            }
            .onChange(of: playbackSpeed, initial: false) { _, new in
                queueplayer?.rate = new
            }
            .onDisappear {
                queueplayer?.pause()
                queueplayer?.removeAllItems()
            }
    }
}

// MARK: - ContentView
struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedSpeed: Float = 1.0

    @State private var isPickerPresented = false
    @State private var isLoadingPicker = false
    @State private var selectedVideoItem: PhotosPickerItem? = nil
    @State private var isConverting: Bool = false

    @State private var progress = 0.0

    @State private var videoState: VideoState = .empty

    @State private var playerItem: AVPlayerItem? = nil
    @State private var selectedAssetID: String? = nil
    @State private var savedVideoURL: URL? = nil

    @State private var progressObservation: NSKeyValueObservation? = nil

    // Alert state
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    // Long video warning
    @State private var showLongVideoWarning = false
    @State private var videoDurationSeconds: Double = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer()
                // MARK: - Video Area
                if let item = playerItem {
                    VideoView(playbackSpeed: $selectedSpeed, playerItem: item)
                        .id(ObjectIdentifier(item))
                } else {
                    emptyStateView
                }

                // MARK: - Speed Controls
                if playerItem != nil {
                    SpeedPicker(speed: $selectedSpeed)
                        .padding(.horizontal)
                }

                // MARK: - Export Progress
                if isConverting {
                    VStack(spacing: 6) {
                        ProgressView(value: progress, total: 1)
                            .progressViewStyle(.linear)
                        Text("Exporting… \(Int(progress * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .padding(.horizontal)
                }

                Spacer()
            }
            .padding(.top, -22        )
            .navigationTitle("SpeedUp")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Top-right: Save button (convention for primary action)
                ToolbarItem(placement: .navigationBarTrailing) {
                    if isConverting {
                        ProgressView()
                    } else {
                        Button {
                            startExport()
                        } label: {
                            Label("Save", systemImage: "square.and.arrow.down")
                        }
                        .disabled(playerItem == nil)
                    }
                }

                // Top-right: Change video (only when a video is loaded)
                if playerItem != nil {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            Task { await chooseVideo() }
                        } label: {
                            Image(systemName: "photo.on.rectangle.angled")
                        }
                        .disabled(isLoadingPicker || isPickerPresented)
                    }
                }
            }
        }
        .photosPicker(isPresented: $isPickerPresented, selection: $selectedVideoItem, matching: .videos)
        .onChange(of: selectedVideoItem, initial: false) { _, new in
            guard let item = new else { return }

            self.playerItem = nil
            self.selectedAssetID = nil
            self.savedVideoURL = nil
            self.videoState = .uploading(progress: nil)

            Task {
                if let id = item.itemIdentifier {
                    await loadStreamingPlayerItem(forLocalIdentifier: id)
                } else {
                    await loadVideoFromFile(item: item)
                }
            }
        }
        .alert(alertTitle, isPresented: $showAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
        .alert("Long Video", isPresented: $showLongVideoWarning) {
            Button("Export Anyway") { Task { await exportVideo() } }
            Button("Cancel", role: .cancel) { }
        } message: {
            let minutes = Int(videoDurationSeconds / 60)
            Text("This video is \(minutes) minutes long. Export may take a while.")
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()

            // Loading state — show spinner inside the empty area
            switch videoState {
            case .uploading(let progress):
                if let progress {
                    ProgressView(value: progress, total: 1)
                        .progressViewStyle(.linear)
                        .frame(width: 150)
                    Text("Loading… \(Int(progress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                } else {
                    ProgressView()
                    Text("Loading…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            default:
                // Empty state — icon + message + button
                Image(systemName: "video.badge.plus")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)

                Text("Choose a video to get started")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button {
                    Task { await chooseVideo() }
                } label: {
                    Label("Choose Video", systemImage: "photo.on.rectangle.angled")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .disabled(isLoadingPicker || isPickerPresented)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(16/9, contentMode: .fit)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    // MARK: - Video Loading

    @MainActor
    func loadStreamingPlayerItem(forLocalIdentifier id: String) async {
        if let item = await fetchPlayerItem(forLocalIdentifier: id) {
            self.playerItem = item
            self.selectedAssetID = id
            let cg = await fetchThumbnailCGImage(forLocalIdentifier: id)
            self.videoState = .ready(cgImage: cg)
            await checkVideoDuration()
        } else {
            self.videoState = .empty
            showError("Could not load video from Photos library.")
        }
    }

    @MainActor
    func loadVideoFromFile(item: PhotosPickerItem) async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let progress = item.loadTransferable(type: TransferableVideo.self) { result in
                Task { @MainActor in
                    switch result {
                    case .success(let video):
                        if let video {
                            let asset = AVURLAsset(url: video.url)
                            let playerItem = AVPlayerItem(asset: asset)
                            self.playerItem = playerItem
                            self.savedVideoURL = video.url
                            self.videoState = .ready(cgImage: nil)
                            await self.checkVideoDuration()
                        } else {
                            self.videoState = .empty
                            self.showError("Could not load the selected video.")
                        }
                    case .failure(let error):
                        self.videoState = .empty
                        self.showError("Failed to load video: \(error.localizedDescription)")
                    }
                    cont.resume()
                }
            }

            self.progressObservation = progress.observe(\.fractionCompleted, options: [.new]) { progress, _ in
                Task { @MainActor in
                    self.videoState = .uploading(progress: progress.fractionCompleted)
                }
            }
        }
    }

    // Check if video is longer than 5 minutes and store duration
    @MainActor
    func checkVideoDuration() async {
        let asset: AVAsset?
        if let assetID = selectedAssetID {
            asset = await fetchAVAsset(forLocalIdentifier: assetID)
        } else if let url = savedVideoURL {
            asset = AVURLAsset(url: url)
        } else {
            return
        }

        if let asset {
            let duration = try? await asset.load(.duration)
            if let duration {
                videoDurationSeconds = CMTimeGetSeconds(duration)
            }
        }
    }

    // MARK: - Export

    @MainActor
    func startExport() {
        // Show warning for videos longer than 5 minutes
        if videoDurationSeconds > 300 {
            showLongVideoWarning = true
        } else {
            Task { await exportVideo() }
        }
    }

    @MainActor
    func exportVideo() async {
        let avAsset: AVAsset?
        if let assetID = selectedAssetID {
            avAsset = await fetchAVAsset(forLocalIdentifier: assetID)
        } else if let url = savedVideoURL {
            avAsset = AVURLAsset(url: url)
        } else {
            return
        }

        guard let asset = avAsset else {
            showError("Could not access video for export.")
            return
        }

        isConverting = true
        progress = 0

        do {
            let exportedURL = try await exportResizedVideo(from: asset, speedMultiplier: selectedSpeed)

            let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            guard status == .authorized || status == .limited else {
                showError("Permission denied to save to Photos.")
                isConverting = false
                return
            }

            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: exportedURL)
            }

            isConverting = false
            try? FileManager.default.removeItem(at: exportedURL)

            alertTitle = "Success"
            alertMessage = "Video saved to Photos!"
            showAlert = true

        } catch {
            isConverting = false
            showError("Export failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Export Engine (video + audio)

    func exportResizedVideo(from asset: AVAsset, speedMultiplier: Float) async throws -> URL {
        let composition = AVMutableComposition()

        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first,
              let compositionVideoTrack = composition.addMutableTrack(
                  withMediaType: .video,
                  preferredTrackID: kCMPersistentTrackID_Invalid
              )
        else {
            throw NSError(domain: "Export", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "No video track found"])
        }

        let duration = try await asset.load(.duration)
        let timeRange = CMTimeRange(start: .zero, duration: duration)
        try compositionVideoTrack.insertTimeRange(timeRange, of: videoTrack, at: .zero)

        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        if let audioTrack = audioTracks.first,
           let compositionAudioTrack = composition.addMutableTrack(
               withMediaType: .audio,
               preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try compositionAudioTrack.insertTimeRange(timeRange, of: audioTrack, at: .zero)
            let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))
            compositionAudioTrack.scaleTimeRange(timeRange, toDuration: newDuration)
        }

        let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))
        compositionVideoTrack.scaleTimeRange(timeRange, toDuration: newDuration)

        let exportURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("speedup-\(UUID().uuidString).mov")

        guard let exportSession = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw NSError(domain: "Export", code: -2,
                          userInfo: [NSLocalizedDescriptionKey: "Could not create export session"])
        }

        // Poll export progress — WITH sleep to avoid spinning the CPU
        let progressTask = Task {
            while !Task.isCancelled {
                await MainActor.run { progress = Double(exportSession.progress) }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }

        try await exportSession.export(to: exportURL, as: .mov)
        progressTask.cancel()
        await MainActor.run { progress = 1.0 }

        return exportURL
    }

    // MARK: - Alert Helper

    func showError(_ message: String) {
        alertTitle = "Error"
        alertMessage = message
        showAlert = true
    }

    // MARK: - Photos Fetchers

    func fetchPlayerItem(forLocalIdentifier id: String) async -> AVPlayerItem? {
        await withCheckedContinuation { cont in
            let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
            guard let asset = fetch.firstObject else {
                cont.resume(returning: nil); return
            }
            let opts = PHVideoRequestOptions()
            opts.deliveryMode = .automatic
            opts.isNetworkAccessAllowed = true
            opts.progressHandler = { progress, _, _, _ in
                Task { @MainActor in
                    self.videoState = .uploading(progress: progress)
                }
            }
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: opts) { item, _ in
                cont.resume(returning: item)
            }
        }
    }

    func fetchAVAsset(forLocalIdentifier id: String) async -> AVAsset? {
        await withCheckedContinuation { cont in
            let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
            guard let asset = fetch.firstObject else {
                cont.resume(returning: nil); return
            }
            let opts = PHVideoRequestOptions()
            opts.deliveryMode = .automatic
            opts.isNetworkAccessAllowed = true
            PHImageManager.default().requestAVAsset(forVideo: asset, options: opts) { avAsset, _, _ in
                cont.resume(returning: avAsset)
            }
        }
    }

    func fetchThumbnailCGImage(forLocalIdentifier id: String) async -> CGImage? {
        await withCheckedContinuation { cont in
            let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
            guard let asset = fetch.firstObject else {
                cont.resume(returning: nil); return
            }
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .fastFormat
            opts.isNetworkAccessAllowed = true
            opts.resizeMode = .fast
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: 300, height: 300),
                contentMode: .aspectFill,
                options: opts
            ) { uiImage, _ in
                cont.resume(returning: uiImage?.cgImage)
            }
        }
    }

    func chooseVideo() async {
        isLoadingPicker = true
        try? await Task.sleep(for: .milliseconds(300))
        isPickerPresented = true
        isLoadingPicker = false
    }
}

#Preview {
    ContentView()
}
