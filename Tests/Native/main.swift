import AppKit
import CoreGraphics

let evidence = URL(fileURLWithPath: CommandLine.arguments[1])
MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    var config = AppConfiguration.isolated(directory: evidence.appendingPathComponent("history"))
    var scheduled: [TimeInterval] = []
    var dismissActions: [() -> Void] = []
    var posted: [String] = []
    let presenter = PeonToastPresenter(scheduleTimer: { interval, action in
        scheduled.append(interval)
        dismissActions.append(action)
        return Timer(timeInterval: interval, repeats: false) { _ in }
    })
    config.notificationOutput = { posted.append($0.identifier) }
    let delegate = AppDelegate(configuration: config, peonToasts: presenter)
    app.delegate = delegate
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
        Task { @MainActor in
        func require(_ condition: Bool, _ name: String) {
            guard condition else { fputs("FAIL: \(name)\n", stderr); exit(1) }
            print("PASS: \(name)")
        }
        let controller = delegate.settingsController!
        let window = controller.window!
        require(window.isVisible, "isolated app launched and settings window is visible")
        require(Bundle.main.bundleIdentifier == "org.jobsdone.native-tests", "separate bundle identity")
        @MainActor func views(_ root: NSView) -> [NSView] { [root] + root.subviews.flatMap(views) }
        let controls = views(window.contentView!)
        let buttons = controls.compactMap { $0 as? NSButton }
        let switches = controls.compactMap { $0 as? NSSwitch }
        let event = switches.first { $0.identifier?.rawValue == "opened" }!
        event.performClick(nil)
        require(!NotificationPreferences(defaults: config.defaults).isEnabled(.opened), "real event action saved and read back")
        let issueToggle = switches.first { $0.identifier?.rawValue == "issueOpened" }!
        issueToggle.performClick(nil)
        require(!delegate.preferences.isEnabled(.issueOpened), "issue toggle saves preference")
        issueToggle.performClick(nil)
        let readyToggle = switches.first { $0.identifier?.rawValue == "mergeReady" }!
        readyToggle.performClick(nil)
        require(!delegate.preferences.isEnabled(.mergeReady), "merge-ready toggle saves preference")
        readyToggle.performClick(nil)
        let commentToggle = switches.first { $0.identifier?.rawValue == "commented" }!
        commentToggle.performClick(nil)
        require(!delegate.preferences.isEnabled(.commented), "comment toggle saves preference")
        commentToggle.performClick(nil)
        let sound = switches.first { $0.accessibilityLabel() == "Play celebration sounds" }!
        sound.performClick(nil)
        require(!delegate.preferences.soundEnabled, "real sound action saved")
        require(delegate.menu.items.first { $0.title == "Play Celebration Sound" }?.state == .off, "settings action synchronized menu")
        let menuSound = delegate.menu.items.first { $0.title == "Play Celebration Sound" }!
        app.sendAction(menuSound.action!, to: menuSound.target, from: menuSound)
        require(sound.state == .on && NotificationPreferences(defaults: config.defaults).soundEnabled, "menu action synchronized settings and defaults")
        let field = controls.compactMap { $0 as? NSTextField }.first { $0.placeholderString == "owner/repository" }!
        field.stringValue = " Owner/Repo "
        buttons.first { $0.title == "Add" }!.performClick(nil)
        require(NotificationPreferences(defaults: config.defaults).ignoredRepositories == ["owner/repo"], "real add action normalized and saved")
        let remove = views(window.contentView!).compactMap { $0 as? NSButton }.first { $0.identifier?.rawValue == "owner/repo" }!
        remove.performClick(nil)
        require(NotificationPreferences(defaults: config.defaults).ignoredRepositories.isEmpty, "real remove action saved")
        let visible = window.screen!.visibleFrame
        window.setFrameOrigin(NSPoint(x: window.frame.minX, y: visible.minY))
        let heightBeforeGrowth = window.frame.height
        field.stringValue = "owner/tall"
        buttons.first { $0.title == "Add" }!.performClick(nil)
        print("Window height \(heightBeforeGrowth) -> \(window.frame.height)")
        require(window.frame.minY >= visible.minY, "window grows for a new repository without leaving the screen")
        views(window.contentView!).compactMap { $0 as? NSButton }.first { $0.identifier?.rawValue == "owner/tall" }!.performClick(nil)
        window.center()
        let popups = controls.compactMap { $0 as? NSPopUpButton }
        let pack = popups.first { $0.accessibilityLabel() == "Sound pack" }!
        @MainActor func checkEventDetails(_ expected: [NotificationEvent: String]) {
            let labels = controls.compactMap { $0 as? NSTextField }.map { $0.stringValue }
            require(expected.count == NotificationEvent.allCases.count, "every event has an expected cue")
            for (kind, cue) in expected {
                let toggle = switches.first { $0.identifier?.rawValue == kind.rawValue }
                let help = toggle?.accessibilityHelp() ?? ""
                require(help.contains(cue) && labels.contains(help), "\(kind) shows and announces \(cue)")
            }
        }
        let peonCues: [NotificationEvent: String] = [.opened: "Work Work!", .merged: "Job’s done!", .ciFailed: "Me not that kind of orc!",
            .mergeReady: "Okie dokie", .committed: "Hmmm?", .commented: "Get ’em!", .issueOpened: "Something need doing?",
            .changesRequested: "What you want?", .reviewRequested: "Ready to work!"]
        checkEventDetails(peonCues)
        require(pack.titleOfSelectedItem == "Peon", "default sound pack is visible")
        app.sendAction(pack.action!, to: pack.target, from: pack)
        require(config.defaults.string(forKey: "soundPackID") == "peon", "sound pack action persists stable ID")
        pack.selectItem(withTitle: "Stronghold")
        app.sendAction(pack.action!, to: pack.target, from: pack)
        require(delegate.preferences.soundPack.id == "stronghold", "Stronghold selection persists")
        checkEventDetails([.opened: "Greetings, sire", .merged: "You are the greatest lord", .reviewRequested: "Feel the power",
            .mergeReady: "Excellent", .committed: "It’s a rout", .commented: "Constructing siege equipment", .issueOpened: "Once more unto the breach",
            .ciFailed: "Buildings are on fire", .changesRequested: "Wood needed"])
        let preview = delegate.menu.items.first { $0.title == "Test Notifications" }?.submenu
        require(preview?.items.contains { $0.title == "Opened PR — “Greetings, sire”" } == true, "opened PR preview names the Scribe greeting")
        pack.selectItem(withTitle: "OSRS")
        app.sendAction(pack.action!, to: pack.target, from: pack)
        require(delegate.preferences.soundPack.id == "osrs", "OSRS selection persists")
        checkEventDetails([.opened: "Teleport", .merged: "Quest Complete", .reviewRequested: "Slayer bell", .mergeReady: "Unique drop",
            .committed: "High Level Alchemy", .commented: "Abyssal whip special", .issueOpened: "Town Crier bell",
            .ciFailed: "You Are Dead!", .changesRequested: "Teleport blocked"])
        let osrsPreview = delegate.menu.items.first { $0.title == "Test Notifications" }?.submenu
        require(osrsPreview?.items.contains { $0.title == "Merged PR — Quest Complete" } == true, "merged PR preview names Quest Complete")
        pack.selectItem(withTitle: "Peon")
        app.sendAction(pack.action!, to: pack.target, from: pack)
        checkEventDetails(peonCues)
        let polling = popups.first { $0.accessibilityLabel() == "GitHub polling interval" }!
        polling.selectItem(at: 3)
        app.sendAction(polling.action!, to: polling.target, from: polling)
        require(NotificationPreferences(defaults: config.defaults).pollingInterval == 300, "polling action saved and read back")
        require(delegate.menu.items.contains { $0.title.contains("every 5 min") }, "polling action synchronized menu")
        let repo = MergedPR.Repository(nameWithOwner: "owner/repo")
        delegate.history = ActivityHistory(
            opened: (0..<10).map { OpenedPR(id: "o\($0)", title: "Opened \($0)", url: "https://github.com/owner/repo/pull/\($0)", number: $0,
                                           createdAt: Date(timeIntervalSinceNow: Double(-$0 * 60)), repository: repo) },
            merged: (0..<10).map { MergedPR(id: "m\($0)", title: "Merged \($0)", url: "https://github.com/owner/repo/pull/\($0)", number: $0,
                                           mergedAt: Date(timeIntervalSinceNow: Double(-$0 * 60 - 30)), repository: repo) })
        delegate.refreshMenu()
        let activity = delegate.menu.items.filter { ($0.representedObject as? String)?.hasPrefix("https://github.com/") == true }
        require(activity.count == AppDelegate.recentActivityLimit, "menu lists only the newest activity")
        require(activity.first?.representedObject as? String == "https://github.com/owner/repo/pull/0", "newest activity first")
        let all = delegate.menu.items.first { $0.title == "All Activity" || $0.title == "All Activity (20)" }
        require(all?.submenu?.items.map(\.title.first) == ["O", "M"], "full history grouped by kind; empty kinds omitted")
        require(all?.submenu?.items.first?.submenu?.items.count == 10, "category submenu keeps full history")
        if #available(macOS 14.0, *) { require(all?.badge?.itemCount == 20, "All Activity shows the total count") }
        let tests = delegate.menu.items.first { $0.title == "Test Notifications" }?.submenu
        require(tests?.items.filter { $0.action != nil }.count == ActivityKind.allCases.count, "tests grouped in one submenu")
        require(delegate.menu.items.count <= 22, "menu stays short with full history (\(delegate.menu.items.count) rows)")
        let iconSizes = Set(delegate.menu.items.compactMap(\.image?.size).map { "\($0)" })
        require(iconSizes == ["\(MenuStyle.iconCanvas)"], "row icons share one canvas so text stays in one column")
        require(delegate.menu.items.first?.view === delegate.statusView && delegate.menu.items.first?.isEnabled == false, "status header skipped by arrow keys")
        delegate.preferences.soundEnabled = false
        delegate.refreshMenu()
        require(!delegate.statusView.hasStateColumn, "header follows rows when no checkmark column")
        delegate.preferences.soundEnabled = true
        delegate.refreshMenu()
        require(delegate.statusView.hasStateColumn, "header follows rows with checkmark column")
        delegate.history = ActivityHistory()
        delegate.refreshMenu()
        require(delegate.menu.items.contains { $0.title.hasPrefix("No activity yet") && !$0.isEnabled }, "empty activity state")
        require(!delegate.menu.items.contains { $0.title.hasPrefix("All Activity") }, "no grouped history when everything is listed")
        let duration = popups.first { $0.accessibilityLabel() == "Notification duration" }!
        duration.selectItem(at: 3)
        app.sendAction(duration.action!, to: duration.target, from: duration)
        require(NotificationPreferences(defaults: config.defaults).notificationDuration == 15, "duration action saved and read back")
        let style = popups.first { $0.accessibilityLabel() == "Notification style" }!
        style.selectItem(at: 1)
        app.sendAction(style.action!, to: style.target, from: style)
        require(NotificationPreferences(defaults: config.defaults).nativeNotifications, "style action saved and read back")
        require(!duration.isEnabled, "macOS duration is unavailable")
        style.selectItem(at: 0)
        app.sendAction(style.action!, to: style.target, from: style)
        require(duration.isEnabled && duration.titleOfSelectedItem == "15 seconds", "Peon duration restored")
        await delegate.post(id: "jobsdone-test-duration", subtitle: "Timing", body: "Fixture", url: "https://github.com/owner/repo/pull/1")
        require(posted == ["jobsdone-test-duration"], "production post reached notification boundary")
        require(!scheduled.isEmpty && scheduled.allSatisfy { $0 == 15 }, "production post forwards selected duration for tests")
        require(app.windows.contains { $0.title == "Job’s Done — Timing" && $0.isVisible }, "production post showed toast")
        dismissActions.last!()
        try? await Task.sleep(nanoseconds: 50_000_000)
        require(!app.windows.contains { $0.title == "Job’s Done — Timing" && $0.isVisible }, "scheduled callback dismissed toast")
        scheduled.removeAll()
        delegate.preferences.notificationDuration = 30
        await delegate.post(event: .merged, repository: "owner/repo", id: "real-duration", subtitle: "Event timing", body: "Fixture", url: "https://github.com/owner/repo/pull/1")
        require(!scheduled.isEmpty && scheduled.allSatisfy { $0 == 30 }, "new event toast reads changed duration")
        require(posted.last == "real-duration", "event reached notification boundary")
        presenter.dismissAll()
        await delegate.post(event: .issueOpened, repository: "owner/repo", id: "issue-native", subtitle: "Issue opened · owner/repo #4", body: "Something need doing?", url: "https://github.com/owner/repo/issues/4")
        let issueWindow = app.windows.first { $0.title == "Job’s Done — Issue opened · owner/repo #4" && $0.isVisible }!
        require(views(issueWindow.contentView!).compactMap { $0 as? NSButton }.contains { $0.title == "Open Issue" }, "issue toast offers Open Issue")
        let issueBitmap = issueWindow.contentView!.bitmapImageRepForCachingDisplay(in: issueWindow.contentView!.bounds)!
        issueWindow.contentView!.displayIgnoringOpacity(issueWindow.contentView!.bounds, in: NSGraphicsContext(bitmapImageRep: issueBitmap)!)
        do {
            try issueBitmap.representation(using: .png, properties: [:])!.write(to: evidence.appendingPathComponent("issue-toast-view.png"))
        } catch {
            fputs("FAIL: issue capture write: \(error)\n", stderr); exit(1)
        }
        presenter.dismissAll()
        await delegate.post(event: .mergeReady, repository: "owner/repo", id: "ready-native", subtitle: "owner/repo #4",
                            body: "Improve notifications", url: "https://github.com/owner/repo/pull/4")
        let readyWindow = app.windows.first { $0.title == "Job’s Done — owner/repo #4" && $0.isVisible }!
        let readyView = readyWindow.contentView!
        require(views(readyView).compactMap { $0 as? NSTextField }.contains { $0.stringValue == "Ready to merge" }, "ready toast has event title")
        let readyBitmap = readyView.bitmapImageRepForCachingDisplay(in: readyView.bounds)!
        readyView.displayIgnoringOpacity(readyView.bounds, in: NSGraphicsContext(bitmapImageRep: readyBitmap)!)
        do { try readyBitmap.representation(using: .png, properties: [:])!.write(to: evidence.appendingPathComponent("ready-toast-view.png")) }
        catch { fputs("FAIL: ready toast capture: \(error)\n", stderr); exit(1) }
        presenter.dismissAll()
        await delegate.post(event: .commented, repository: "owner/repo", id: "comment-native", subtitle: "New comment · owner/repo #4", body: "@reviewer: Looks good!", url: "https://github.com/owner/repo/pull/4#issuecomment-1")
        let commentWindow = app.windows.first { $0.title == "Job’s Done — New comment · owner/repo #4" && $0.isVisible }!
        require(views(commentWindow.contentView!).compactMap { $0 as? NSTextField }.contains { $0.stringValue == "Get ’em!" }, "comment toast has event title")
        let commentBitmap = commentWindow.contentView!.bitmapImageRepForCachingDisplay(in: commentWindow.contentView!.bounds)!
        commentWindow.contentView!.displayIgnoringOpacity(commentWindow.contentView!.bounds, in: NSGraphicsContext(bitmapImageRep: commentBitmap)!)
        do { try commentBitmap.representation(using: .png, properties: [:])!.write(to: evidence.appendingPathComponent("comment-toast-view.png")) }
        catch { fputs("FAIL: comment capture: \(error)\n", stderr); exit(1) }
        presenter.dismissAll()
        delegate.preferences.notificationDuration = 15
        delegate.showSettings()
        require(delegate.settingsController === controller, "settings singleton reused")
        require(delegate.menu.items.contains { $0.title == "Settings…" && $0.keyEquivalent == "," }, "settings menu shortcut retained")
        window.contentView!.layoutSubtreeIfNeeded()
        let view = window.contentView!
        guard let viewport = view as? NSScrollView else {
            fputs("FAIL: expected scroll viewport\n", stderr); exit(1)
        }
        let document = viewport.documentView!
        print("Viewport: \(viewport.frame), document: \(document.frame), polling: \(polling.frame)")
        require(document.frame.width > 500 && document.frame.height > 700, "scroll document has full layout")
        let bitmap = document.bitmapImageRepForCachingDisplay(in: document.bounds)!
        document.displayIgnoringOpacity(document.bounds, in: NSGraphicsContext(bitmapImageRep: bitmap)!)
        do {
            try bitmap.representation(using: .png, properties: [:])!.write(to: evidence.appendingPathComponent("settings-content-view.png"))
        } catch {
            fputs("FAIL: capture write: \(error)\n", stderr)
            exit(1)
        }
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        let own = windows.filter { ($0[kCGWindowOwnerPID as String] as? Int) == Int(ProcessInfo.processInfo.processIdentifier) }
        print("On-screen window records for native harness: \(own.count); visible window number: \(window.windowNumber)")
        print("Capture is an NSView render, not a compositor screenshot.")
        let originalSize = window.contentView!.frame.size
        window.setContentSize(NSSize(width: 600, height: 600))
        window.contentView!.layoutSubtreeIfNeeded()
        document.scroll(NSPoint(x: 0, y: document.bounds.height - viewport.contentView.bounds.height))
        require(viewport.documentVisibleRect.maxY >= document.bounds.maxY - 1, "short window can scroll to footer")
        window.setContentSize(originalSize)
        document.scroll(.zero)
        let capture = Process()
        capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        capture.arguments = ["-x", "-l", String(window.windowNumber), evidence.appendingPathComponent("settings-window.png").path]
        do { try capture.run() }
        catch { fputs("FAIL: compositor capture: \(error)\n", stderr); exit(1) }
        capture.waitUntilExit()
        print("Compositor capture exit: \(capture.terminationStatus)")
        let fixturePack = SoundPack(id: "fixture", name: "Fixture", directory: evidence,
                                    soundLabels: ["Fixture.wav": "Fixture"], eventSounds: Dictionary(uniqueKeysWithValues: NotificationEvent.allCases.map { ($0, "Fixture.wav") }))
        let registry = SoundPackRegistry(packs: [config.soundPacks.defaultPack, fixturePack], defaultID: "peon")
        let fixtureSettings = NotificationSettingsController(preferences: NotificationPreferences(defaults: config.defaults, soundPacks: registry))
        let fixturePopup = views(fixtureSettings.window!.contentView!).compactMap { $0 as? NSPopUpButton }
            .first { $0.accessibilityLabel() == "Sound pack" }!
        fixturePopup.selectItem(at: 1)
        app.sendAction(fixturePopup.action!, to: fixturePopup.target, from: fixturePopup)
        require(NotificationPreferences(defaults: config.defaults, soundPacks: registry).soundPack.id == "fixture", "second registered pack action persists selection")
        fixtureSettings.refresh()
        require(fixturePopup.titleOfSelectedItem == "Fixture", "refresh retains second pack selection")
        config.defaults.removeObject(forKey: "soundPackID")
        fixtureSettings.close()
        window.close()
        exit(0)
        }
    }
    withExtendedLifetime(delegate) { app.run() }
}
