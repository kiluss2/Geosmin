import Foundation

/// Picks the rate an output device should run at for a track, so the track reaches the device
/// untouched, or through the simplest conversion when the device can't run at the track's rate.
enum OutputRateChoice {
    /// Rates tried inside a continuous range a device reports (some report 8 to 384 kHz).
    static let standardRates: [Double] = [
        8_000, 11_025, 12_000, 16_000, 22_050, 24_000, 32_000, 44_100, 48_000, 64_000, 88_200,
        96_000, 176_400, 192_000, 352_800, 384_000, 705_600, 768_000,
    ]

    /// The rates a device offers, from the ranges CoreAudio reports.
    static func rates(fromRanges ranges: [(minimum: Double, maximum: Double)]) -> [Double] {
        var rates = Set<Double>()
        for range in ranges where range.minimum > 0 && range.maximum >= range.minimum {
            if range.maximum - range.minimum < 1 {
                rates.insert(range.minimum)
            } else {
                standardRates
                    .filter { $0 >= range.minimum && $0 <= range.maximum }
                    .forEach { rates.insert($0) }
            }
        }
        return rates.sorted()
    }

    /// The device rate for a track of `source` Hz, or nil when there is nothing to choose from.
    ///
    /// 1. The track's own rate, when the device has it.
    /// 2. Else, when the device has rates above the track, nothing of it needs to be cut: the
    ///    lowest one of the same family (a whole multiple of the track's rate: 24 kHz gives 48),
    ///    else the lowest one above.
    /// 3. Else the device's top rate, or a rate of the same family that is nearly as high, since
    ///    a whole ratio converts more simply (88.2 kHz on a device that stops at 48 gives 44.1;
    ///    64 kHz gives 48, as its family rate 32 would cut far more).
    static func deviceRate(for source: Double, available: [Double]) -> Double? {
        let rates = Set(available.filter { $0 > 0 }).sorted()
        guard source > 0, let top = rates.last else { return nil }

        if let exact = rates.first(where: { abs($0 - source) < 1 }) { return exact }

        let above = rates.filter { $0 > source }
        if let first = above.first {
            return above.first(where: { isWholeRatio($0, source) }) ?? first
        }

        let nearTop = rates.filter { isWholeRatio($0, source) && $0 >= top * nearTopShare }
        return nearTop.last ?? top
    }

    /// How close to the top rate a family rate must be to be chosen over it: 44.1 kHz is about
    /// 92% of 48, so it counts; 32 kHz is 67% and does not.
    private static let nearTopShare = 0.9

    private static func isWholeRatio(_ a: Double, _ b: Double) -> Bool {
        let ratio = max(a, b) / min(a, b)
        return abs(ratio - ratio.rounded()) < 0.0001
    }
}
