import CoreAudio
import Foundation

/// Settings > General > Playback > Match output sample rate: runs the default output device at
/// the playing track's rate, so the track reaches it without being converted.
///
/// Only devices with a choice of rates are changed, and never Bluetooth or AirPlay ones (their
/// rate is fixed by the link), nor virtual or aggregate devices. The device keeps the last rate
/// set when the option is turned off. CoreAudio calls run on a serial queue: a rate change makes
/// the device reconfigure, which can take a moment.
final class OutputSampleRateManager {
    static let shared = OutputSampleRateManager()
    static let enabledKey = "matchOutputSampleRate"
    /// Posted on the main queue once the default output device has been asked for a new rate, and
    /// again when a source starts while that set is still landing.
    static let didSetRateNotification = Notification.Name("OutputSampleRateDidSetRate")

    private let queue = DispatchQueue(label: "org.Petrichor.output-sample-rate")
    /// Rate of the source loaded now; nil after Stop, before anything played, while a stream
    /// connects, or when the rate is unknown. Read and written on `queue`.
    private var sourceRate: Double?
    /// The last rate asked of each device, and when (system uptime). A set lands only once the HAL
    /// has reconfigured the device, so right after one the device may still report its old rate.
    /// Read and written on `queue`.
    private var requests: [AudioObjectID: (rate: Double, uptime: TimeInterval)] = [:]
    private var listensForDeviceChanges = false

    /// How long a set is taken to be still landing: asked again for the same rate within it, the
    /// device isn't set a second time (a stream's format and its start arrive together). USB
    /// headphones take up to about 2.5 s to reconfigure.
    private static let landingTime: TimeInterval = 3

    private init() {}

    var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: Self.enabledKey)
    }

    /// The option was switched on or off (Settings writes `enabledKey`).
    func settingDidChange() {
        queue.async { self.apply() }
    }

    /// A track or stream started (`sampleRate` is its rate, nil when unknown), or playback
    /// stopped (nil), so a device plugged in later is left alone.
    func sourceDidChange(sampleRate: Double?) {
        queue.async {
            self.sourceRate = sampleRate
            self.apply()
        }
    }

    // MARK: - Private

    private func apply() {
        guard isEnabled else { return }
        listenForDeviceChanges()
        guard let source = sourceRate, source > 0 else { return }
        guard let device = Self.defaultOutputDevice() else { return }

        let name = Self.name(of: device)
        let transport = Self.transportType(of: device)
        guard !Self.fixedRateTransports.contains(transport) else { return }
        guard !Self.isHoggedByAnotherProcess(device) else {
            Logger.info("Output sample rate: \(name) is held by another app, left alone")
            return
        }

        let available = OutputRateChoice.rates(fromRanges: Self.availableRateRanges(of: device))
        guard available.count > 1,
              let target = OutputRateChoice.deviceRate(for: source, available: available) else { return }
        let current = Self.nominalRate(of: device)
        var replacesLandingSet = false
        if let request = requests[device] {
            let askedForTarget = abs(request.rate - target) < 1
            let landing = ProcessInfo.processInfo.systemUptime - request.uptime < Self.landingTime
            // At the rate, with no other rate on its way to it.
            if abs(current - target) < 1 && (askedForTarget || !landing) { return }
            // Our set to this rate is still landing: the source that just started is silent through
            // the same reconfigure, so it is told as if the set were its own.
            if askedForTarget && landing {
                Self.postDidSetRate()
                return
            }
            replacesLandingSet = !askedForTarget && landing
        } else if abs(current - target) < 1 {
            return
        }

        var rate = Float64(target)
        var address = Self.address(kAudioDevicePropertyNominalSampleRate)
        let status = AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<Float64>.size), &rate)
        if status == noErr {
            requests[device] = (rate: target, uptime: ProcessInfo.processInfo.systemUptime)
            Logger.info("Output sample rate: \(name) \(Int(current)) → \(Int(target)) Hz for a \(Int(source)) Hz source")
            Self.postDidSetRate()
            // Some drivers drop a set that matches the rate still in effect, after which the set
            // being replaced lands anyway: look again once both have settled.
            if replacesLandingSet {
                queue.asyncAfter(deadline: .now() + Self.landingTime + 0.2) { self.apply() }
            }
        } else {
            Logger.warning("Output sample rate: could not set \(name) to \(Int(target)) Hz (OSStatus \(status))")
        }
    }

    private static func postDidSetRate() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: didSetRateNotification, object: nil)
        }
    }

    /// Follows the default output device, so a device plugged in mid-track gets the track's rate.
    private func listenForDeviceChanges() {
        guard !listensForDeviceChanges else { return }
        listensForDeviceChanges = true
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue) { [weak self] _, _ in
            self?.apply()
        }
    }

    /// Unknown is listed too: some virtual drivers report it, as does a failed read.
    private static let fixedRateTransports: Set<UInt32> = [
        kAudioDeviceTransportTypeUnknown,
        kAudioDeviceTransportTypeBluetooth,
        kAudioDeviceTransportTypeBluetoothLE,
        kAudioDeviceTransportTypeAirPlay,
        kAudioDeviceTransportTypeVirtual,
        kAudioDeviceTransportTypeAggregate,
        kAudioDeviceTransportTypeAutoAggregate,
    ]

    private static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func value<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, initial: T) -> T? {
        var address = address(selector)
        var result = initial
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &result) {
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0)
        }
        return status == noErr ? result : nil
    }

    private static func defaultOutputDevice() -> AudioObjectID? {
        let device = value(
            AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice,
            initial: AudioObjectID(kAudioObjectUnknown)
        )
        guard let device, device != kAudioObjectUnknown else { return nil }
        return device
    }

    private static func transportType(of device: AudioObjectID) -> UInt32 {
        value(device, kAudioDevicePropertyTransportType, initial: UInt32(0)) ?? 0
    }

    private static func nominalRate(of device: AudioObjectID) -> Double {
        value(device, kAudioDevicePropertyNominalSampleRate, initial: Float64(0)) ?? 0
    }

    private static func isHoggedByAnotherProcess(_ device: AudioObjectID) -> Bool {
        let owner = value(device, kAudioDevicePropertyHogMode, initial: pid_t(-1)) ?? -1
        return owner != -1 && owner != getpid()
    }

    private static func name(of device: AudioObjectID) -> String {
        var address = address(kAudioObjectPropertyName)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &name) {
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, $0)
        }
        guard status == noErr, let name else { return "device \(device)" }
        return name.takeRetainedValue() as String
    }

    private static func availableRateRanges(of device: AudioObjectID) -> [(minimum: Double, maximum: Double)] {
        var address = address(kAudioDevicePropertyAvailableNominalSampleRates)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ranges = [AudioValueRange](repeating: AudioValueRange(), count: Int(size) / MemoryLayout<AudioValueRange>.stride)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &ranges) == noErr else { return [] }
        return ranges.map { (minimum: $0.mMinimum, maximum: $0.mMaximum) }
    }
}
