@preconcurrency import ApplicationServices

struct Accessibility {
  static func requestIfNeeded() -> Bool {
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
    return AXIsProcessTrustedWithOptions(options as CFDictionary)
  }
}
