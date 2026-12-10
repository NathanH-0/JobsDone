import Foundation

struct RequestedReview: Codable, Equatable {
    let id: String
    let title: String
    let number: Int
    let url: String
    let repository: MergedPR.Repository
}

struct ReviewAssignment: Codable, Equatable {
    let request: RequestedReview
    let observedAt: Date
}

struct ReviewAssignmentState: Codable {
    var active: Set<String> = []
    var recent: [ReviewAssignment] = []
}

extension GitHub {
    static func requestedReviews(login: String, request: ([String]) throws -> Data = GitHub.run) throws -> [RequestedReview] {
        // The search qualifier selects individual reviewers, including requests on other authors' PRs.
        let fields = "reviewRequests(first: 100) { \(reviewFields) }"
        let prs: [ReviewSearchPR] = try search(query: query.replacingOccurrences(of: "mergedAt", with: fields),
            search: "is:pr is:open user-review-requested:\(login) sort:created-asc", request: request)
        return try prs.compactMap { pr in
            var page = pr.reviewRequests
            var visited = Set<String>()
            while true {
                if let match = page.nodes.first(where: { $0.requestedReviewer?.login?.caseInsensitiveCompare(login) == .orderedSame }) {
                    return RequestedReview(id: match.id, title: pr.title, number: pr.number, url: pr.url, repository: pr.repository)
                }
                guard page.pageInfo.hasNextPage else { return nil }
                guard let cursor = page.pageInfo.endCursor, visited.insert(cursor).inserted else {
                    throw MonitorError(message: "Incomplete review request list. Will retry.")
                }
                let query = """
                query($id: ID!, $cursor: String!) { node(id: $id) { ... on PullRequest {
                  reviewRequests(first: 100, after: $cursor) { \(reviewFields) }
                } } }
                """
                let data = try request(["api", "--hostname", "github.com", "graphql", "-f", "query=\(query)",
                                        "-f", "id=\(pr.id)", "-f", "cursor=\(cursor)"])
                let response = try JSONDecoder().decode(ReviewPageResponse.self, from: data)
                guard response.errors == nil, let next = response.data?.node?.reviewRequests else {
                    throw MonitorError(message: "Incomplete review request list. Will retry.")
                }
                page = next
            }
        }
    }
    private static let reviewFields = "pageInfo { hasNextPage endCursor } nodes { id requestedReviewer { ... on User { login } } }"
}

private struct ReviewPageResponse: Decodable {
    let errors: [APIError]?
    let data: Payload?
    struct APIError: Decodable { let message: String }
    struct Payload: Decodable { let node: Node? }
    struct Node: Decodable { let reviewRequests: ReviewSearchPR.Requests }
}

private struct ReviewSearchPR: Decodable {
    let id: String
    let title: String
    let number: Int
    let url: String
    let repository: MergedPR.Repository
    let reviewRequests: Requests
    struct Requests: Decodable { let pageInfo: PageInfo; let nodes: [Entry] }
    struct PageInfo: Decodable { let hasNextPage: Bool; let endCursor: String? }
    struct Entry: Decodable { let id: String; let requestedReviewer: Reviewer? }
    struct Reviewer: Decodable { let login: String? }
}

extension PollingSession {
    func checkRequestedReviews(state: inout AccountState, account: String, started: Date, failures: inout [String]) async throws -> Bool {
        let requests: [RequestedReview]
        do { requests = try await github.requestedReviews(account) }
        catch {
            failures.append("Review requests: " + error.localizedDescription)
            return true
        }
        guard !paused(), !Task.isCancelled else { return false }
        let current = Set(requests.map(\.id))
        var snapshot = state.reviewAssignments ?? ReviewAssignmentState(active: current)
        snapshot.active.formIntersection(current)
        var played = false
        for request in requests where snapshot.active.insert(request.id).inserted {
            guard !paused(), !Task.isCancelled else { return false }
            let repo = request.repository.nameWithOwner
            if !played { played = await playSound(.reviewRequested, repo) }
            guard !paused(), !Task.isCancelled else { return false }
            await post(Delivery(event: .reviewRequested, repository: repo, id: "review-request-" + request.id,
                                subtitle: "\(repo) #\(request.number)", body: request.title, url: request.url))
            snapshot.recent.insert(ReviewAssignment(request: request, observedAt: started), at: 0)
            snapshot.recent = Array(snapshot.recent.prefix(10))
            recentAssignments = snapshot.recent
            state.reviewAssignments = snapshot
            try store.save(state, login: account)
        }
        state.reviewAssignments = snapshot
        try store.save(state, login: account)
        return true
    }
}
