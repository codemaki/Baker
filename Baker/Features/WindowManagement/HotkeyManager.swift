import Cocoa
import Carbon

class HotkeyManager {

    typealias HotkeyHandler = () -> Void

    static let shared = HotkeyManager()

    private var hotkeys: [UInt32: HotkeyHandler] = [:]
    private var eventHandler: EventHandlerRef?

    private init() {
        setupEventHandler()
    }

    private func setupEventHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let callback: EventHandlerUPP = { (nextHandler, event, userData) -> OSStatus in
            var hotkeyID = EventHotKeyID()
            let status = GetEventParameter(event,
                            EventParamName(kEventParamDirectObject),
                            EventParamType(typeEventHotKeyID),
                            nil,
                            MemoryLayout<EventHotKeyID>.size,
                            nil,
                            &hotkeyID)

            guard status == noErr else {
                return OSStatus(eventNotHandledErr)
            }

            if let handler = HotkeyManager.shared.hotkeys[hotkeyID.id] {
                DispatchQueue.main.async {
                    handler()
                }
                return noErr
            }

            return OSStatus(eventNotHandledErr)
        }

        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventType, nil, &eventHandler)
    }

    @discardableResult
    func registerHotkey(keyCode: UInt32, modifiers: UInt32, id: UInt32, handler: @escaping HotkeyHandler) -> Bool {
        let hotkeyID = EventHotKeyID(signature: OSType(0x5743544C), id: id) // 'WCTL'
        var hotkeyRef: EventHotKeyRef?

        let status = RegisterEventHotKey(keyCode,
                                        modifiers,
                                        hotkeyID,
                                        GetApplicationEventTarget(),
                                        0,
                                        &hotkeyRef)

        if status == noErr {
            hotkeys[id] = handler
            print("Registered hotkey: \(keyCode) with modifiers: \(modifiers)")
            return true
        } else {
            print("Failed to register hotkey: \(status)")
            return false
        }
    }

    deinit {
        if let handler = eventHandler {
            RemoveEventHandler(handler)
        }
    }
}

// Key codes
extension HotkeyManager {
    static let kVK_H: UInt32 = 0x04
    static let kVK_J: UInt32 = 0x26
    static let kVK_K: UInt32 = 0x28
    static let kVK_L: UInt32 = 0x25
    static let kVK_Return: UInt32 = 0x24
    static let kVK_Delete: UInt32 = 0x33
}
