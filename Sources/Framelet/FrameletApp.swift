import AppKit
import Carbon
import FrameletCore
import SwiftUI
import UniformTypeIdentifiers

@main
@MainActor
enum FrameletApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = FrameletDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class FrameletDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var latest: Capture?
    private var preview: NSPanel?
    private var previewTimeout: Task<Void, Never>?
    private var editor: NSWindow?
    private var editorCaptureDate: Date?
    private var hotKeys: HotKeys?
    private var busy = false
    private var recognizing = false
    private var saving = false
    private lazy var editItem = item("Annotate Latest…", #selector(editLatest))
    private lazy var copyItem = item("Copy Latest", #selector(copyLatest))
    private lazy var saveItem = item("Save Latest PNG…", #selector(saveLatest))
    private lazy var textItem = item("Copy Text from Latest", #selector(copyText))
    private var captureItems: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        status.button?.image = NSImage(systemSymbolName: "viewfinder", accessibilityDescription: "Framelet")
        status.button?.toolTip = "Framelet"
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        hotKeys = HotKeys { [weak self] mode in self?.capture(mode) }
        for (index, mode) in CaptureMode.allCases.enumerated() {
            let command = item(mode.rawValue, #selector(captureFromMenu(_:)))
            command.tag = index
            if hotKeys?.registered.contains(mode) == true {
                command.keyEquivalent = mode.shortcut
                command.keyEquivalentModifierMask = [.command, .option, .shift]
            }
            captureItems.append(command)
            menu.addItem(command)
        }
        menu.addItem(.separator())
        for command in [editItem, copyItem, saveItem, textItem] {
            menu.addItem(command)
        }
        menu.addItem(.separator())
        menu.addItem(item("Quit Framelet", #selector(quit), key: "q"))
        status.menu = menu

        if CommandLine.arguments.contains("--demo") {
            do {
                let captured = try makeDemo()
                latest = captured
                if CommandLine.arguments.contains("--preview") {
                    showPreview(captured)
                } else {
                    editLatest()
                }
            } catch {
                showError(error)
            }
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        for item in captureItems { item.isEnabled = !busy && !saving }
        editItem.isEnabled = latest != nil && !busy && !saving
        copyItem.isEnabled = latest != nil && !busy
        saveItem.isEnabled = latest != nil && !busy && !saving
        textItem.isEnabled = latest != nil && !busy && !recognizing
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func captureFromMenu(_ sender: NSMenuItem) {
        capture(CaptureMode.allCases[sender.tag])
    }

    private func capture(_ mode: CaptureMode) {
        guard !busy, !saving else { return }
        guard CGPreflightScreenCaptureAccess() else {
            if !CGRequestScreenCaptureAccess() {
                let alert = NSAlert()
                alert.messageText = "Framelet needs Screen Recording permission"
                alert.informativeText = "Allow Framelet in Privacy & Security → Screen & System Audio Recording, then quit and reopen Framelet."
                alert.addButton(withTitle: "Open System Settings")
                alert.addButton(withTitle: "Not Now")
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn,
                   let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
                }
            }
            return
        }
        busy = true
        dismissPreview()
        let editorWasVisible = editor?.isVisible == true
        editor?.orderOut(nil)
        Task {
            defer { busy = false }
            do {
                try await Task.sleep(for: .milliseconds(180))
                if let captured = try await Capture.take(mode) {
                    latest = captured
                    showPreview(captured)
                } else if editorWasVisible {
                    editor?.orderFront(nil)
                }
            } catch {
                if editorWasVisible { editor?.orderFront(nil) }
                showError(error)
            }
        }
    }

    private func showPreview(_ captured: Capture) {
        dismissPreview()
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let panel = NSPanel(
            contentRect: NSRect(x: area.maxX - 330, y: area.minY + 16, width: 314, height: 228),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = PreviewHostingView(rootView: PreviewView(
            capture: captured,
            copy: { [weak self] in
                self?.copy(captured, marks: [])
                self?.dismissPreview()
            },
            edit: { [weak self] in self?.editLatest() },
            dismiss: { [weak self] in self?.dismissPreview() }
        ))
        preview = panel
        panel.orderFrontRegardless()
        previewTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled { self?.dismissPreview() }
        }
    }

    private func dismissPreview() {
        previewTimeout?.cancel()
        previewTimeout = nil
        preview?.orderOut(nil)
        preview = nil
    }

    @objc private func editLatest() {
        guard let latest else { return }
        dismissPreview()
        let window = editor ?? NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 850, height: 590),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false
        )
        window.title = "Framelet — Annotate"
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 479, height: 360)
        if editorCaptureDate != latest.date {
            window.contentView = NSHostingView(rootView: EditorView(
                capture: latest,
                copy: { [weak self] in self?.copy(latest, marks: $0) },
                save: { [weak self] in self?.save(latest, marks: $0) }
            ))
            editorCaptureDate = latest.date
        }
        if editor == nil { window.center() }
        editor = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func copyLatest() {
        guard let latest else { return }
        copy(latest, marks: [])
    }

    @objc private func saveLatest() {
        guard let latest else { return }
        save(latest, marks: [])
    }

    private func png(_ capture: Capture, marks: [Mark]) throws -> Data {
        guard let image = ImageEditing.render(capture.image, marks: marks), let data = ImageEditing.png(image) else {
            throw CaptureError.imageEncoding
        }
        return data
    }

    private func copy(_ capture: Capture, marks: [Mark]) {
        do {
            let data = try png(capture, marks: marks)
            let item = NSPasteboardItem()
            item.setData(data, forType: .png)
            NSPasteboard.general.clearContents()
            if !NSPasteboard.general.writeObjects([item]) { throw CaptureError.clipboard }
        } catch {
            showError(error)
        }
    }

    private func save(_ capture: Capture, marks: [Mark]) {
        guard !saving else { return }
        saving = true
        dismissPreview()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = capture.name + ".png"
        panel.canCreateDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] result in
            guard let self else { return }
            self.saving = false
            guard result == .OK, let url = panel.url else { return }
            do {
                try self.png(capture, marks: marks).write(to: url, options: .atomic)
            } catch {
                self.showError(error)
            }
        }
    }

    @objc private func copyText() {
        guard let latest, !recognizing else { return }
        recognizing = true
        Task {
            defer { recognizing = false }
            do {
                let text = try await Task.detached(priority: .userInitiated) { try latest.recognizeText() }.value
                guard !text.isEmpty else {
                    let alert = NSAlert()
                    alert.messageText = "No text found"
                    alert.informativeText = "Try capturing a larger or sharper view of the text."
                    NSApp.activate(ignoringOtherApps: true)
                    alert.runModal()
                    return
                }
                NSPasteboard.general.clearContents()
                if !NSPasteboard.general.setString(text, forType: .string) { throw CaptureError.clipboard }
            } catch {
                showError(error)
            }
        }
    }

    private func showError(_ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        NSAlert(error: error).runModal()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

private final class PreviewHostingView: NSHostingView<PreviewView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
