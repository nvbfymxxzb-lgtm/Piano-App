import Foundation
import CoreMIDI
import PianoCore

/// Talks to the piano through Core MIDI: listens to every MIDI source (USB or Bluetooth) and can send notes back.
/// Talks to the piano through Core MIDI. It listens only to the input the learner chose (or the only one present),
/// sends demonstrations only to the matching output, and reports the piano as disconnected when that device goes,
/// even if other MIDI devices remain (review T8). The rules themselves are in `MIDIRouting`.
final class MIDIManager: ObservableObject {
    @Published private(set) var inputs: [MIDIEndpointInfo] = []
    @Published private(set) var outputs: [MIDIEndpointInfo] = []
    @Published private(set) var choice = MIDIRouting.Choice(input: nil, output: nil, needsChoice: false, route: .midi)
    @Published private(set) var lastMessageText = "Nothing received yet"
    @Published private(set) var pedalValue = 0
    @Published private(set) var messageCount = 0

    var isConnected: Bool { choice.isConnected }
    var canSend: Bool { choice.output != nil }
    var sourceNames: [String] { inputs.filter { $0.id == choice.input }.map { "\($0.name) (\(routeName($0.route)))" } }
    var destinationNames: [String] { outputs.filter { $0.id == choice.output }.map { $0.name } }
    var route: InputSource { choice.route }

    /// Called on the main thread for every note and pedal message, with the time it happened in microseconds.
    var onMessage: ((MIDIDecoder.Message, Int64) -> Void)?
    /// Called on the main thread when the chosen piano appears or disappears.
    var onConnectionChange: ((Bool) -> Void)?

    private var client = MIDIClientRef()
    private var inputPort = MIDIPortRef()
    private var outputPort = MIDIPortRef()
    private var connectedSource: MIDIEndpointRef = 0
    /// Pins the automatically chosen piano and reports every change of input as a boundary (review R4).
    private var tracker = MIDIRouting.Tracker()
    private var outputEndpoint: MIDIEndpointRef = 0
    private var refreshPending = false
    private let defaults = UserDefaults.standard

    private var savedInput: Int32? {
        get { (defaults.object(forKey: "midi.input") as? Int).map { Int32(truncatingIfNeeded: $0) } }
        set { if let v = newValue { defaults.set(Int(v), forKey: "midi.input") } else { defaults.removeObject(forKey: "midi.input") } }
    }
    private var savedOutput: Int32? {
        get { (defaults.object(forKey: "midi.output") as? Int).map { Int32(truncatingIfNeeded: $0) } }
        set { if let v = newValue { defaults.set(Int(v), forKey: "midi.output") } else { defaults.removeObject(forKey: "midi.output") } }
    }

    init() {
        let status = MIDIClientCreateWithBlock("PianoTutor" as CFString, &client) { [weak self] _ in
            // Any change to the MIDI setup: look again, once, shortly afterwards.
            DispatchQueue.main.async { self?.scheduleRefresh() }
        }
        guard status == noErr else { lastMessageText = "MIDI is not available on this device (error \(status))."; return }
        MIDIInputPortCreateWithProtocol(client, "PianoTutor In" as CFString, ._1_0, &inputPort) { [weak self] eventList, _ in
            self?.receive(eventList)
        }
        MIDIOutputPortCreate(client, "PianoTutor Out" as CFString, &outputPort)
        refresh()
    }

    func routeName(_ r: InputSource) -> String {
        switch r { case .bleMidi: return "Bluetooth"; case .usbMidi: return "USB"; default: return "MIDI" }
    }

    /// The learner's choice of piano. Nil forgets it.
    func selectInput(_ id: Int32?) {
        savedInput = id; savedOutput = nil
        if id == nil { tracker.forgetAutomaticChoice() }
        refresh()
    }
    func selectOutput(_ id: Int32?) { savedOutput = id; refresh() }

    private func scheduleRefresh() {
        guard !refreshPending else { return }
        refreshPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.refreshPending = false
            self?.refresh()
        }
    }

    private func string(_ object: MIDIObjectRef, _ property: CFString) -> String? {
        var value: Unmanaged<CFString>?
        guard MIDIObjectGetStringProperty(object, property, &value) == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    private func info(_ endpoint: MIDIEndpointRef) -> MIDIEndpointInfo {
        var uid: Int32 = 0
        MIDIObjectGetIntegerProperty(endpoint, kMIDIPropertyUniqueID, &uid)
        var driver = string(endpoint, kMIDIPropertyDriverOwner) ?? ""
        if driver.isEmpty {
            var entity = MIDIEntityRef(), device = MIDIDeviceRef()
            if MIDIEndpointGetEntity(endpoint, &entity) == noErr, MIDIEntityGetDevice(entity, &device) == noErr {
                driver = string(device, kMIDIPropertyDriverOwner) ?? ""
            }
        }
        return MIDIEndpointInfo(id: uid, name: string(endpoint, kMIDIPropertyDisplayName) ?? "MIDI device", driver: driver)
    }

    private func isOffline(_ endpoint: MIDIEndpointRef) -> Bool {
        var offline: Int32 = 0
        MIDIObjectGetIntegerProperty(endpoint, kMIDIPropertyOffline, &offline)
        return offline != 0
    }

    /// Finds the current MIDI devices, applies the routing rules and listens only to the chosen input.
    func refresh() {
        var sources: [(MIDIEndpointRef, MIDIEndpointInfo)] = []
        for i in 0..<MIDIGetNumberOfSources() {
            let endpoint = MIDIGetSource(i)
            if endpoint != 0 && !isOffline(endpoint) { sources.append((endpoint, info(endpoint))) }
        }
        var destinations: [(MIDIEndpointRef, MIDIEndpointInfo)] = []
        for i in 0..<MIDIGetNumberOfDestinations() {
            let endpoint = MIDIGetDestination(i)
            if endpoint != 0 && !isOffline(endpoint) { destinations.append((endpoint, info(endpoint))) }
        }
        inputs = sources.map { $0.1 }
        outputs = destinations.map { $0.1 }
        let update = tracker.update(inputs: inputs, outputs: outputs, savedInput: savedInput, savedOutput: savedOutput)
        choice = update.choice

        let wanted = sources.first { $0.1.id == choice.input }?.0 ?? 0
        if wanted != connectedSource {
            if connectedSource != 0 { MIDIPortDisconnectSource(inputPort, connectedSource) }
            if wanted != 0 { MIDIPortConnectSource(inputPort, wanted, nil) }
            connectedSource = wanted
        }
        outputEndpoint = destinations.first { $0.1.id == choice.output }?.0 ?? 0
        // Every change of the chosen input is a boundary: a swap is a disconnect, then a connect (never a silent switch).
        for change in update.changes {
            switch change {
            case .disconnected: onConnectionChange?(false)
            case .connected: onConnectionChange?(true)
            }
        }
    }

    private func receive(_ eventList: UnsafePointer<MIDIEventList>) {
        var decoded: [(MIDIDecoder.Message, Int64)] = []
        for packet in eventList.unsafeSequence() {
            let stamp = packet.pointee.timeStamp
            let timeUs = stamp == 0 ? Clock.nowUs : Clock.microseconds(hostTime: stamp)
            let count = Int(packet.pointee.wordCount)
            withUnsafeBytes(of: packet.pointee.words) { raw in
                let words = raw.bindMemory(to: UInt32.self)
                for i in 0..<min(count, words.count) {
                    if let message = MIDIDecoder.decode(umpWord: words[i]) { decoded.append((message, timeUs)) }
                }
            }
        }
        guard !decoded.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for (message, timeUs) in decoded { self.deliver(message, timeUs: timeUs) }
        }
    }

    /// On the main thread: shows one message from the piano and passes it on, with its time stamp unchanged.
    /// Core MIDI input arrives here, and so do the cloud build's speed-check keys (`PerfProbe`), so both take the same path.
    func deliver(_ message: MIDIDecoder.Message, timeUs: Int64) {
        messageCount += 1
        switch message.type {
        case .noteOn: lastMessageText = "Key down: \(MIDINote.name(message.pitch ?? 0)), strength \(message.velocity ?? 0)"
        case .noteOff: lastMessageText = "Key up: \(MIDINote.name(message.pitch ?? 0))"
        case .pedal: pedalValue = message.pedalValue ?? 0; lastMessageText = "Pedal: \(message.pedalValue ?? 0)"
        default: break
        }
        onMessage?(message, timeUs)
    }

    private func send(status: UInt8, data1: UInt8, data2: UInt8) {
        guard canSend else { return }
        var word = UInt32(0x2000_0000) | (UInt32(status) << 16) | (UInt32(data1) << 8) | UInt32(data2)
        let size = MemoryLayout<MIDIEventList>.size
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: MemoryLayout<MIDIEventList>.alignment)
        defer { buffer.deallocate() }
        let list = buffer.bindMemory(to: MIDIEventList.self, capacity: 1)
        let packet = MIDIEventListInit(list, ._1_0)
        _ = MIDIEventListAdd(list, size, packet, 0, 1, &word)
        // Only the chosen output: demonstrations never go to another device.
        if outputEndpoint != 0 && !isOffline(outputEndpoint) { MIDISendEventList(outputPort, outputEndpoint, list) }
    }

    func noteOn(_ note: Int, velocity: Int) { send(status: 0x90, data1: UInt8(clamping: note), data2: UInt8(clamping: max(1, min(127, velocity)))) }
    func noteOff(_ note: Int) { send(status: 0x80, data1: UInt8(clamping: note), data2: 0) }
    /// Silences anything the app started on the piano.
    func allNotesOff() { send(status: 0xB0, data1: 123, data2: 0) }
}
