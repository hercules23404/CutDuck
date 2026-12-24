import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let defaults = UserDefaults.standard
    private let processes = AudioProcesses()
    private let music = MusicDucker()
    private let players = [PlayerDucker(bundleID: "com.spotify.client", curve: 3),
                           PlayerDucker(bundleID: "com.apple.Music", curve: 1)]
    private var fadeEnds: TimeInterval = 0
    private let meter = TimelineMeter()
    private var logic = DuckLogic()
    private var ducked = false
    private var ticks = 0
    private var timer: DispatchSourceTimer?
    private var signalSource: DispatchSourceSignal?

    private var item: NSStatusItem!
    private let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggle = NSMenuItem(title: "Lower music while CapCut plays", action: #selector(toggleEnabled), keyEquivalent: "")
    private let levelLabel = NSTextField(labelWithString: "")
    private let login = NSMenuItem(title: "Open at login", action: #selector(toggleLogin), keyEquivalent: "")
    private let fixAudio = NSMenuItem(title: "Allow audio access (needed)…", action: #selector(openAudioSettings), keyEquivalent: "")

    private let fixPlayers = NSMenuItem(title: "Allow control of your music player…", action: #selector(openAutomationSettings), keyEquivalent: "")

    private var enabled: Bool { defaults.bool(forKey: "enabled") }
    /// Clamped, so a bad saved value can never make the music louder.
    private var level: Float { Float(min(max(defaults.double(forKey: "level"), 0), 0.6)) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["enabled": true, "level": 0.1])
        buildMenu()
        showState()
        if !AudioPermission.isGranted { AudioPermission.request { log.notice("audio permission: \($0)") } }

        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        signalSource = source

        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: 0.05, leeway: .milliseconds(10))
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.cancel()
        meter.stop()
        music.stop()
        players.forEach { $0.restoreNow() }
    }

    private func tick() {
        ticks += 1
        if ticks % 10 == 1 { processes.refresh() }
        let playing = enabled && meter.isSounding(processes)
        if !enabled { meter.stop() }
        let next = logic.update(timelinePlaying: playing, now: ProcessInfo.processInfo.systemUptime)
        let changed = next != ducked
        if changed {
            ducked = next
            log.notice("timeline \(next ? "playing" : "stopped", privacy: .public)")
            showState()
        }
        updatePlayers(changed: changed)
        processes.selfLowered = Set(players.filter(\.isAllowed).map(\.bundleID))
        music.update(ducked: ducked, level: level, processes: processes)
    }

    private func updatePlayers(changed: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        if changed {
            fadeEnds = now + 1.5
            players.forEach { $0.update(ducked: ducked, level: level) }
        } else if ticks % 20 == 0, now > fadeEnds {
            // Catches players opened late, music started mid-timeline, and volumes left low by a crash.
            for player in players {
                player.prepare()
                if ducked || player.needsRestoring { player.update(ducked: ducked, level: level) }
            }
        }
    }

    // MARK: Menu

    private func buildMenu() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        status.isEnabled = false

        let slider = NSSlider(value: Double(level), minValue: 0, maxValue: 0.6, target: self, action: #selector(levelChanged))
        slider.setAccessibilityLabel("Music volume while CapCut plays")
        levelLabel.font = .menuFont(ofSize: 0)
        let stack = NSStackView(views: [levelLabel, slider])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.edgeInsets = NSEdgeInsets(top: 4, left: 14, bottom: 6, right: 14)
        stack.frame = NSRect(x: 0, y: 0, width: 270, height: 52)
        slider.widthAnchor.constraint(equalToConstant: 242).isActive = true
        let sliderItem = NSMenuItem()
        sliderItem.view = stack

        for entry in [toggle, login, fixAudio, fixPlayers] { entry.target = self }
        menu.items = [status, .separator(), toggle, sliderItem, .separator(), fixAudio, fixPlayers, login, .separator(),
                      NSMenuItem(title: "Quit CutDuck", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")]
        item.menu = menu
        updateLevelLabel()
    }

    func menuWillOpen(_ menu: NSMenu) { showState() }

    private func showState() {
        toggle.state = enabled ? .on : .off
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        fixAudio.isHidden = AudioPermission.isGranted
        fixPlayers.isHidden = !players.contains(where: \.isDenied)
        status.title = !enabled ? "Off" : !AudioPermission.isGranted ? "Needs audio access to hear CapCut" : ducked ? "CapCut is playing, music lowered" : "Waiting for CapCut to play"
        let symbol = !enabled ? "speaker.slash" : ducked ? "speaker.wave.1.fill" : "music.note"
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "CutDuck: \(status.title)")
    }

    private func updateLevelLabel() {
        let percent = Int((level * 100).rounded())
        levelLabel.stringValue = percent == 0 ? "Lower music to: silent" : "Lower music to: \(percent)%"
    }

    @objc private func toggleEnabled() {
        defaults.set(!enabled, forKey: "enabled")
        if !enabled { logic.reset() }
        showState()
    }

    @objc private func levelChanged(_ slider: NSSlider) {
        defaults.set((slider.doubleValue * 100).rounded() / 100, forKey: "level")
        updateLevelLabel()
        if ducked { players.forEach { $0.update(ducked: true, level: level) } }
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { log.error("login item: \(error.localizedDescription, privacy: .public)") }
        showState()
    }

    @objc private func openAudioSettings() { openPrivacy("Privacy_ScreenCapture") }
    @objc private func openAutomationSettings() { openPrivacy("Privacy_Automation") }
    private func openPrivacy(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
