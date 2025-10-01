//
//  VideoSlot.swift
//  SpeedUPSI
//
//  Created by Lisa Systaliuk on 8/27/25.
//

import Foundation
import SwiftUI



enum VideoState{
    case empty
    case uploading //To make in Feature 4
    case ready(cgImage: CGImage?)//data not a view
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
            case .uploading:
                Color(.systemGray6).opacity(0.2)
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

        private var uploadingPlate: some View {
            VStack(spacing: 8) {
                ProgressView()
                Text("Uploading…")
                    .font(.footnote)
            }
            .padding(.horizontal)
            .accessibilityLabel("Uploading video")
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

    // MARK: - Demo usage (you can delete after wiring later)
    struct VideoSlotDemo: View {
        @State private var state: VideoState = .empty

        var body: some View {
            VStack(spacing: 16) {
                // The slot: always the same size. No layout jitter.
                VideoSlot(state: state)

                // Demo controls
                HStack {
                    Button("Empty") { state = .empty }
                    Button("Uploading") { state = .uploading }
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
