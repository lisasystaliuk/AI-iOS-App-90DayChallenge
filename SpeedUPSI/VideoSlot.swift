//
//  VideoSlot.swift
//  SpeedUPSI
//
//  Created by Lisa Systaliuk on 8/27/25.
//

import Foundation
import SwiftUI



enum VideoState {
    case empty
    case uploading(progress: Double?) // nil = indeterminate spinner, 0-1 = progress bar
    case ready(cgImage: CGImage?)
}


struct VideoSlot: View {
    let state: VideoState
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.secondary.opacity(0.1))
            switch state {
            case .empty:
                placeholder
            case .uploading(let progress):
                uploadingPlate(progress: progress)
            case .ready(let cg):
                readyPlate(cgImage: cg)
            }
        }
        .overlay(
            // Border to help the card feel intentional
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.secondary.opacity(0.1), lineWidth: 1)
        )
        .aspectRatio(16/9, contentMode: .fit)
    }
    // MARK: Subviews

        private var placeholder: some View {
            VStack(spacing: 6) {
                Image(systemName: "video")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundStyle(.secondary)
                Text("No video selected")
                    .foregroundStyle(.secondary)
                    .font(.footnote)
            }
            .accessibilityLabel("Video area. No video selected.")
        }

        private func uploadingPlate(progress: Double?) -> some View {
            VStack(spacing: 8) {
                if let progress {
                    // Determinate — shows how far along the transfer is
                    ProgressView(value: progress, total: 1)
                        .progressViewStyle(.linear)
                        .frame(width: 150)
                    Text("Loading… \(Int(progress * 100))%")
                        .font(.footnote)
                        .monospacedDigit()
                } else {
                    // Indeterminate — spinning wheel when we can't measure progress
                    ProgressView()
                    Text("Loading…")
                        .font(.footnote)
                }
            }
            .padding(.horizontal)
            .accessibilityLabel("Loading video")
            .accessibilityHint("Please wait")
        }

        private func readyPlate(cgImage: CGImage?) -> some View {
            Group {
                if let cg = cgImage {
                    Image(decorative: cg, scale: 1.0)
                        .resizable()
                        .scaledToFill()
                        .clipped()
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 28, weight: .regular))
                        Text("Upload complete")
                            .font(.footnote)
                    }
                }
            }
            .accessibilityLabel("Video ready")
        }
    }

    // MARK: - Demo usage ( can delete after wiring later)
    struct VideoSlotDemo: View {
        @State private var state: VideoState = .empty

        var body: some View {
            VStack(spacing: 16) {
                VideoSlot(state: state)

                // Demo controls
                HStack {
                    Button("Empty") { state = .empty }
                    Button("Uploading") { state = .uploading(progress: 0.5) }
                    Button("Ready") { state = .ready(cgImage: nil) }
                }
                .buttonStyle(.bordered)

                Text("This text won't jump around thanks to the fixed aspect ratio.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .navigationTitle("Video Slot Demo")
        }
    }

    #Preview {
        NavigationStack { VideoSlotDemo() }
    }
