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

    static func readyPRs(in candidates: [MergeCandidate], request: ([String]) throws -> Data = GitHub.run) throws -> [MergeCandidate] {
        try candidates.filter { pr in
            guard pr.state == "OPEN", !pr.isDraft, pr.reviewDecision != "REVIEW_REQUIRED",
                  pr.reviewDecision != "CHANGES_REQUESTED" else { return false }
            switch pr.mergeStateStatus {
            case "CLEAN", "HAS_HOOKS": return true
            // Optional checks can leave an otherwise mergeable PR unstable.
            case "UNSTABLE": return try requiredChecksPassed(pr, request: request)
            default: return false
            }
        }
    }

    private static func requiredChecksPassed(_ pr: MergeCandidate, request: ([String]) throws -> Data) throws -> Bool {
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
            guard node.headRefOid == pr.headRefOid, node.state == "OPEN", !node.isDraft,
                  ["CLEAN", "HAS_HOOKS", "UNSTABLE"].contains(node.mergeStateStatus),
                  node.reviewDecision != "CHANGES_REQUESTED", node.reviewDecision != "REVIEW_REQUIRED",
                  let commit = node.commits.nodes.last?.commit, commit.oid == pr.headRefOid,
                  let page = commit.statusCheckRollup?.contexts else { return false }
            guard page.nodes.allSatisfy({ $0.passes }) else { return false }
            if !page.pageInfo.hasNextPage { return true }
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
        let ready: [MergeCandidate]
        let open: [MergeCandidate]
        do { open = try await github.openPRs(account) }
        catch {
            failures.append("Merge readiness and CI: " + error.localizedDescription)
            return true
        }
        guard try await checkFailures(open, state: &state, account: account, started: started) else { return false }
        do { ready = try await github.readyPRs(open) }
        catch {
            failures.append("Merge readiness: " + error.localizedDescription)
            return true
        }
        guard !paused(), !Task.isCancelled else { return false }
        let baseline = state.mergeReady == nil
        var snapshot = state.mergeReady ?? MergeReadyState()
        var playedSound = false
        for pr in ready where snapshot.announcedHeads[pr.id] != pr.headRefOid {
            if !baseline {
                guard !paused(), !Task.isCancelled else { return false }
                let repository = pr.repository.nameWithOwner
                if !playedSound { playedSound = await playSound(.mergeReady, repository) }
                guard !paused(), !Task.isCancelled else { return false }
                await post(Delivery(event: .mergeReady, repository: repository, id: pr.noticeID,
                                    subtitle: "\(repository) #\(pr.number)", body: pr.title, url: pr.url))
                snapshot.recent.insert(ObservedPR(pr: pr, observedAt: started), at: 0)
                snapshot.recent = Array(snapshot.recent.prefix(10))
            }
            snapshot.announcedHeads[pr.id] = pr.headRefOid
            if !baseline {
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
