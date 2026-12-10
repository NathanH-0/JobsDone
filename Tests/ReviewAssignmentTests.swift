import Foundation
@testable import JobsDone
import Testing

struct ReviewAssignmentTests {
    @MainActor @Test func directRequestsBaselineAndReRequestsSurviveRestart() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = StateStore(directory: directory)
        var posts: [Delivery] = []
        func poll(_ id: String, login: String = "alice", fail: Bool = false) async {
            let github = GitHubResponses(login: { login }, merged: { _, _ in [] }, opened: { _, _ in [] },
                                         candidates: { _, _, _ in [] }, commits: { _ in [] }, requestedReviews: { account in
                try GitHub.requestedReviews(login: account) { args in
                    #expect(args.contains("q=is:pr is:open user-review-requested:\(login) sort:created-asc"))
                    if fail { throw MonitorError(message: "Offline") }
                    let reviewers: [[String: Any]] = [
                        ["id": "team", "requestedReviewer": [:]],
                        ["id": id, "requestedReviewer": ["login": "ALICE"]]
                    ]
                    let pr: [String: Any] = ["id": "pr", "title": "Fix", "number": 1, "url": "https://github.com/o/r/pull/1",
                        "repository": ["nameWithOwner": "o/r"], "reviewRequests": ["nodes": reviewers, "pageInfo": ["hasNextPage": false]]]
                    return try JSONSerialization.data(withJSONObject: ["data": ["search": [
                        "issueCount": 1, "nodes": [pr], "pageInfo": ["hasNextPage": false]]]])
                }
            }, issues: { _, _ in [] })
            let session = PollingSession(github: github, store: store, paused: { false }, prepareDelivery: {},
                                         playSound: { _, _ in false }, post: { posts.append($0) })
            await session.run()
            #expect((session.monitorError != nil) == fail)
        }
        await poll("old")
        await poll("old")
        await poll("new", fail: true)
        await poll("new")
        await poll("new")
        await poll("new", login: "bob")
        await poll("newer", login: "bob")
        #expect(posts.map(\.event) == [.reviewRequested])
        #expect(posts.first?.url == "https://github.com/o/r/pull/1")
        #expect(try store.load(login: "alice", now: Date()).reviewAssignments?.recent.first?.request.id == "new")
    }
}
