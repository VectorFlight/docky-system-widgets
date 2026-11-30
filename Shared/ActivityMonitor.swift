import AppKit
import ApplicationServices

/// Opens Activity Monitor on a given tab.
///
/// Activity Monitor has no URL scheme or scripting dictionary. It reads the
/// `SelectedTab` preference only at launch, so:
/// - Not running: write the preference, then launch.
/// - Running: bring it forward, then press the tab through the Accessibility
///   API. This needs the host app (Docky) to have Accessibility access; without
///   it, Activity Monitor opens on the tab it already shows.
enum ActivityMonitor {
    /// Raw value = index of the tab in Activity Monitor's toolbar and the
    /// value of its `SelectedTab` preference.
    enum Tab: Int {
        case cpu = 0, memory, energy, disk, network
    }

    private static let bundleID = "com.apple.ActivityMonitor" as CFString

    static func open(tab: Tab) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID as String) else { return }
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID as String).isEmpty

        if !running {
            CFPreferencesSetAppValue("SelectedTab" as CFString, tab.rawValue as CFNumber, bundleID)
            CFPreferencesAppSynchronize(bundleID)
        }

        // Also reopens the main window if the user closed it.
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { app, _ in
            guard running, let pid = app?.processIdentifier, AXIsProcessTrusted() else { return }
            DispatchQueue.main.async { select(tab, pid: pid, attemptsLeft: 10) }
        }
    }

    /// The window can appear a moment after a reopen, so retry briefly.
    private static func select(_ tab: Tab, pid: pid_t, attemptsLeft: Int) {
        if pressTab(tab, pid: pid) || attemptsLeft <= 1 { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            select(tab, pid: pid, attemptsLeft: attemptsLeft - 1)
        }
    }

    private static func pressTab(_ tab: Tab, pid: pid_t) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        guard let window = element(app, kAXMainWindowAttribute) ?? children(app, kAXWindowsAttribute).first,
              let toolbar = children(window).first(where: { role($0) == kAXToolbarRole }),
              let group = findTabGroup(in: toolbar, depth: 3)
        else { return false }

        let buttons = children(group).filter { role($0) == kAXRadioButtonRole }
        guard buttons.indices.contains(tab.rawValue) else { return false }
        return AXUIElementPerformAction(buttons[tab.rawValue], kAXPressAction as CFString) == .success
    }

    /// The toolbar's radio group that holds the five tabs. Found by structure,
    /// not by title, so it works in every language.
    private static func findTabGroup(in el: AXUIElement, depth: Int) -> AXUIElement? {
        for child in children(el) {
            if role(child) == kAXRadioGroupRole,
               children(child).filter({ role($0) == kAXRadioButtonRole }).count == 5 {
                return child
            }
            if depth > 1, let found = findTabGroup(in: child, depth: depth - 1) { return found }
        }
        return nil
    }

    // MARK: AX helpers

    private static func attribute(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(el, name as CFString, &value) == .success ? value : nil
    }

    private static func element(_ el: AXUIElement, _ name: String) -> AXUIElement? {
        guard let v = attribute(el, name), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    private static func children(_ el: AXUIElement, _ name: String = kAXChildrenAttribute) -> [AXUIElement] {
        attribute(el, name) as? [AXUIElement] ?? []
    }

    private static func role(_ el: AXUIElement) -> String? {
        attribute(el, kAXRoleAttribute) as? String
    }
}
