//
//  SpeedUPSITests.swift
//  SpeedUPSITests
//
//  Created by Lisa Systaliuk on 6/28/25.
//

import Testing
import AVFoundation
import CoreMedia
@testable import SpeedUPSI

struct SpeedUPSITests {

    // MARK: - cleanSpeedLabel tests

    @Test func cleanSpeedLabel_wholeNumber() {
        #expect(cleanSpeedLabel(1.0) == "1")
        #expect(cleanSpeedLabel(2.0) == "2")
        #expect(cleanSpeedLabel(10.0) == "10")
    }

    @Test func cleanSpeedLabel_oneDecimal() {
        #expect(cleanSpeedLabel(0.5) == "0.5")
        #expect(cleanSpeedLabel(1.5) == "1.5")
        #expect(cleanSpeedLabel(0.25) == "0.25")
    }

    @Test func cleanSpeedLabel_twoDecimals() {
        #expect(cleanSpeedLabel(0.25) == "0.25")
        #expect(cleanSpeedLabel(1.75) == "1.75")
    }

    @Test func cleanSpeedLabel_trailingZeroStripped() {
        #expect(cleanSpeedLabel(0.50) == "0.5")
        #expect(cleanSpeedLabel(3.00) == "3")
        #expect(cleanSpeedLabel(4.10) == "4.1")
    }

    // MARK: - Speed presets validation

    @Test func speedPresets_containsExpectedValues() {
        let view = ContentView()
        let presets = view.speedPresets

        #expect(presets.count == 12)
        #expect(presets.first == 0.25)
        #expect(presets.last == 10.0)
        #expect(presets.contains(1.0))
    }

    @Test func speedPresets_areSorted() {
        let view = ContentView()
        let presets = view.speedPresets

        for i in 0..<presets.count - 1 {
            #expect(presets[i] < presets[i + 1], "Presets should be in ascending order")
        }
    }

    @Test func speedPresets_allPositive() {
        let view = ContentView()
        for preset in view.speedPresets {
            #expect(preset > 0, "All speed presets must be positive")
        }
    }

    // MARK: - VideoState enum

    @Test func videoState_emptyCaseExists() {
        let state = VideoState.empty
        if case .empty = state {
            // pass
        } else {
            Issue.record("Expected .empty")
        }
    }

    @Test func videoState_readyWithNilImage() {
        let state = VideoState.ready(cgImage: nil)
        if case .ready(let cg) = state {
            #expect(cg == nil)
        } else {
            Issue.record("Expected .ready")
        }
    }

    @Test func videoState_uploadingCaseExists() {
        let state = VideoState.uploading
        if case .uploading = state {
            // pass
        } else {
            Issue.record("Expected .uploading")
        }
    }

    // MARK: - Time scaling math (mirrors exportResizedVideo logic)

    @Test func timeScaling_2xSpeed_halvesDuration() {
        let duration = CMTime(seconds: 10.0, preferredTimescale: 600)
        let speedMultiplier: Float = 2.0
        let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))

        let newSeconds = CMTimeGetSeconds(newDuration)
        #expect(abs(newSeconds - 5.0) < 0.01, "2x speed should halve the duration")
    }

    @Test func timeScaling_halfSpeed_doublesDuration() {
        let duration = CMTime(seconds: 10.0, preferredTimescale: 600)
        let speedMultiplier: Float = 0.5
        let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))

        let newSeconds = CMTimeGetSeconds(newDuration)
        #expect(abs(newSeconds - 20.0) < 0.01, "0.5x speed should double the duration")
    }

    @Test func timeScaling_1xSpeed_keepsDuration() {
        let duration = CMTime(seconds: 10.0, preferredTimescale: 600)
        let speedMultiplier: Float = 1.0
        let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))

        let newSeconds = CMTimeGetSeconds(newDuration)
        #expect(abs(newSeconds - 10.0) < 0.01, "1x speed should keep the same duration")
    }

    @Test func timeScaling_10xSpeed() {
        let duration = CMTime(seconds: 60.0, preferredTimescale: 600)
        let speedMultiplier: Float = 10.0
        let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))

        let newSeconds = CMTimeGetSeconds(newDuration)
        #expect(abs(newSeconds - 6.0) < 0.01, "10x speed on 60s should give 6s")
    }

    @Test func timeScaling_quarterSpeed() {
        let duration = CMTime(seconds: 8.0, preferredTimescale: 600)
        let speedMultiplier: Float = 0.25
        let newDuration = CMTimeMultiplyByFloat64(duration, multiplier: 1.0 / Double(speedMultiplier))

        let newSeconds = CMTimeGetSeconds(newDuration)
        #expect(abs(newSeconds - 32.0) < 0.01, "0.25x speed on 8s should give 32s")
    }
}
