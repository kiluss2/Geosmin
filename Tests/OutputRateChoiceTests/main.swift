import Foundation

// Logic tests for `Core/Playback/OutputRateChoice.swift`.

/// MOMENTUM 4 over USB.
let headphones: [Double] = [8_000, 16_000, 22_050, 32_000, 44_100, 48_000]
/// A DAC that runs every common rate up to 384 kHz.
let dac: [Double] = [44_100, 48_000, 88_200, 96_000, 176_400, 192_000, 352_800, 384_000]

// MARK: - The track's own rate

expect("44.1 on headphones", OutputRateChoice.deviceRate(for: 44_100, available: headphones), 44_100)
expect("48 on headphones", OutputRateChoice.deviceRate(for: 48_000, available: headphones), 48_000)
expect("96 on the DAC", OutputRateChoice.deviceRate(for: 96_000, available: dac), 96_000)
expect("192 on the DAC", OutputRateChoice.deviceRate(for: 192_000, available: dac), 192_000)
expect("rate reported with a fraction", OutputRateChoice.deviceRate(for: 44_100.4, available: headphones), 44_100)

// MARK: - Same family

expect("96 on headphones gives 48", OutputRateChoice.deviceRate(for: 96_000, available: headphones), 48_000)
expect("192 on headphones gives 48", OutputRateChoice.deviceRate(for: 192_000, available: headphones), 48_000)
expect("88.2 on headphones gives 44.1", OutputRateChoice.deviceRate(for: 88_200, available: headphones), 44_100)
expect("176.4 on headphones gives 44.1", OutputRateChoice.deviceRate(for: 176_400, available: headphones), 44_100)
expect("768 on the DAC gives 384", OutputRateChoice.deviceRate(for: 768_000, available: dac), 384_000)
expect("22.05 on the DAC gives 44.1", OutputRateChoice.deviceRate(for: 22_050, available: dac), 44_100)
expect("24 on the DAC gives 48", OutputRateChoice.deviceRate(for: 24_000, available: dac), 48_000)
expect("24 on headphones gives 48, not 8", OutputRateChoice.deviceRate(for: 24_000, available: headphones), 48_000)
expect("12 on headphones gives the lowest family rate above, 48", OutputRateChoice.deviceRate(for: 12_000, available: headphones), 48_000)
expect("64 on headphones gives 48, not 32", OutputRateChoice.deviceRate(for: 64_000, available: headphones), 48_000)
expect("88.2 on a device topping at 48 gives 44.1", OutputRateChoice.deviceRate(for: 88_200, available: [32_000, 44_100, 48_000]), 44_100)

// MARK: - No family rate

expect("32 on a 44.1/48 device gives 44.1", OutputRateChoice.deviceRate(for: 32_000, available: [44_100, 48_000]), 44_100)
expect("above every rate gives the highest", OutputRateChoice.deviceRate(for: 50_000, available: [44_100, 48_000]), 48_000)
expect("one fixed rate", OutputRateChoice.deviceRate(for: 44_100, available: [48_000]), 48_000)

// MARK: - Nothing to choose

expect("no rates", OutputRateChoice.deviceRate(for: 44_100, available: []), nil)
expect("unknown track rate", OutputRateChoice.deviceRate(for: 0, available: headphones), nil)

// MARK: - Ranges from CoreAudio

expect(
    "fixed ranges",
    OutputRateChoice.rates(fromRanges: [(48_000, 48_000), (44_100, 44_100), (48_000, 48_000)]),
    [44_100, 48_000]
)
expect(
    "continuous range",
    OutputRateChoice.rates(fromRanges: [(44_100, 192_000)]),
    [44_100, 48_000, 64_000, 88_200, 96_000, 176_400, 192_000]
)
expect("empty or broken ranges", OutputRateChoice.rates(fromRanges: [(0, 0), (96_000, 48_000)]), [])

finish()
