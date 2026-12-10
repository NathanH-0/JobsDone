import Foundation

struct MergeCandidate: Codable, Equatable {
    let id: String
    let title: String
    let url: String
    let number: Int
    let repository: MergedPR.Repository
    let headRefOid: String
    let state: String
    let isDraft: Bool
    let mergeStateStatus: String
    let reviewDecision: String?

    var commits: HeadCommits?

    var noticeID: String { "ready-" + id + "-" + headRefOid }
}

struct ObservedPR: Codable, Equatable {
    let pr: MergeCandidate
    let observedAt: Date
}

struct MergeReadyState: Codable {
    var announcedHeads: [String: String] = [:]
    var recent: [ObservedPR] = []
}

enum MergeReadiness {
    case ready, blocked, unknown
}

private func mergeGate(state: String, draft: Bool, review: String?, status: String) -> MergeReadiness? {
    guard state == "OPEN", !draft, review != "REVIEW_REQUIRED", review != "CHANGES_REQUESTED" else { return .blocked }
    switch status {
    case "CLEAN", "HAS_HOOKS": return .ready
    case "BEHIND", "BLOCKED", "DIRTY", "DRAFT": return .blocked
    case "UNSTABLE": return nil // Required and optional checks need to be distinguished.
    default: return .unknown
    }
}

extension GitHub {
    static func openPRs(login: String, request: ([String]) throws -> Data = GitHub.run) throws -> [MergeCandidate] {
        let fields = """
        headRefOid state isDraft mergeStateStatus reviewDecision
        commits(last: 1) { nodes { commit { oid statusCheckRollup { contexts(first: 1) {
          checkRunCountsByState { state count } statusContextCountsByState { state count }
        } } } } }
        """
        return try search(query: query.replacingOccurrences(of: "mergedAt", with: fields),
            search: "is:pr is:open author:\(login) sort:created-asc", request: request)
    }

    static func readiness(of pr: MergeCandidate, request: ([String]) throws -> Data = GitHub.run) throws -> MergeReadiness {
        if let gate = mergeGate(state: pr.state, draft: pr.isDraft, review: pr.reviewDecision, status: pr.mergeStateStatus) {
            return gate
        }
        let query = """
        query($id: ID!, $cursor: String) {
          node(id: $id) { ... on PullRequest {
            state isDraft headRefOid mergeStateStatus reviewDecision
            commits(last: 1) { nodes { commit { oid statusCheckRollup {
              contexts(first: 100, after: $cursor) {
                pageInfo { hasNextPage endCursor }
                nodes {
                  ... on CheckRun { required: isRequired(pullRequestId: $id) status conclusion }
                  ... on StatusContext { required: isRequired(pullRequestId: $id) state }
                }
              }
            } } } }
          } }
        }
        """
        var cursor: String?
        var visited = Set<String>()
        repeat {
            var args = ["api", "--hostname", "github.com", "graphql", "-f", "query=\(query)",
                        "-f", "id=\(pr.id)"]
            if let cursor { args += ["-f", "cursor=\(cursor)"] }
            let response = try JSONDecoder().decode(CheckResponse.self, from: request(args))
            guard response.errors == nil, let node = response.data?.node else {
                throw MonitorError(message: "GitHub returned incomplete required checks. Will retry.")
            }
            guard node.headRefOid == pr.headRefOid else { return .unknown }
            if let gate = mergeGate(state: node.state, draft: node.isDraft, review: node.reviewDecision, status: node.mergeStateStatus) {
                return gate
            }
            guard let commit = node.commits.nodes.last?.commit, commit.oid == pr.headRefOid,
                  let page = commit.statusCheckRollup?.contexts else { return .unknown }
            guard page.nodes.allSatisfy({ $0.passes }) else { return .blocked }
            if !page.pageInfo.hasNextPage { return .ready }
            guard let next = page.pageInfo.endCursor, visited.insert(next).inserted else {
                throw MonitorError(message: "GitHub required-check pagination failed. Will retry.")
            }
            cursor = next
        } while true
    }
}

private struct CheckResponse: Decodable {
    let errors: [APIError]?
    let data: Payload?
    struct APIError: Decodable { let message: String }
    struct Payload: Decodable { let node: Node? }
    struct Node: Decodable {
        let headRefOid: String
        let state: String
        let isDraft: Bool
        let mergeStateStatus: String
        let reviewDecision: String?
        let commits: Commits
    }
    struct Commits: Decodable { let nodes: [Entry] }
    struct Entry: Decodable { let commit: Commit }
    struct Commit: Decodable { let oid: String; let statusCheckRollup: Rollup? }
    struct Rollup: Decodable { let contexts: Contexts }
    struct Contexts: Decodable { let pageInfo: PageInfo; let nodes: [Check] }
    struct PageInfo: Decodable { let hasNextPage: Bool; let endCursor: String? }
    struct Check: Decodable {
        let required: Bool
        let status: String?
        let conclusion: String?
        let state: String?

        var passes: Bool {
            !required || state == "SUCCESS" ||
                (status == "COMPLETED" && ["SUCCESS", "NEUTRAL", "SKIPPED"].contains(conclusion))
        }
    }
}

extension PollingSession {
    func checkReady(state: inout AccountState, account: String, started: Date, failures: inout [String]) async throws -> Bool {
        guard !paused(), !Task.isCancelled else { return false }
        let open: [MergeCandidate]
        do { open = try await github.openPRs(account) }
        catch {
            failures.append("Merge readiness and CI: " + error.localizedDescription)
            return true
        }
        guard try await checkFailures(open, state: &state, account: account, started: started) else { return false }
        let baseline = state.mergeReady == nil
        var snapshot = state.mergeReady ?? MergeReadyState()
        let openIDs = Set(open.map(\.id))
        snapshot.announcedHeads = snapshot.announcedHeads.filter { openIDs.contains($0.key) }
        var playedSound = false
        for pr in open {
            guard !paused(), !Task.isCancelled else { return false }
            let readiness: MergeReadiness
            do { readiness = try await github.readiness(pr) }
            catch {
                failures.append("Merge readiness (\(pr.repository.nameWithOwner) #\(pr.number)): " + error.localizedDescription)
                if baseline { snapshot.announcedHeads[pr.id] = pr.headRefOid }
                continue
            }
            guard !paused(), !Task.isCancelled else { return false }
            switch readiness {
            case .unknown: continue
            case .blocked:
                guard snapshot.announcedHeads.removeValue(forKey: pr.id) != nil else { continue }
                state.mergeReady = snapshot
                try store.save(state, login: account)
            case .ready:
                let previous = snapshot.announcedHeads.updateValue(pr.headRefOid, forKey: pr.id)
                guard !baseline, previous != pr.headRefOid else { continue }
                let repository = pr.repository.nameWithOwner
                if !playedSound { playedSound = await playSound(.mergeReady, repository) }
                guard !paused(), !Task.isCancelled else { return false }
                await post(Delivery(event: .mergeReady, repository: repository, id: pr.noticeID,
                                    subtitle: "\(repository) #\(pr.number)", body: pr.title, url: pr.url))
                snapshot.recent.insert(ObservedPR(pr: pr, observedAt: started), at: 0)
                snapshot.recent = Array(snapshot.recent.prefix(10))
                state.mergeReady = snapshot
                try store.save(state, login: account)
                recentReady = snapshot.recent
            }
        }
        state.mergeReady = snapshot
        try store.save(state, login: account)
        return true
    }
}
