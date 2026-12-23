import CoreGraphics
import Foundation

// MARK: - Displays

typealias SetEnabledFn = @convention(c) (OpaquePointer?, UInt32, Bool) -> Int32
let setEnabledFn: SetEnabledFn? = {
    guard let h = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_NOW),
          let s = dlsym(h, "CGSConfigureDisplayEnabled") else { return nil }
    return unsafeBitCast(s, to: SetEnabledFn.self)
}()

func onlineDisplays() -> [CGDirectDisplayID] {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16)
    var n: UInt32 = 0
    guard CGGetOnlineDisplayList(16, &ids, &n) == .success else { return [] }
    return Array(ids.prefix(Int(n)))
}

func onlineInternal() -> CGDirectDisplayID? {
    onlineDisplays().first { CGDisplayIsBuiltin($0) != 0 }
}

// With no displays left, macOS adds a placeholder identified as "unkn"/"virt". Ignore it.
func hasRealExternal() -> Bool {
    onlineDisplays().contains {
        CGDisplayIsBuiltin($0) == 0
            && CGDisplayVendorNumber($0) != 0x756E_6B6E
            && CGDisplayModelNumber($0) != 0x7669_7274
    }
}

func setDisplay(_ id: CGDirectDisplayID, enabled: Bool) -> Bool {
    guard let fn = setEnabledFn else { return false }
    var cfg: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&cfg) == .success else { return false }
    guard fn(cfg, id, enabled) == 0 else {
        CGCancelDisplayConfiguration(cfg)
        return false
    }
    // forSession: reverts on its own after logout or restart. Never make this permanent.
    return CGCompleteDisplayConfiguration(cfg, .forSession) == .success
}
