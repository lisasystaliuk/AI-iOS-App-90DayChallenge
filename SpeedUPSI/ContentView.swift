//
//  ContentView.swift
//  SpeedUPSI
//
//  Created by Lisa Systaliuk on 6/28/25.
//

import SwiftUI
import PhotosUI
import FileProviderUI
import AVKit
import Photos


// MARK: - Helpers

/// Formats a speed float for display: strips trailing zeros (e.g. 1.00 → "1", 0.50 → "0.5")
func cleanSpeedLabel(_ f: Float) -> String {
    let s = String(format: "%.2f", f)
    return s
        .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
        .replacingOccurrences(of: #"\.$"#, with: "", options: .regularExpression)
}

// MARK: - RadioGrid (speed presets)
struct RadioGrid: View {
    let presets: [Float]
    @Binding var selection: Float

    var body: some View {
        let cols = [GridItem(.adaptive(minimum: 64), spacing: 8)]
        LazyVGrid(columns: cols, spacing: 8) {
            ForEach(presets, id: \.self) { v in
                Button {
                    selection = v
                } label: {
                    Text("\(cleanSpeedLabel(v))×")
                        .font(.callout).monospacedDigit()
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(selection == v
                            ? Color.accentColor.opacity(0.15)
                            : Color.secondary.opacity(0.08)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(selection == v ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}

// MARK: - VideoView (plain AVPlayer, natural voice)
struct VideoView: View {
    @Binding var playbackSpeed: Float
    @State private var queueplayer: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    
    let playerItem: AVPlayerItem // <- streaming input

    var body: some View {
        VideoPlayer(player: queueplayer)
            .padding()
            .cornerRadius(30)
            .frame(height:300)
            .task {
                if queueplayer == nil {
                    //let asset = AVURLAsset(url: videoURL)
                    //let item = AVPlayerItem(asset: asset)
                    let player = AVQueuePlayer()
                    let looper = AVPlayerLooper(player: player, templateItem: playerItem)
                    
                    queueplayer = player
                    self.looper = looper
                    
//                    DxispatchQueue.main.async {
                        player.play()
                        player.rate = playbackSpeed
//                    }
                }
            }
            .onChange(of: playbackSpeed, initial: false) { old, new in
                    queueplayer?.rate = new
                    print("Playback speed changed to: \(playbackSpeed)x")
            }
    }
}
struct ElapsedLabel: View {
    let start: Date? //set when uploading begins; nil = show 0.00
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.05)) { timeline in
            let elapsed = max(0, (start.map {timeline.date.timeIntervalSince($0) } ?? 0))
            Text("Uploading Video ... Time Elapsed: \(String(format: "%.2f", elapsed)) seconds")
                .font(.caption)
                .contentTransition(.opacity)
        }
    }
}
struct ContentView: View {
    
    
    @State private var selectedSpeed: Float = 1.0
    @State private var actualSpeed: Float = 1.0
    
    @State private var isPickerPresented = false //track if picker is shown
    @State private var isLoadingPicker = false

    
    @State private var selectedVideoItem: PhotosPickerItem? = nil
    @State private var isConverting: Bool = false
    
    @State private var exportStatus: String? = nil
    @State private var savedVideoURL: URL? = nil
    
    @State private var progress = 0.0
    
    //Drives the visual state of the slot (Empty → Uploading → Ready).
    @State private var videoState: VideoState = .empty
    
    //STREAMING STATE: we keep the current AVPlayerItem and the Photos asset id
    @State private var playerItem: AVPlayerItem? = nil
    @State private var selectedAssetID: String? = nil
    
    //Placeholder Thumbnail
    @State private var placeholderImage: Image? = nil
    
    let speedPresets: [Float] = [0.25,0.5,0.75,1.0,1.25,1.5,1.75,2.0,3.0,4.0,8.0,10.0]

    
    
    var body: some View {
        NavigationStack {
            VStack {
                Image(systemName: "figure.run")
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                
                Text("Select Video:")
                
                if let item = playerItem {
                    VideoView(playbackSpeed: $actualSpeed, playerItem: item)
                        .id(ObjectIdentifier(item))  // ← ensures a fresh player per selection
                }
                else {
                    
                    Text("Unable to display the video")
                    VideoSlot(state: videoState)
                        .padding(.horizontal)
                        .onAppear() {
                            print("📍SpeedUpView appeared")
                        }
                }
                Button{
            
                    Task {
                        await chooseVideo()
                    }
                } label: {
                    HStack(spacing: 8) {
                        if isLoadingPicker {
                            ProgressView()
                            Text("Opening Library")
                        }
                        else {
                            Text("Choose Video")
                        }
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isLoadingPicker || isPickerPresented)
                .padding()
                // MARK: - Unified Speed Controls

                VStack(spacing: 12) {
                    RadioGrid(presets: speedPresets, selection: $selectedSpeed)
                    let binding = $selectedSpeed
                    Slider(value: binding, in: 0.25...10.0, step: 0.05) {
                        Text("Speed")
                    } minimumValueLabel: {
                        Text("0.25×")
                    } maximumValueLabel: {
                        Text("10×")
                    }
                }
                .padding(.horizontal)
                .onChange(of: selectedSpeed, initial: false) {old, new in
                    actualSpeed = new
                }
                    
                // MARK: - Export Button (unified: uses selectedSpeed)
                Button {
                    //switch statement
                    guard let assetID = selectedAssetID else { return }
                    isConverting = true
                    Task {
                        do {
                            // Get an AVAsset for export (streams/reads via Photos, network allowed)
                            if let avAsset = await fetchAVAsset(forLocalIdentifier: assetID) {
                                let exportedURL = try await exportResizedVideo(from: avAsset, speedMultiplier: selectedSpeed)
                                
                                let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
                                guard status == .authorized || status == .limited else
                                {
                                    exportStatus = "Permission denied to access Photos."
                                    isConverting = false
                                    return
                                }
                                try await PHPhotoLibrary.shared().performChanges({
                                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: exportedURL)
                                })
                                    exportStatus = "Video saved to Photos."
                                    isConverting = false
                            } else {
                                exportStatus = "❌ Could not fetch AVAsset for export."
                                isConverting = false
                            }
                        } catch {
                            print("Export failed:", error.localizedDescription)
                            exportStatus = "❌ Export failed."
                            isConverting = false
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if isConverting {
                            ProgressView(value: progress, total: 1)
                                .progressViewStyle(.linear)
                                .animation(.easeInOut, value: progress)
                                .padding()
                        } else {
                            Text("Save Sped-Up Video")
                                .bold()
                                .foregroundColor(.white)
                        }
                    }
                    .frame(height: 50)
                    .frame(maxWidth: .infinity)
                }
                .disabled(isConverting || playerItem == nil)
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
                .padding(.horizontal)
                
                
            }
            .padding()
        }
        .photosPicker(isPresented: $isPickerPresented, selection: $selectedVideoItem, matching: .videos)
        .onChange(of: selectedVideoItem, initial: false) {_, new in
            print("🧩 onChange(selectedVideoItem) started")
            
            guard let item = new else {
                print("❌ No item")
                return
            }
            // Set BEFORE the Task — so SwiftUI renders the spinner
            // before any async work begins
            self.videoState = .uploading
            Task {
                // Try the identifier first (for library videos)
                if let id = item.itemIdentifier {
                    print("✅ Has itemIdentifier:", id)
                    await loadStreamingPlayerItem(forLocalIdentifier: id)
                }
                // If no identifier, load data and use temp file
                else {
                    print("⚠️ No itemIdentifier - using temp file approach")
                        do {
                            print("📥 Starting to load transferable...")
                            //can mappedobject
                            if let data = try await item.loadTransferable(type: Data.self) {
                                print("✅ Got data, size:", data.count)
                                
                                let tempURL = FileManager.default.temporaryDirectory
                                    .appendingPathComponent(UUID().uuidString)
                                    .appendingPathExtension("mov")
                                
                                try data.write(to: tempURL)
                                print("✅ Saved to:", tempURL.lastPathComponent)
                                
                                await MainActor.run {
                                    let asset = AVURLAsset(url: tempURL)
                                    let item = AVPlayerItem(asset: asset)
                                    print("🎬 AVPlayerItem created, status:", item.status.rawValue)
                                    self.playerItem = item
                                    self.videoState = .ready(cgImage: nil)
                                    print("✅ playerItem assigned to self")
                                }
                            } else {
                                print("❌ loadTransferable returned nil!")
                            }
                        } catch {
                            print("❌ Error loading video:", error.localizedDescription)
                            print("❌ Full error:", error)
                        }
                }
            }
        }
    }
    
    // MARK: - Streaming loaders (Photos/iCloud)

     @MainActor
     func loadStreamingPlayerItem(forLocalIdentifier id: String) async {
         print("🧪 loadStreamingPlayerItem START id:", id)
         
         print("📞 About to call fetchPlayerItem...")
         if let item = await fetchPlayerItem(forLocalIdentifier: id) {
             print("✅ created AVPlayerItem:", String(describing: item))
             print("✅ Setting self.playerItem now...")
             self.playerItem = item
             print("✅ self.playerItem is now nil?", self.playerItem == nil)
             self.selectedAssetID = id
             let cg = await fetchThumbnailCGImage(forLocalIdentifier: id)
             self.videoState = .ready(cgImage: cg)
             print("✅ videoState set to ready")
         } else {
             print("❌ Failed to obtain AVPlayerItem for id \(id)")
             self.videoState = .empty
         }
     }

     func fetchPlayerItem(forLocalIdentifier id: String) async -> AVPlayerItem? {
         
         await withCheckedContinuation { (cont: CheckedContinuation<AVPlayerItem?, Never>) in
             let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
             guard let asset = fetch.firstObject else {
                 cont.resume(returning: nil); return
             }
             let opts = PHVideoRequestOptions()
             opts.deliveryMode = .automatic
             opts.isNetworkAccessAllowed = true // stream from iCloud if needed
             PHImageManager.default().requestPlayerItem(forVideo: asset, options: opts) { item, _ in
                 cont.resume(returning: item)
             }
         }
     }

     func fetchAVAsset(forLocalIdentifier id: String) async -> AVAsset? {
         await withCheckedContinuation { (cont: CheckedContinuation<AVAsset?, Never>) in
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
        await withCheckedContinuation { (cont: CheckedContinuation<CGImage?, Never>) in
            let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
            guard let asset = fetch.firstObject else {
                cont.resume(returning: nil); return
            }
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .fastFormat// can change to .opportunistic if want higher quality later
            opts.isNetworkAccessAllowed = true
            opts.resizeMode = .fast
            let targetSize = CGSize(width: 300, height: 300) //adjust as needed
            
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: opts) { uiImage, _ in
                    cont.resume(returning: uiImage?.cgImage)
                }

        }
        
    }

            
    // MARK: - Export (from AVAsset, not file URL)
    
    func exportResizedVideo
    (from asset: AVAsset,
     speedMultiplier: Float)
    async throws -> URL {
        //let badURL = URL(fileURLWithPath: "/path/to/invalid/file.m4a")
        let composition = AVMutableComposition()
        let tracks = try await asset.loadTracks(withMediaType: .video)
        
        guard
            let videoTrack = tracks.first,
            let compositionTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else {//make popup window
            throw NSError(domain: "Export", code: -1, userInfo: [NSLocalizedDescriptionKey: "Could not create composition track"])
        }
        
        let duration = try await asset.load(.duration)
        let timeRange = CMTimeRange(start: .zero, duration: duration)
        try compositionTrack.insertTimeRange(timeRange, of: videoTrack, at: .zero)
        
        let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))
        compositionTrack.scaleTimeRange(timeRange, toDuration: newDuration)
        
        let exportURL = FileManager.default.temporaryDirectory.appendingPathComponent("resized-\(UUID().uuidString).mov")
        
        guard let exportSession = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw NSError(domain: "Export", code: -2, userInfo: [NSLocalizedDescriptionKey: "Could not create export session"])
        }
        try await exportSession.export(to: exportURL, as: .mov)
        
        return exportURL
    }
    
    func chooseVideo() async{
        isLoadingPicker = true
        try? await Task.sleep(for: .milliseconds(1000))
        print("🎬 chooseVideo() called - about to set isPickerPresented = true")
        isPickerPresented = true
        print("🎬 isPickerPresented is now: \(isPickerPresented)")
        isLoadingPicker = false
    }
    
}

#Preview {
    ContentView()
}
