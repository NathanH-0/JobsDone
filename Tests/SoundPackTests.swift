import AppKit
import Foundation
@testable import JobsDone
import Testing
import UserNotifications

struct SoundPackTests {
    @Test @MainActor func selectedPackRoutesBothDeliveryPaths() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let peon = SoundPack(id: "peon", name: "Peon", directory: root.appendingPathComponent("peon"),
                             soundLabels: ["Default.wav": "Default"], eventSounds: Dictionary(uniqueKeysWithValues: NotificationEvent.allCases.map { ($0, "Default.wav") }))
        let other = SoundPack(id: "other", name: "Other", directory: root.appendingPathComponent("other"),
                              soundLabels: ["Hello.wav": "Hello", "Done.wav": "Done", "Unused.wav": "Unused"],
                              eventSounds: [.opened: "Hello.wav", .merged: "Done.wav", .committed: "Hello.wav", .issueOpened: "Done.wav", .commented: "Hello.wav", .mergeReady: "Done.wav", .ciFailed: "Hello.wav", .changesRequested: "Done.wav", .reviewRequested: "Hello.wav"])
        let registry = SoundPackRegistry(packs: [peon, other], defaultID: "peon")
        var config = AppConfiguration.isolated(directory: root)
        let suite = config.defaults
        defer { for key in suite.dictionaryRepresentation().keys { suite.removeObject(forKey: key) } }
        config.soundPacks = registry
        var files: [URL] = []
        var requests: [UNNotificationRequest] = []
        config.soundOutput = { files.append($0); return true }
        config.notificationOutput = { requests.append($0) }
        let app = AppDelegate(configuration: config)
        app.notificationState = .ready
        #expect(app.preferences.soundPack.id == "peon")
        app.preferences.soundPack = other
        #expect(NotificationPreferences(defaults: suite, soundPacks: registry).soundPack.id == "other")
        for event in NotificationEvent.allCases {
            #expect(await app.playSound(event: event, repository: "o/r"))
        }
        #expect(files == ["Hello.wav", "Done.wav", "Hello.wav", "Done.wav", "Hello.wav", "Done.wav", "Hello.wav", "Done.wav", "Hello.wav"].map { root.appendingPathComponent("other/" + $0) })
        app.preferences.nativeNotifications = true
        for event in NotificationEvent.allCases {
            await app.post(event: event, repository: "o/r", id: event.rawValue, subtitle: "Fixture", body: "Fixture",
                           url: "https://github.com/o/r/pull/1")
        }
        #expect(requests.count == NotificationEvent.allCases.count)
        // Packs other than Peon get plain titles, not Peon's voice lines.
        #expect(requests.map(\.content.title) == ["PR opened", "PR merged", "New commit", "Issue opened", "New comment",
                                                  "Ready to merge", "CI failed", "Changes requested", "Your review was requested"])
        let nativeNames = ["other-Hello.wav", "other-Done.wav", "other-Hello.wav", "other-Done.wav", "other-Hello.wav", "other-Done.wav", "other-Hello.wav", "other-Done.wav", "other-Hello.wav"]
        for (request, name) in zip(requests, nativeNames) {
            let sound = try #require(request.content.sound)
            let data = try NSKeyedArchiver.archivedData(withRootObject: sound, requiringSecureCoding: true)
            let archive = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
            let objects = archive?["$objects"] as? [Any] ?? []
            #expect(objects.compactMap { $0 as? String }.contains(name))
        }
        app.preferences.soundEnabled = false
        let mutedApp = AppDelegate(configuration: config)
        mutedApp.notificationState = .ready
        await mutedApp.post(id: "muted", subtitle: "Fixture", body: "Fixture", url: "https://github.com/o/r/pull/1")
        #expect(requests.last?.content.sound == nil)
        suite.set("removed", forKey: "soundPackID")
        #expect(app.preferences.soundPack.id == "peon")
        suite.set(42, forKey: "soundPackID")
        #expect(app.preferences.soundPack.id == "peon")
        suite.removeObject(forKey: "soundPackID")
    }

    @Test func strongholdRoutesItsSelectedCues() throws {
        let packs = SoundPackRegistry.bundled
        let stronghold = packs.pack(id: "stronghold")
        #expect(stronghold.id == "stronghold")
        let file = stronghold.fileURL(for: .opened)
        #expect(file.lastPathComponent == "GreetingsSire.wav")
        #expect(file.deletingLastPathComponent().lastPathComponent == "stronghold")
        #expect(stronghold.notificationSoundName(for: .opened) == "stronghold-GreetingsSire.wav")
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/SoundPacks/stronghold/GreetingsSire.wav")
        let clip = try #require(NSSound(contentsOf: source, byReference: false))
        #expect(abs(clip.duration - 1.2) < 0.01)
        let reviewFile = stronghold.fileURL(for: .changesRequested)
        #expect(reviewFile == file.deletingLastPathComponent().appendingPathComponent("WoodNeeded.wav"))
        #expect(stronghold.notificationSoundName(for: .changesRequested) == "stronghold-WoodNeeded.wav")
        let reviewSource = source.deletingLastPathComponent().appendingPathComponent(reviewFile.lastPathComponent)
        let reviewClip = try #require(NSSound(contentsOf: reviewSource, byReference: false))
        #expect(abs(reviewClip.duration - 0.81) < 0.02)
        let ciFile = stronghold.fileURL(for: .ciFailed)
        #expect(ciFile == file.deletingLastPathComponent().appendingPathComponent("BuildingsAreOnFire.wav"))
        #expect(stronghold.notificationSoundName(for: .ciFailed) == "stronghold-BuildingsAreOnFire.wav")
        let ciSource = source.deletingLastPathComponent().appendingPathComponent(ciFile.lastPathComponent)
        let ciClip = try #require(NSSound(contentsOf: ciSource, byReference: false))
        #expect(abs(ciClip.duration - 2.68) < 0.02)
        let mergedFile = stronghold.fileURL(for: .merged)
        #expect(mergedFile == file.deletingLastPathComponent().appendingPathComponent("GreatestLord.wav"))
        #expect(stronghold.notificationSoundName(for: .merged) == "stronghold-GreatestLord.wav")
        let mergedSource = source.deletingLastPathComponent().appendingPathComponent(mergedFile.lastPathComponent)
        let mergedClip = try #require(NSSound(contentsOf: mergedSource, byReference: false))
        #expect(abs(mergedClip.duration - 3.90) < 0.02)
        let remaining: [NotificationEvent: String] = [.reviewRequested: "FeelThePower.wav", .mergeReady: "Excellent.wav", .committed: "ItsARout.wav",
                                                       .commented: "ConstructingSiegeEquipment.wav", .issueOpened: "OnceMoreUntoTheBreach.wav"]
        #expect(Set(NotificationEvent.allCases.map { stronghold.fileURL(for: $0) }).count == NotificationEvent.allCases.count)
        for (event, name) in remaining {
            #expect(stronghold.fileURL(for: event) == file.deletingLastPathComponent().appendingPathComponent(name))
            #expect(stronghold.notificationSoundName(for: event) == "stronghold-" + name)
            let wav = source.deletingLastPathComponent().appendingPathComponent(name)
            let sound = try #require(NSSound(contentsOf: wav, byReference: false))
            #expect(sound.duration > 0 && sound.duration < 30)
        }
    }

    @Test func osrsRoutesEveryEventToItsOwnClip() throws {
        let osrs = SoundPackRegistry.bundled.pack(id: "osrs")
        #expect(osrs.id == "osrs")
        #expect(osrs.name == "OSRS")
        let expected: [NotificationEvent: String] = [
            .opened: "Teleport.wav", .reviewRequested: "SlayerBell.wav", .committed: "HighAlchemy.wav",
            .commented: "WhipSpecial.wav", .changesRequested: "BlockTeleport.wav", .ciFailed: "YouAreDead.wav",
            .mergeReady: "UniqueDrop.wav", .merged: "QuestComplete.wav", .issueOpened: "TownCrierBell.wav"]
        #expect(Set(expected.keys) == Set(NotificationEvent.allCases))
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/SoundPacks/osrs")
        for (event, name) in expected {
            let file = osrs.fileURL(for: event)
            #expect(file.lastPathComponent == name)
            #expect(file.deletingLastPathComponent().lastPathComponent == "osrs")
            #expect(osrs.notificationSoundName(for: event) == "osrs-" + name)
            let clip = try #require(NSSound(contentsOf: folder.appendingPathComponent(name), byReference: false))
            #expect(clip.duration > 0 && clip.duration < 30)
        }
        let bundled = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".wav") }
        #expect(Set(bundled) == Set(osrs.sounds))
    }

    @Test func bundledFilesArePlayableAndShort() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/SoundPacks/peon")
        let pack = SoundPackRegistry.bundled.defaultPack
        #expect(NotificationEvent.allCases.map { pack.fileURL(for: $0).lastPathComponent }
                == ["WorkWork.wav", "JobsDone.wav", "Hmmm.wav", "SomethingNeedDoing.wav", "GetEm.wav", "OkieDokie.wav", "NotThatKindOfOrc.wav", "WhatYouWant.wav", "ReadyToWork.wav"])
        #expect(Set(pack.eventSounds.values).count == NotificationEvent.allCases.count)
        #expect(pack.sounds.contains("ReadyToWork.wav"))
        for filename in pack.sounds {
            let clip = try #require(NSSound(contentsOf: folder.appendingPathComponent(filename), byReference: false))
            #expect(clip.duration > 0 && clip.duration < 30)
        }
    }
}
