import SwiftUI

struct SpeedGaugeView: View {
    let speed: Double
    let unit: String
    let isTesting: Bool
    let hasValue: Bool

    @State private var isAnimating = false

    private var progress: Double {
        guard hasValue else { return isTesting ? 0.28 : 0 }
        return min(max(speed / 1000, 0.04), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: 18)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [.blue, .cyan, .green],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 18, lineCap: .round)
                )
                .rotationEffect(.degrees(isTesting && !hasValue && isAnimating ? 270 : -90))
                .animation(.spring(response: 0.55, dampingFraction: 0.82), value: speed)
                .animation(
                    isTesting && !hasValue
                        ? .linear(duration: 1.2).repeatForever(autoreverses: false)
                        : .default,
                    value: isAnimating
                )

            VStack(spacing: 8) {
                Text(isTesting ? "TESTING" : "DOWNLOAD")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                    .tracking(1.6)

                Text(hasValue ? formattedSpeed : "—")
                    .font(.system(size: 58, weight: .semibold, design: .rounded))
                    .monospacedDigit()

                Text(unit)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .onAppear {
            isAnimating = isTesting
        }
        .onChange(of: isTesting) { newValue in
            isAnimating = newValue
        }
    }

    private var formattedSpeed: String {
        speed.formatted(.number.precision(.fractionLength(1)))
    }
}
