import AppKit

/// The kinds of GitHub events saved in menu history, in the order the app announces them.
enum ActivityKind: CaseIterable {
    case opened, merged, issue, commit, comment, mergeReady, ciFailed, changesRequested, reviewRequested

    var label: String {
        switch self {
        case .opened: return "Opened"
        case .merged: return "Merged"
        case .issue: return "New issue"
        case .commit: return "Commit"
        case .mergeReady: return "Ready to merge"
        case .ciFailed: return "CI failed"
        case .reviewRequested: return "Review requested"
        case .changesRequested: return "Changes requested"
        case .comment: return "Comment"
        }
    }

    var sectionTitle: String {
        switch self {
        case .opened: return "Opened PRs"
        case .merged: return "Merged PRs"
        case .issue: return "New Issues"
        case .commit: return "Commits by Others"
        case .mergeReady: return "Ready to Merge"
        case .ciFailed: return "CI Failures"
        case .reviewRequested: return "Your Review Requests"
        case .changesRequested: return "Changes Requested"
        case .comment: return "Comments by Others"
        }
    }

    var event: NotificationEvent {
        switch self {
        case .opened: return .opened
        case .merged: return .merged
        case .issue: return .issueOpened
        case .commit: return .committed
        case .mergeReady: return .mergeReady
        case .ciFailed: return .ciFailed
        case .reviewRequested: return .reviewRequested
        case .changesRequested: return .changesRequested
        case .comment: return .commented
        }
    }

    var testLabel: String {
        switch self {
        case .opened: return "Opened PR"
        case .merged: return "Merged PR"
        case .issue: return "New Issue"
        case .commit: return "Commit by Others"
        case .mergeReady: return "PR Ready to Merge"
        case .ciFailed: return "CI Failed"
        case .reviewRequested: return "Your Review Requested"
        case .changesRequested: return "Changes Requested"
        case .comment: return "Comment by Others"
        }
    }

    /// Spoken type for VoiceOver, which reads the row instead of seeing the icon color.
    var spokenLabel: String {
        switch self {
        case .opened: return "Opened pull request"
        case .merged: return "Merged pull request"
        case .issue: return "New issue"
        case .commit: return "Commit"
        case .mergeReady: return "Ready to merge"
        case .ciFailed: return "CI failed"
        case .reviewRequested: return "Your review requested"
        case .changesRequested: return "Changes requested"
        case .comment: return "Comment"
        }
    }

    var symbol: String {
        switch self {
        case .opened: return "arrow.triangle.pull"
        case .merged: return "arrow.triangle.merge"
        case .issue: return "smallcircle.filled.circle"
        case .commit: return "chevron.left.forwardslash.chevron.right"
        case .mergeReady: return "checkmark.circle"
        case .ciFailed: return "xmark.circle"
        case .reviewRequested: return "person.crop.circle.badge.checkmark"
        case .changesRequested: return "pencil.circle"
        case .comment: return "text.bubble"
        }
    }

    var tint: NSColor {
        switch self {
        case .opened: return .systemGreen
        case .merged: return .systemPurple
        case .issue: return .systemOrange
        case .commit: return .systemTeal
        case .mergeReady: return .systemGreen
        case .ciFailed: return .systemRed
        case .reviewRequested: return .systemIndigo
        case .changesRequested: return .systemOrange
        case .comment: return .systemBlue
        }
    }
}

struct ActivityEntry: Equatable {
    let kind: ActivityKind
    let id: String
    let title: String
    let actor: String?
    let repository: String
    let number: Int
    let url: String
    let date: Date

    var reference: String { "\(repository) #\(number)" }
}

/// Saved per-account event history shown in the menu.
struct ActivityHistory: Equatable {
    var opened: [OpenedPR] = []
    var merged: [MergedPR] = []
    var issues: [OpenedIssue] = []
    var commits: [CommitNotice] = []
    var assignments: [ReviewAssignment] = []
    var ready: [ObservedPR] = []
    var failures: [ObservedPR] = []
    var requests: [CommentNotice] = []
    var comments: [CommentNotice] = []

    var isEmpty: Bool { ActivityKind.allCases.allSatisfy { entries($0).isEmpty } }

    func entries(_ kind: ActivityKind) -> [ActivityEntry] {
        switch kind {
        case .opened:
            return opened.map { ActivityEntry(kind: kind, id: $0.id, title: $0.title, actor: nil,
                                              repository: $0.repository.nameWithOwner, number: $0.number, url: $0.url, date: $0.createdAt) }
        case .merged:
            return merged.map { ActivityEntry(kind: kind, id: $0.id, title: $0.title, actor: nil,
                                              repository: $0.repository.nameWithOwner, number: $0.number, url: $0.url, date: $0.mergedAt) }
        case .issue:
            return issues.map { ActivityEntry(kind: kind, id: $0.id, title: $0.title, actor: nil,
                                              repository: $0.repository.nameWithOwner, number: $0.number, url: $0.url, date: $0.createdAt) }
        case .commit:
            return commits.map { ActivityEntry(kind: kind, id: $0.id, title: $0.commit.messageHeadline,
                                               actor: $0.commit.author.user?.login ?? "unknown author",
                                               repository: $0.pr.repository.nameWithOwner, number: $0.pr.number, url: $0.pr.url,
                                               date: $0.commit.committedDate) }
        case .reviewRequested:
            return assignments.map { ActivityEntry(kind: kind, id: $0.request.id, title: $0.request.title, actor: nil,
                                                   repository: $0.request.repository.nameWithOwner, number: $0.request.number,
                                                   url: $0.request.url, date: $0.observedAt) }
        case .mergeReady:
            return ready.map { ActivityEntry(kind: kind, id: $0.pr.noticeID, title: $0.pr.title, actor: nil,
                                             repository: $0.pr.repository.nameWithOwner, number: $0.pr.number,
                                             url: $0.pr.url, date: $0.observedAt) }
        case .ciFailed:
            return failures.map { ActivityEntry(kind: kind, id: $0.pr.failureID, title: $0.pr.title, actor: nil,
                                                repository: $0.pr.repository.nameWithOwner, number: $0.pr.number,
                                                url: $0.pr.checksURL, date: $0.observedAt) }
        case .comment, .changesRequested:
            let notices = kind == .comment ? comments : requests
            return notices.map { ActivityEntry(kind: kind, id: $0.id, title: $0.summary, actor: $0.author,
                                                repository: $0.pr.repository.nameWithOwner, number: $0.pr.number, url: $0.url,
                                                date: $0.createdAt) }
        }
    }

    /// Every saved event, newest first. Ties keep announcement order.
    var timeline: [ActivityEntry] {
        ActivityKind.allCases.flatMap(entries).enumerated()
            .sorted { $0.element.date != $1.element.date ? $0.element.date > $1.element.date : $0.offset < $1.offset }
            .map(\.element)
    }
}

enum ActivityFormat {
    /// Compact age such as “now”, “5m”, “3h”, “2d”, or a short date after a week.
    static func age(of date: Date, now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        switch seconds {
        case ..<60: return "now"
        case ..<3600: return "\(Int(seconds / 60))m"
        case ..<86400: return "\(Int(seconds / 3600))h"
        case ..<604_800: return "\(Int(seconds / 86400))d"
        default:
            let formatter = DateFormatter()
            formatter.setLocalizedDateFormatFromTemplate("MMMd")
            return formatter.string(from: date)
        }
    }

    /// Spoken age for VoiceOver, such as “12 minutes ago”.
    static func spokenAge(of date: Date, now: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: min(date, now), relativeTo: now)
    }

    static func interval(_ seconds: TimeInterval) -> String {
        seconds < 60 ? "\(Int(seconds)) sec" : "\(Int(seconds / 60)) min"
    }

    /// Single-line text for the menu; comments and commit messages can contain line breaks.
    static func singleLine(_ value: String) -> String {
        value.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// “Commit by @octocat · owner/repo #12”. Category lists omit the kind they already name.
    /// With `compact`, long actors and repositories shorten so the number and age stay visible.
    static func context(for entry: ActivityEntry, includeKind: Bool = true, compact: Bool = false) -> String {
        let actor = entry.actor.map { compact ? MenuCopy.truncated($0, limit: 16) : $0 }
        let action: String? = switch (actor, includeKind) {
        case let (actor?, true): "\(entry.kind.label) by @\(actor)"
        case let (actor?, false): "@\(actor)"
        case (nil, true): entry.kind.label
        case (nil, false): nil
        }
        let repository = compact ? MenuCopy.truncated(entry.repository, limit: 28) : entry.repository
        return [action, "\(repository) #\(entry.number)"].compactMap { $0 }.joined(separator: " · ")
    }

    static func detail(for entry: ActivityEntry, now: Date, includeKind: Bool = true) -> String {
        "\(context(for: entry, includeKind: includeKind, compact: true)) · \(age(of: entry.date, now: now))"
    }
}

@MainActor
enum MenuStyle {
    static let titleLimit = 48
    /// Every menu icon is centered on this canvas. AppKit sizes the icon column from the widest image,
    /// so a fixed canvas keeps text in one column whichever events are listed. The commit glyph is the widest.
    static let iconCanvas = NSSize(width: 19, height: 15)
    static let iconPointSize: CGFloat = 11

    static func fixed(_ image: NSImage?) -> NSImage? {
        guard let image else { return nil }
        let canvas = NSImage(size: iconCanvas, flipped: false) { rect in
            let origin = NSPoint(x: rect.midX - image.size.width / 2, y: rect.midY - image.size.height / 2)
            image.draw(in: NSRect(origin: NSPoint(x: origin.x.rounded(), y: origin.y.rounded()), size: image.size))
            return true
        }
        canvas.isTemplate = image.isTemplate
        canvas.accessibilityDescription = image.accessibilityDescription
        return canvas
    }

    /// Row icons sit on the shared canvas; larger header icons (size above the row size) are returned as is.
    static func symbol(_ name: String, tint: NSColor, description: String, size: CGFloat = iconPointSize) -> NSImage? {
        let base = NSImage(systemSymbolName: name, accessibilityDescription: description)
        // Two palette colors keep the glyph inside filled circles (check, pause) legible.
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: name.hasSuffix(".fill") ? [.white, tint] : [tint]))
        let image = base?.withSymbolConfiguration(configuration)
        return size > iconPointSize ? image : fixed(image)
    }

    /// The system’s multicolor warning triangle, matching macOS alerts in both appearances.
    static func warning(size: CGFloat = iconPointSize) -> NSImage? {
        let image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Needs attention")?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
                .applying(.preferringMulticolor()))
        return size > iconPointSize ? image : fixed(image)
    }

    /// Monochrome control icon, so every top-level row shares one icon column and one text column.
    static func control(_ name: String, _ description: String) -> NSImage? {
        fixed(NSImage(systemSymbolName: name, accessibilityDescription: description)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: iconPointSize, weight: .regular)))
    }

    /// Two lines: a primary title over smaller secondary context.
    static func twoLine(_ primary: String, _ secondary: String) -> NSAttributedString {
        let text = NSMutableAttributedString(string: primary, attributes: [
            .font: NSFont.menuFont(ofSize: 13),
            .foregroundColor: NSColor.labelColor
        ])
        let paragraph = NSMutableParagraphStyle()
        paragraph.paragraphSpacingBefore = 1
        text.append(NSAttributedString(string: "\n" + secondary, attributes: [
            .font: NSFont.menuFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph
        ]))
        return text
    }

    static func activityItem(_ entry: ActivityEntry, now: Date, includeKind: Bool = true,
                             target: AnyObject, action: Selector) -> NSMenuItem {
        let title = ActivityFormat.singleLine(entry.title)
        let detail = ActivityFormat.detail(for: entry, now: now, includeKind: includeKind)
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = target
        item.attributedTitle = twoLine(MenuCopy.truncated(title, limit: titleLimit), detail)
        item.image = symbol(entry.kind.symbol, tint: entry.kind.tint, description: entry.kind.label)
        item.representedObject = entry.url
        let when = DateFormatter.localizedString(from: entry.date, dateStyle: .medium, timeStyle: .short)
        item.toolTip = "\(title)\n\(ActivityFormat.context(for: entry)) · \(when)"
        let actor = entry.actor.map { " by \($0)" } ?? ""
        item.setAccessibilityLabel("\(entry.kind.spokenLabel)\(actor): \(title). \(entry.repository) number \(entry.number), "
                                   + ActivityFormat.spokenAge(of: entry.date, now: now))
        return item
    }

    static func sectionHeader(_ title: String) -> NSMenuItem {
        if #available(macOS 14.0, *) { return NSMenuItem.sectionHeader(title: title) }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.attributedTitle = NSAttributedString(string: title, attributes: [
            .font: NSFont.menuFont(ofSize: 11).bold, .foregroundColor: NSColor.secondaryLabelColor
        ])
        item.isEnabled = false
        return item
    }

    static func setCount(_ count: Int, on item: NSMenuItem, title: String) {
        if #available(macOS 14.0, *) {
            item.title = title
            item.badge = count > 0 ? NSMenuItemBadge(count: count) : nil
        } else {
            item.title = count > 0 ? "\(title) (\(count))" : title
        }
    }
}

/// Non-interactive status header. A view keeps full-contrast text that a disabled menu item would dim.
@MainActor
final class MenuStatusView: NSView {
    private let icon = NSImageView()
    private let headline = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")
    private var iconCenter: NSLayoutConstraint!
    private var textLeading: NSLayoutConstraint!
    /// Native row text starts 30pt plus the icon canvas from the menu edge, or 8pt less when no row
    /// shows a checkmark. Icons are centered 7.5pt before the text. The header follows both.
    private var inset: CGFloat { (hasStateColumn ? 30 : 22) + MenuStyle.iconCanvas.width }
    private var iconOffset: CGFloat { inset - 7.5 - MenuStyle.iconCanvas.width / 2 }
    var hasStateColumn = true {
        didSet {
            iconCenter.constant = iconOffset
            textLeading.constant = inset
        }
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 300, height: 44))
        autoresizingMask = .width
        headline.font = .menuFont(ofSize: 13).bold
        headline.textColor = .labelColor
        detail.font = .menuFont(ofSize: 11)
        detail.textColor = .secondaryLabelColor
        let text = NSStackView(views: [headline, detail])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1
        for view in [icon, text] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        iconCenter = icon.centerXAnchor.constraint(equalTo: leadingAnchor, constant: iconOffset)
        textLeading = text.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset)
        NSLayoutConstraint.activate([
            iconCenter,
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            textLeading,
            text.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            text.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        // The header's own label already says the state; the symbol name would only add noise.
        icon.setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(headline: String, detail: String, image: NSImage?) {
        self.headline.stringValue = headline
        self.detail.stringValue = detail
        icon.image = image
        setAccessibilityLabel("\(headline). \(detail)")
        let width = max(self.headline.intrinsicContentSize.width, self.detail.intrinsicContentSize.width) + inset + 14
        setFrameSize(NSSize(width: max(240, width), height: 44))
    }
}

private extension NSFont {
    var bold: NSFont { NSFontManager.shared.convert(self, toHaveTrait: .boldFontMask) }
}
