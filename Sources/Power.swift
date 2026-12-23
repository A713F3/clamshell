import Foundation
import IOKit
import IOKit.ps
import IOKit.pwr_mgt

let lowBattery = 10                         // on battery, stop below this percentage
let maxClosedAlone: TimeInterval = 2 * 3600 // longest run with the lid closed and no monitor

// MARK: - System state

func lidClosed() -> Bool {
    let svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    guard svc != 0 else { return false }
    defer { IOObjectRelease(svc) }
    let v = IORegistryEntryCreateCFProperty(svc, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)
    return (v?.takeRetainedValue() as? Bool) ?? false
}

func batteryIsLow() -> Bool {
    guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return false }
    for src in list {
        guard let d = IOPSGetPowerSourceDescription(blob, src)?.takeUnretainedValue() as? [String: Any],
              d["Power Source State"] as? String == "Battery Power",
              let pct = d["Current Capacity"] as? Int else { continue }
        return pct < lowBattery
    }
    return false
}

@discardableResult
func run(_ path: String, _ args: [String]) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return false }
    p.waitUntilExit()
    return p.terminationStatus == 0
}

func setSleepDisabled(_ on: Bool) -> Bool {
    run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", on ? "1" : "0"])
}

func wakeDisplays() {
    var id: IOPMAssertionID = 0
    IOPMAssertionDeclareUserActivity("Clamshell" as CFString, kIOPMUserActiveLocal, &id)
}
