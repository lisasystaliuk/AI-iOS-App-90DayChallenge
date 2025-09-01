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

enum SpeedMode {
    case playback
    case resize
}

struct VideoView: View {
    @Binding var playbackSpeed: Float
    @State private var queueplayer: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    
    var videoURL: URL

    var body: some View {
        VideoPlayer(player: queueplayer)
            .padding()
            .cornerRadius(30)
            .frame(height:300)
            .onAppear() {
                if queueplayer == nil {
                    let asset = AVURLAsset(url: videoURL)
                    let item = AVPlayerItem(asset: asset)
                    let player = AVQueuePlayer()
                    let looper = AVPlayerLooper(player: player, templateItem: item)
                    
                    queueplayer = player
                    self.looper = looper
                    
                    DispatchQueue.main.async {
                        player.play()
                        player.rate = playbackSpeed
                    }
                }
            }
            .onChange(of: playbackSpeed) {
//                if player?.timeControlStatus == .playing {
                    queueplayer?.rate = playbackSpeed
                    print(" Playback speed changed to: \(playbackSpeed)x")
//                }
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
    
    @State private var selectedMode: SpeedMode = .playback
    
    @State private var selectedSpeed: Float = 1.0
    @State private var actualSpeed: Float = 1.0
    
    @State private var isPickerPresented = false //track if picker is shown
    @State private var currVideoURL: URL? = nil
    @State private var selectedVideoItem: PhotosPickerItem? = nil
    @State private var isConverting: Bool = false
    
    @State private var exportStatus: String? = nil
    @State private var savedVideoURL: URL? = nil
    
    @State private var progress = 0.0
    
    // @VideoState drives the visual state of the slot (Empty → Uploading → Ready).
    // @Default is .empty so the layout is stable even before any video is chosen.
    @State private var videoState: VideoState = .empty
    
    let playbackRatios: [Float] = [1.0, 2.0, 3.0, 4.0, 5.0, 10.0]
    let resizeRatios: [Float] = [1.0, 2.0, 3.0, 4.0, 5.0, 10.0]
    
    
    var body: some View {
        NavigationStack {
            VStack {
                Image(systemName: "figure.run")
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                
                Text("Select Video:")
                
                if let url = currVideoURL {
                    VideoView(playbackSpeed: $actualSpeed, videoURL: url)
                }
                else {//check if you need to start loading or if nothing was selected
                    Text("Unable to display the video")
                    // @VideoSlot is always 16:9, so surrounding text never shifts.
                    // @State is bound via `videoState`, which we flip during the workflow.
                    VideoSlot(state: videoState)
                        .padding(.horizontal)
                }
                Button(action: chooseVideo) {
                    Text("Choose Video")
                }.buttonStyle(.bordered)
                Picker("Speed Mode", selection: $selectedMode) {
                    Text("Playback").tag(SpeedMode.playback)
                    Text("Resize").tag(SpeedMode.resize)
                }
                .pickerStyle(.segmented)
                .padding()
                VStack {
                    Picker("Select speed ratio", selection: $selectedSpeed) {
                        ForEach(playbackRatios, id: \.self) {
                            Text(String($0))
                        }
                    }.pickerStyle(.wheel)// change later
                    
                    Button (action: {//Change Speed
                        print("Changing Speed...")
                            Task {
                                isConverting = true
                                if selectedMode == .playback {
                                    try? await Task.sleep(for: .seconds(1))
                                    isConverting = false
                                    actualSpeed = selectedSpeed
                                } else {
                                    do {
                                        let exportedURL = try await exportResizedVideo(from: currVideoURL!, speedMultiplier: selectedSpeed)
                                        PHPhotoLibrary.requestAuthorization { status in
                                            if status == .authorized || status == .limited {
                                                PHPhotoLibrary.shared().performChanges({
                                                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: exportedURL)
                                                }) { success, error in
                                                    DispatchQueue.main.async {
                                                        if success {
                                                            exportStatus = "✅ Saved to Photos!"
                                                        } else {
                                                            exportStatus = "❌ Failed to save: \(error?.localizedDescription ?? "Unknown error")"
                                                        }
                                                    }
                                                }
                                            } else {
                                                DispatchQueue.main.async {
                                                    exportStatus = "❌ Permission denied to save video."
                                                }
                                            }
                                        }
                                        isConverting = false
                                    } catch {
                                        print("Export failed:", error.localizedDescription)
                                        isConverting = false
                                    }
                                }
                            }
                        }) {
                            HStack(spacing: 8) {
//                            RoundedRectangle(cornerRadius: 10)
//                                .fill(Color.blue)
//                                .frame(width: 200, height: 50)

                            if isConverting {
                                ProgressView(value: progress, total: 1)
                                    .progressViewStyle(LinearProgressViewStyle())
                                    .animation(.easeInOut, value: progress)
//                                    .progressViewStyle(CircularProgressViewStyle())
                                    .padding()
                            } else {
                                Text(selectedMode == .playback ? "Set Playback Speed" : "Export and Save to Photos")
                                    .bold()
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(height: 50)
                        .frame(maxWidth: .infinity)
                    }
                    .disabled(isConverting)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.extraLarge)
                    .padding(.horizontal)
                }
                
            }
            .padding()
        }
        .photosPicker(isPresented: $isPickerPresented, selection: $selectedVideoItem, matching: .videos)
        .onChange(of: selectedVideoItem) {
            guard let newItem = selectedVideoItem else {return}
                        Task {
                            await handlePickedVideo(newItem)
                        }
                    }
                }
    
            
    // MARK: - Separate Functions
    
    func exportResizedVideo
    (from url: URL,
     speedMultiplier: Float)
    async throws -> URL {
        let badURL = URL(fileURLWithPath: "/path/to/invalid/file.m4a")
        let asset = AVURLAsset(url: url)
        let composition = AVMutableComposition()
        let tracks = try await asset.loadTracks(withMediaType: .video)
        
        guard
            let videoTrack = tracks.first,
            let compositionTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else {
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
    
    /// Handles the entire process of loading and saving the video
    func handlePickedVideo(_ item: PhotosPickerItem) async {
        if let data = await loadVideoData(from: item) {
            print("handled picked video")
            await saveVideoData(data, for: item)
        } else {
            print("Failed to load video data.")
        }
    }
    
    /// Loads video data asynchronously from the picked item
    func loadVideoData(from item: PhotosPickerItem) async -> Data? {
        do {
            print("did load video data")
            return try await item.loadTransferable(type: Data.self)
        } catch {
            print("Error loading video data: \(error)")
            return nil
        }
    }
    @MainActor
    /// Saves the video data to a temporary file and updates the binding URL
    func saveVideoData(_ data: Data, for item: PhotosPickerItem) async {
        let fileName = UUID().uuidString + ".mov"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            print("saved video data to \(tempURL)")
            try data.write(to: tempURL, options: [.atomic])
            currVideoURL = tempURL
        } catch {
            print("Error saving video file: \(error)")
        }
    }
    
    func chooseVideo(){
        isPickerPresented = true
    }
    
}

#Preview {
    ContentView()
}
