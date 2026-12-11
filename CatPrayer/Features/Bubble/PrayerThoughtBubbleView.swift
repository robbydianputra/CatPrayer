import SwiftUI

enum BubbleHorizontalSide: Sendable {
    case leading
    case trailing
}

struct PrayerThoughtBubbleView: View {
    let snapshot: PrayerStatusSnapshot
    var side: BubbleHorizontalSide = .trailing

    var body: some View {
        VStack(alignment: side == .trailing ? .leading : .trailing, spacing: 4) {
            bubbleCard

            // Jejak pikiran komik: o o O mengarah ke kepala karakter
            thoughtTrail
                .padding(.horizontal, 14)
        }
        .fixedSize(horizontal: true, vertical: true)
    }

    private var bubbleCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let prevName = snapshot.previousPrayer?.name.rawValue,
               let prevTime = snapshot.formattedPreviousPrayerTime {
                HStack(spacing: 4) {
                    Text("Lalu:")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("\(prevName) \(prevTime)")
                        .font(.system(size: 8, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 6) {
                Text(snapshot.nextPrayer.name.rawValue)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Text(snapshot.formattedNextPrayerTime)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.blue)
            }

            Text((snapshot.formattedTimeRemaining))
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(snapshot.isApproachingNextPrayer ? .orange : .primary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1.2)
        )
        .shadow(color: .black.opacity(0.14), radius: 6, x: 0, y: 3)
    }

    private var thoughtTrail: some View {
        let offsets: [(CGFloat, CGFloat)] = side == .trailing
            ? [(0, 0), (7, 4), (13, 8)]
            : [(0, -8), (-7, -4), (-13, 0)]

        return ZStack {
            Circle()
                .fill(.regularMaterial)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
                .frame(width: 9, height: 9)
                .offset(x: offsets[0].0, y: offsets[0].1)

            Circle()
                .fill(.regularMaterial)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
                .frame(width: 6.5, height: 6.5)
                .offset(x: offsets[1].0, y: offsets[1].1)

            Circle()
                .fill(.regularMaterial)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
                .frame(width: 4, height: 4)
                .offset(x: offsets[2].0, y: offsets[2].1)
        }
        .frame(width: 24, height: 14)
    }
}
