import Foundation

struct HeadCommits: Codable, Equatable {
    let nodes: [Entry]
    struct Entry: Codable, Equatable { let commit: Commit }
    struct Commit: Codable, Equatable { let oid: String; let statusCheckRollup: Rollup? }
    struct Rollup: Codable, Equatable { let contexts: Counts }
    struct Counts: Codable, Equatable {
        let checkRunCountsByState: [Count]?
        let statusContextCountsByState: [Count]?
    }
    struct Count: Codable, Equatable {
        let state: String
        let total: Int
        enum CodingKeys: String, CodingKey { case state, total = "count" }
    }
}

extension MergeCandidate {
    var failingCI: Bool? {
        guard let head = commits?.nodes.last?.commit, head.oid == headRefOid,
              let counts = head.statusCheckRollup?.contexts else { return nil }
        let failures = ["FAILURE", "TIMED_OUT", "STARTUP_FAILURE", "ERROR"]
        let states = (counts.checkRunCountsByState ?? []) + (counts.statusContextCountsByState ?? [])
        if states.contains(where: { $0.total > 0 && failures.contains($0.state) }) { return true }
        guard counts.checkRunCountsByState != nil, counts.statusContextCountsByState != nil else { return nil }
        return false
    }

    var checksURL: String { url + "/checks" }
    var failureID: String { "ci-" + id + "-" + headRefOid }
}

struct CIState: Codable {
    var failingHeads: [String: String] = [:]
    var recent: [ObservedPR] = []
}

extension PollingSession {
    func checkFailures(_ candidates: [MergeCandidate], state: inout AccountState, account: String, started: Date) async throws -> Bool {
        guard !paused(), !Task.isCancelled else { return false }
        let baseline = state.ciFailures == nil
        var snapshot = state.ciFailures ?? CIState()
        let open = candidates.filter { $0.state == "OPEN" }
        let openIDs = Set(open.map(\.id))
        snapshot.failingHeads = snapshot.failingHeads.filter { openIDs.contains($0.key) }
        var playedSound = false
        for pr in open {
            guard let failing = pr.failingCI else { continue }
            guard failing else {
                snapshot.failingHeads.removeValue(forKey: pr.id)
                continue
            }
            guard snapshot.failingHeads.updateValue(pr.headRefOid, forKey: pr.id) != pr.headRefOid, !baseline else { continue }
            guard !paused(), !Task.isCancelled else { return false }
            let repo = pr.repository.nameWithOwner
            if !playedSound { playedSound = await playSound(.ciFailed, repo) }
            guard !paused(), !Task.isCancelled else { return false }
            await post(Delivery(event: .ciFailed, repository: repo, id: pr.failureID,
                                subtitle: "\(repo) #\(pr.number)", body: pr.title, url: pr.checksURL))
            snapshot.recent.insert(ObservedPR(pr: pr, observedAt: started), at: 0)
            snapshot.recent = Array(snapshot.recent.prefix(10))
            state.ciFailures = snapshot
            try store.save(state, login: account)
            recentFailures = snapshot.recent
        }
        state.ciFailures = snapshot
        try store.save(state, login: account)
        return true
    }
}
