import AppKit

// MARK: - Simge (SVG)

func shellIcon(on: Bool) -> NSImage? {
    guard let url = Bundle.main.url(forResource: on ? "icon-on" : "icon-off", withExtension: "svg"),
          let img = NSImage(contentsOf: url) else { return nil }
    img.size = NSSize(width: 20, height: 16)
    img.isTemplate = true
    img.accessibilityDescription = "Clamshell"
    return img
}
