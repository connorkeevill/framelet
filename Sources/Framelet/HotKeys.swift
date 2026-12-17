import Carbon

@MainActor
final class HotKeys {
    nonisolated private static let signature: OSType = 0x46524D4C
    private let action: (CaptureMode) -> Void
    private var handler: EventHandlerRef?
    private var refs: [EventHotKeyRef] = []
    private(set) var registered: Set<CaptureMode> = []

    init(action: @escaping (CaptureMode) -> Void) {
        self.action = action
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event, OSType(kEventParamDirectObject), OSType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard status == noErr, key.signature == HotKeys.signature,
                  CaptureMode.allCases.indices.contains(Int(key.id)) else { return OSStatus(eventNotHandledErr) }
            let hotKeys = Unmanaged<HotKeys>.fromOpaque(userData).takeUnretainedValue()
            let mode = CaptureMode.allCases[Int(key.id)]
            Task { @MainActor in hotKeys.action(mode) }
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard result == noErr else { return }
        for (index, key) in [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3].enumerated() {
            var reference: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
            let result = RegisterEventHotKey(UInt32(key), UInt32(cmdKey | optionKey | shiftKey), id,
                                             GetApplicationEventTarget(), 0, &reference)
            if result == noErr, let reference {
                refs.append(reference)
                registered.insert(CaptureMode.allCases[index])
            }
        }
    }

    deinit {
        for reference in refs { UnregisterEventHotKey(reference) }
        if let handler { RemoveEventHandler(handler) }
    }
}
