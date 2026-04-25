//
//  SplashView.swift
//  SpeedUPSI
//
//  Created by Lisa on 4/5/26.
//

import SwiftUI

struct LightningBolt: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        let points: [(CGFloat, CGFloat)] = [
            (0.00, 0.50),
            (0.10, 0.15),
            (0.18, 0.55),
            (0.28, 0.10),
            (0.35, 0.60),
            (0.45, 0.20),
            (0.52, 0.70),
            (0.62, 0.15),
            (0.70, 0.55),
            (0.78, 0.25),
            (0.88, 0.65),
            (1.00, 0.50),
        ]

        path.move(to: CGPoint(x: points[0].0 * w, y: points[0].1 * h))
        for i in 1..<points.count {
            path.addLine(to: CGPoint(x: points[i].0 * w, y: points[i].1 * h))
        }
        return path
    }
}

struct SplashView: View {
    @State private var runProgress: CGFloat = 0
    @State private var boltTo: CGFloat = 0
    @State private var boltFrom: CGFloat = 0
    @State private var isFinished = false

    var body: some View {
        if isFinished {
            ContentView()
        } else {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 24) {
                    // Running figure
                    Image(systemName: "figure.run")
                        .font(.system(size: 50))
                        .foregroundStyle(.white)
                        .offset(x: runProgress * 120) // Simple fixed offset, no GeometryReader

                    Text("SpeedUp")
                        .font(.title.bold())
                        .foregroundStyle(.white)

                    // Lightning — two layers, no blur
                    ZStack {
                        // Glow — wider yellow, no blur needed
                        LightningBolt()
                            .trim(from: boltFrom, to: boltTo)
                            .stroke(.yellow.opacity(0.3), lineWidth: 6)

                        // Main bolt
                        LightningBolt()
                            .trim(from: boltFrom, to: boltTo)
                            .stroke(.yellow, style: StrokeStyle(
                                lineWidth: 2,
                                lineCap: .round,
                                lineJoin: .round
                            ))
                    }
                    .frame(width: 200, height: 30)
                }
            }
            .task {
                // All animations compressed into ~1.2 seconds total
                withAnimation(.easeIn(duration: 0.8)) {
                    runProgress = 1
                }
                withAnimation(.easeIn(duration: 0.6).delay(0.1)) {
                    boltTo = 1
                }
                withAnimation(.easeIn(duration: 0.6).delay(0.3)) {
                    boltFrom = 1
                }

                // Wait for animations to finish, then show ContentView
                try? await Task.sleep(for: .seconds(1.5))
                withAnimation(.easeOut(duration: 0.3)) {
                    isFinished = true
                }
            }
        }
    }
}

#Preview {
    SplashView()
}
