import Cocoa

let app = NSApplication.shared
// main.swift 최상위 코드는 MainActor 격리가 아니므로 명시 (실제 실행은 항상 메인 스레드).
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate

// Make it a regular app that can show UI
app.setActivationPolicy(.accessory)

app.run()
