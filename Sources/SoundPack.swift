import Foundation

/// Packs bundle named sounds and select a default sound for each event.
final class SoundPack: Identifiable, Sendable {
    let id: String
    let name: String
    let directory: URL

    let sounds: [String]
    let eventSounds: [NotificationEvent: String]

    private let fallback: SoundPack?

    init(id: String, name: String, directory: URL, sounds: [String], eventSounds: [NotificationEvent: String], fallback: SoundPack? = nil) {
        precondition(!sounds.isEmpty && Set(sounds).count == sounds.count, "Sound filenames must be unique")
        precondition(sounds.allSatisfy { $0.range(of: "^[A-Za-z0-9_-]+\\.wav$", options: .regularExpression) != nil },
                     "Sounds must use filename-safe WAV names")
        precondition(NotificationEvent.allCases.allSatisfy { eventSounds[$0].map(sounds.contains) ?? (fallback != nil) },
                     "Every event must select a sound in the pack")
        self.id = id
        self.name = name
        self.directory = directory
        self.sounds = sounds
        self.fallback = fallback
        self.eventSounds = eventSounds
    }

    func fileURL(for event: NotificationEvent) -> URL {
        if let filename = eventSounds[event] { return directory.appendingPathComponent(filename) }
        return fallback!.fileURL(for: event)
    }

    // macOS notification sounds use unique filenames at the bundle resource root.
    func notificationSoundName(for event: NotificationEvent) -> String {
        if let filename = eventSounds[event] { return "\(id)-\(filename)" }
        return fallback!.notificationSoundName(for: event)
    }
}

struct SoundPackRegistry {
    let packs: [SoundPack]
    let defaultPack: SoundPack

    init(packs: [SoundPack], defaultID: String) {
        precondition(!packs.isEmpty && Set(packs.map(\.id)).count == packs.count, "Sound pack IDs must be unique")
        precondition(packs.allSatisfy { $0.id.range(of: "^[a-z0-9-]+$", options: .regularExpression) != nil }, "Sound pack IDs must be filename-safe")
        guard let defaultPack = packs.first(where: { $0.id == defaultID }) else {
            preconditionFailure("The default sound pack must be registered")
        }
        self.packs = packs
        self.defaultPack = defaultPack
    }

    func pack(id: String?) -> SoundPack {
        packs.first { $0.id == id } ?? defaultPack
    }

    static let bundled: SoundPackRegistry = {
        let peon = SoundPack(id: "peon", name: "Peon", directory: Bundle.main.bundleURL
            .appendingPathComponent("Contents/Resources/SoundPacks/peon", isDirectory: true),
                  sounds: ["WorkWork.wav", "JobsDone.wav", "Hmmm.wav", "SomethingNeedDoing.wav", "GetEm.wav", "OkieDokie.wav", "ReadyToWork.wav",
                           "NotThatKindOfOrc.wav", "WhatYouWant.wav"],
                  eventSounds: [.opened: "WorkWork.wav", .merged: "JobsDone.wav",
                                .committed: "Hmmm.wav", .issueOpened: "SomethingNeedDoing.wav", .commented: "GetEm.wav", .mergeReady: "OkieDokie.wav",
                                .ciFailed: "NotThatKindOfOrc.wav", .changesRequested: "WhatYouWant.wav", .reviewRequested: "ReadyToWork.wav"])
        let stronghold = SoundPack(id: "stronghold", name: "Stronghold", directory: Bundle.main.bundleURL
            .appendingPathComponent("Contents/Resources/SoundPacks/stronghold", isDirectory: true),
            sounds: ["GreetingsSire.wav", "WoodNeeded.wav", "BuildingsAreOnFire.wav", "GreatestLord.wav",
                     "Excellent.wav", "FeelThePower.wav", "ItsARout.wav", "ConstructingSiegeEquipment.wav", "OnceMoreUntoTheBreach.wav"],
            eventSounds: [.opened: "GreetingsSire.wav", .changesRequested: "WoodNeeded.wav",
                          .ciFailed: "BuildingsAreOnFire.wav", .merged: "GreatestLord.wav",
                          .mergeReady: "Excellent.wav", .committed: "ItsARout.wav",
                          .commented: "ConstructingSiegeEquipment.wav", .issueOpened: "OnceMoreUntoTheBreach.wav",
                          .reviewRequested: "FeelThePower.wav"])
        let osrs = SoundPack(id: "osrs", name: "OSRS", directory: Bundle.main.bundleURL
            .appendingPathComponent("Contents/Resources/SoundPacks/osrs", isDirectory: true),
            sounds: ["Teleport.wav", "SlayerBell.wav", "HighAlchemy.wav", "WhipSpecial.wav", "BlockTeleport.wav",
                     "YouAreDead.wav", "UniqueDrop.wav", "QuestComplete.wav", "TownCrierBell.wav"],
            eventSounds: [.opened: "Teleport.wav", .reviewRequested: "SlayerBell.wav",
                          .committed: "HighAlchemy.wav", .commented: "WhipSpecial.wav",
                          .changesRequested: "BlockTeleport.wav", .ciFailed: "YouAreDead.wav",
                          .mergeReady: "UniqueDrop.wav", .merged: "QuestComplete.wav",
                          .issueOpened: "TownCrierBell.wav"])
        return SoundPackRegistry(packs: [peon, stronghold, osrs], defaultID: peon.id)
    }()
}
