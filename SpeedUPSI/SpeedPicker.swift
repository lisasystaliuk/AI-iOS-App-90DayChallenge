//
//  SpeedPicker.swift
//  SpeedUPSI
//
//  Created by Lisa on 3/22/26.
//

import SwiftUI

struct SpeedPicker: View {
    @Binding var speed: Float
    // Adapts to user's text size preference
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var offset: CGFloat = 0
    @State private var dragOffset: CGFloat = 0

    let ticks: [Float] = Array(stride(from: 0.1, through: 10, by: 0.1))
    let majorTicks: [Float] = [0.1] + Array(stride(from: 1, through: 10, by: 1))
    let tickSpacing: CGFloat = 14

    private var totalOffset: CGFloat {
        max(0, min(maxOffset, offset + dragOffset))
    }

    private var currentIndex: Int {
        max(0, min(ticks.count - 1, Int(round(totalOffset / tickSpacing))))
    }

    private var maxOffset: CGFloat {
        CGFloat(ticks.count - 1) * tickSpacing
    }

    var body: some View {
        VStack(spacing: 8) {
            // Speed label — uses semantic colors so it works in both dark and light mode
            Text(String(format: "%.1fx", ticks[currentIndex]))
                .font(.headline)
                .monospacedDigit()
                .frame(minWidth: 70)
                .padding(.vertical, 6)
                .padding(.horizontal, 12)
                // .primary = black in light mode, white in dark mode
                .foregroundStyle(.primary)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))

            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    HStack(spacing: 0) {
                        ForEach(0..<ticks.count, id: \.self) { index in
                            let tick = ticks[index]
                            let isMajor = majorTicks.contains(tick)
                            let val = Int(tick * 10)
                            let isHighlighted = val % 5 == 0 || tick == 0.1

                            Rectangle()
                                // .primary adapts to dark/light mode automatically
                                .fill(isHighlighted ? Color.primary : Color.secondary)
                                .frame(width: 1, height: isMajor ? 20 : 10)
                                .overlay(alignment: .top) {
                                    if isMajor {
                                        Text(String(format: "%.1fx", tick))
                                            .font(.system(size: 10))
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                            .fixedSize()
                                            .offset(y: -14)
                                    }
                                }
                                .frame(width: tickSpacing)
                        }
                    }
                    .offset(x: geo.size.width / 2 - totalOffset - tickSpacing / 2)

                    // Center indicator — uses accent color for visibility in both modes
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: 2, height: 25)
                        .position(x: geo.size.width / 2, y: geo.size.height - 12.5)
                }
            }
            .frame(height: 50)
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        dragOffset = -value.translation.width
                    }
                    .onEnded { value in
                        offset = max(0, min(maxOffset, offset - value.translation.width))
                        dragOffset = 0

                        let momentum = value.predictedEndTranslation.width - value.translation.width
                        let projected = max(0, min(maxOffset, offset - momentum))
                        let snapped = round(projected / tickSpacing) * tickSpacing

                        withAnimation(.snappy(duration: 0.3)) {
                            offset = snapped
                        }

                        let idx = max(0, min(ticks.count - 1, Int(round(snapped / tickSpacing))))
                        speed = ticks[idx]
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Speed picker")
            .accessibilityValue(String(format: "%.1f times", ticks[currentIndex]))
            .accessibilityAdjustableAction { direction in
                // Lets VoiceOver users swipe up/down to change speed
                let idx = currentIndex
                switch direction {
                case .increment:
                    if idx < ticks.count - 1 {
                        let newIdx = idx + 1
                        offset = CGFloat(newIdx) * tickSpacing
                        speed = ticks[newIdx]
                    }
                case .decrement:
                    if idx > 0 {
                        let newIdx = idx - 1
                        offset = CGFloat(newIdx) * tickSpacing
                        speed = ticks[newIdx]
                    }
                @unknown default: break
                }
            }
        }
        .onAppear {
            offset = 9 * tickSpacing
        }
    }
}

#Preview {
    SpeedPicker(speed: .constant(1.0))
}
