import Foundation
@testable import JobsDone
import Testing

struct MergeReadinessTests {
    private func candidate(id: String = "pr", status: String = "CLEAN", head: String = "abc", draft: Bool = false,
                           review: String? = nil, state: String = "OPEN") -> MergeCandidate {
        MergeCandidate(id: id, title: "Feature", url: "https://github.com/o/r/pull/3", number: 3,
                       repository: .init(nameWithOwner: "o/r"), headRefOid: head, state: state,
                       isDraft: draft, mergeStateStatus: status, reviewDecision: review)
    }

    private func searchPage(_ candidates: [MergeCandidate]) throws -> Data {
        let nodes = try JSONSerialization.jsonObject(with: JSONEncoder().encode(candidates))
        return try JSONSerialization.data(withJSONObject: ["data": ["search": ["issueCount": candidates.count,
            "nodes": nodes, "pageInfo": ["hasNextPage": false]]]])
    }

    @Test func authoredOpenSearchHonorsMergeGates() throws {
        let page = try searchPage([candidate(), candidate(status: "HAS_HOOKS"), candidate(status: "BEHIND"),
                                   candidate(status: "BLOCKED"), candidate(status: "UNKNOWN"), candidate(status: "DIRTY"),
                                   candidate(draft: true), candidate(review: "REVIEW_REQUIRED"),
                                   candidate(review: "CHANGES_REQUESTED"), candidate(state: "CLOSED")])
        let open = try GitHub.openPRs(login: "alice") { args in
            #expect(args.contains("q=is:pr is:open author:alice sort:created-asc"))
            return page
        }
        let ready = try open.filter { try GitHub.readiness(of: $0) == .ready }
        #expect(ready.map(\.mergeStateStatus) == ["CLEAN", "HAS_HOOKS"])
    }

    @Test func optionalFailureDoesNotHideRequiredChecksOnLaterPages() throws {
        let page = try searchPage([candidate(status: "UNSTABLE")])
        for (check, passes): ([String: Any], Bool) in [
            (["status": "COMPLETED", "conclusion": "SUCCESS"], true),
            (["status": "IN_PROGRESS"], false), (["status": "COMPLETED", "conclusion": "FAILURE"], false),
            (["state": "PENDING"], false), (["state": "SUCCESS"], true)
        ] {
            let open = try GitHub.openPRs(login: "alice") { _ in page }
            let ready = try GitHub.readiness(of: #require(open.first)) { args in
                #expect(args.contains("id=pr"))
                let last = args.contains("cursor=next")
                var context = last ? check : ["state": "FAILURE"]
                context["required"] = last
                let contexts: [String: Any] = ["pageInfo": ["hasNextPage": !last, "endCursor": "next"], "nodes": [context]]
                let commit: [String: Any] = ["oid": "abc", "statusCheckRollup": ["contexts": contexts]]
                let node: [String: Any] = ["state": "OPEN", "isDraft": false, "mergeStateStatus": "UNSTABLE",
                                          "headRefOid": "abc", "commits": ["nodes": [["commit": commit]]]]
                return try JSONSerialization.data(withJSONObject: ["data": ["node": node]])
            }
            #expect((ready == .ready) == passes)
        }
    }

    @MainActor @Test func ciFailuresTrackCurrentHeadAcrossPollsAndRestarts() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = StateStore(directory: directory)
        let control = ReadyPollControl()
        let github = GitHubResponses(login: { "alice" }, merged: { _, _ in [] }, opened: { _, _ in [] },
                                     candidates: { _, _, _ in [] }, commits: { _ in [] },
                                     openPRs: { _ in control.ready }, issues: { _, _ in [] })
        func poll(_ state: String, head: String = "abc", checked: String? = nil, legacy: Bool = false) async throws {
            var pr = candidate(status: "BLOCKED", head: head)
            let counts: [HeadCommits.Count] = [.init(state: state, total: 1), .init(state: "FAILURE", total: 0)]
            let contexts = HeadCommits.Counts(checkRunCountsByState: legacy ? [] : counts, statusContextCountsByState: legacy ? counts : [])
            pr.commits = .init(nodes: [.init(commit: .init(oid: checked ?? head, statusCheckRollup: .init(contexts: contexts)))])
            let data = try searchPage([pr])
            control.ready = try GitHub.openPRs(login: "alice") { args in
                #expect(args.contains("q=is:pr is:open author:alice sort:created-asc"))
                #expect(args.contains { $0.contains("checkRunCountsByState") && $0.contains("statusContextCountsByState") })
                return data
            }
            let session = PollingSession(github: github, store: store, paused: { false }, prepareDelivery: {},
                                         playSound: { _, _ in false }, post: { control.posts.append($0) })
            await session.run()
            #expect(session.monitorError == nil)
        }
        try await poll("FAILURE")
        try await poll("FAILURE")
        try await poll("CANCELLED")
        try await poll("FAILURE", checked: "old")
        try await poll("PENDING")
        #expect(control.posts.isEmpty)
        try await poll("TIMED_OUT")
        try await poll("FAILURE")
        try await poll("SUCCESS")
        try await poll("ERROR", legacy: true)
        try await poll("FAILURE", head: "next")
        #expect(control.posts.map(\.event) == [.ciFailed, .ciFailed, .ciFailed])
        #expect(control.posts.last?.url == candidate().url + "/checks")
        #expect(try store.load(login: "alice", now: Date()).ciFailures?.recent.count == 3)
    }

    @MainActor @Test func readinessTransitionsSurviveLookupFailuresAndRestarts() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = StateStore(directory: directory)
        let control = ReadyPollControl()
        let github = GitHubResponses(login: { "alice" }, merged: { _, _ in [] }, opened: { _, _ in [] },
                                     candidates: { _, _, _ in [] }, commits: { _ in [] },
                                     openPRs: { _ in control.ready }, readiness: { pr in
            try GitHub.readiness(of: pr) { _ in throw MonitorError(message: "Lookup failed") }
        }, issues: { _, _ in [] })
        func poll(_ prs: [MergeCandidate]) async -> String? {
            control.ready = prs
            let session = PollingSession(github: github, store: store, paused: { false }, prepareDelivery: {},
                                         playSound: { _, _ in false }, post: { control.posts.append($0) })
            await session.run()
            return session.monitorError
        }
        let first = candidate()
        let second = candidate(id: "other")
        #expect(await poll([first]) == nil)
        #expect(await poll([candidate(status: "UNSTABLE"), second]) != nil)
        #expect(control.posts.map(\.id) == [second.noticeID])
        #expect(await poll([candidate(status: "UNKNOWN"), second]) == nil)
        #expect(await poll([first, second]) == nil)
        #expect(control.posts.map(\.id) == [second.noticeID])
        #expect(await poll([candidate(review: "CHANGES_REQUESTED"), second]) == nil)
        #expect(await poll([candidate(status: "UNSTABLE"), second]) != nil)
        #expect(await poll([first, second]) == nil)
        #expect(await poll([first, second]) == nil)
        #expect(control.posts.map(\.id) == [second.noticeID, first.noticeID])
    }

    @MainActor @Test func pollingBaselinesRetriesAndPersistsReadyHeads() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = StateStore(directory: directory)
        let control = ReadyPollControl()
        let github = GitHubResponses(login: { "alice" }, merged: { _, _ in [] }, opened: { _, _ in [] },
                                     candidates: { _, _, _ in [] }, commits: { _ in [] }, openPRs: { _ in
            if control.failed { throw MonitorError(message: "Retry") }
            return control.ready
        }, issues: { _, _ in [] })
        func session() -> PollingSession {
            PollingSession(github: github, store: store, paused: { false }, prepareDelivery: {},
                           playSound: { _, _ in false }, post: { control.posts.append($0) })
        }
        control.ready = [candidate()]
        await session().run()
        #expect(control.posts.isEmpty)
        control.ready = [candidate(head: "def")]
        control.failed = true
        let failed = session()
        await failed.run()
        #expect(failed.monitorError?.contains("Merge readiness") == true)
        control.failed = false
        await session().run()
        await session().run()
        #expect(control.posts.map(\.id) == ["ready-pr-def"])
        #expect(control.posts.first?.event == .mergeReady)
        #expect(control.posts.first?.url == candidate().url)
        #expect(try store.load(login: "alice", now: Date()).mergeReady?.recent.first?.pr.headRefOid == "def")
    }
}

@MainActor
private final class ReadyPollControl {
    var ready: [MergeCandidate] = []
    var failed = false
    var posts: [Delivery] = []
}
