//
//  VideoSlot.swift
//  SpeedUPSI
//
//  Created by Lisa Systaliuk on 8/27/25.
//

import Foundation
import SwiftUI

/// @VideoState defines which “phase” the slot is in.
/// @Empty → placeholder plate, @Uploading → spinner, @Ready → finished.

enum VideoState{
    case empty
    case uploading //To make in Feature 4
    case ready(thumbnail: Image?)//optional thumbnail support
}

/// @VideoSlot is a fixed 16:9 card that never resizes.
/// Keeps layout stable even if no video is chosen.
struct VideoSlot: View {
    let state: VideoState
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.secondary.opacity(0.1))
            switch state {
            case .empty:
                Color(.systemGray6).opacity(0.2)
            case .uploading:
                Color(.systemGray6).opacity(0.2)
            case .ready(thumbnail: let image):
                image
            }
        }
        .overlay(
            // Border to help the card feel intentional
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.secondary.opacity(0.1), lineWidth: 1)
        )
        .aspectRatio(16/9, contentMode: .fit)
    }
}
