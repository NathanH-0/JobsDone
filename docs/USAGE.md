# Using Job’s Done

## PR and issue alerts

JobsDone checks PRs authored by your active `github.com` account while your Mac
is awake. It also watches issues opened by anyone in repositories owned by
that account; organization and collaborator repositories are excluded. In **Settings…**, choose **GitHub polling interval** from 30 seconds
to 15 minutes (default: 60 seconds). Changes apply immediately. GitHub CLI handles sign-in; there is no token to paste
into the app.

New PRs include drafts. Existing PRs stay quiet when monitoring first starts;
after that, missed events catch up when the app runs again. Event links
remain in the menu after a notification disappears.

**PR ready to merge** alerts you when GitHub allows an open, non-draft PR to merge and its required CI checks are satisfied. PRs already ready on the first check stay quiet. A new head commit can trigger another alert when it qualifies. The same commit can alert again if JobsDone observes a blocking change, such as a request for changes, and the PR later becomes ready. Click the notification to open the PR.

**CI failed on your PR** opens the PR’s checks when a check or commit status fails on its current head, including optional checks. Existing failures stay quiet on the first poll. Another failing commit, or a new failure after an observed recovery, can alert again.

**Your review requested** alerts when someone requests your review directly on an open PR. Click to open the PR. Existing requests stay quiet on the first successful check for each account. A new request for another review can alert again. Team-only requests are excluded.

**Changes requested on your PR** opens the submitted review and names the reviewer. Each request gets one alert, including reviews with an empty summary. Both alerts have separate switches in Settings.

## Recent Activity

The Peon menu lists the five newest events under **Recent Activity**, newest
first, with the repository, number, and age. When there are more, **All
Activity** groups every saved event into Ready to Merge, Opened PRs, Merged PRs, New Issues,
Commits by Others, and Comments by Others. Each group keeps the last 10 events.
Use **Test Notifications** to preview each alert.

Other people’s commits on your PRs play “Hmmm?”. Attribution uses the linked
GitHub commit author, including bots. Your own commits and commits without a
linked author stay quiet. PRs changed and closed between checks are included.
Existing open PRs are silently baselined when upgrading to commit alerts.
Saved commit IDs prevent repeats across restart and force-push.

Other people’s comments on your PRs play “Get ’em!”. This includes conversation
comments, inline review comments, and review messages. Your own comments stay
quiet. Comment rows in **Recent Activity** link directly to each comment. Existing
comments stay silent on first launch or upgrade; saved IDs prevent repeats.

New issues play “Something need doing?” and appear in **Recent Activity**.
Existing issues stay silent on first launch or upgrade. Issues closed between
checks are included. Saved issue IDs prevent repeat alerts after restart.

In **Settings… → Sound pack**, choose **Stronghold** to hear the Scribe’s “Greetings, sire” when you open a PR and “Wood needed” when a reviewer requests changes. When CI fails, the Scribe warns that buildings are on fire. When your PR merges, you hear “You are the greatest lord.” “Excellent” signals merge readiness. New comments play “Constructing siege equipment,” commits by other authors play “It’s a rout,” and new issues play “Once more unto the breach.”

Choose **OSRS** for Old School RuneScape sound effects: a teleport when you open a PR, the Slayer bell when your review is requested, High Level Alchemy for commits by other authors, an Abyssal whip special attack for comments, a blocked teleport for requested changes, “You Are Dead!” when CI fails, the unique drop chime when a PR is ready to merge, Quest Complete when it merges, and the Town Crier’s bell for new issues.

## Choose a notification style

Open **Settings…** and choose **Notification style**:

- **Peon Toast** (default): app-owned toast with an Open Pull Request or Open Issue button.
  It may appear during Focus and saves a quiet copy in Notification Center.
- **macOS Notification**: system banners and scheduled sounds that follow Focus.

Peon toasts respect notification permission, banner settings, and
**Show Previews: Never**. Notification Center may show a generic app icon;
the Peon portrait is also attached as a thumbnail.

In **Settings…**, choose **Notification duration** from 5 to 60 seconds
(default: 8 seconds). The duration applies to new Peon toasts, including tests.
macOS controls native notification duration. Hovering pauses the toast stack.
Up to three appear at once; an overflow count points to more updates in the
histories. Toasts do not expire while VoiceOver or Switch Control is active.

## Filters, pause, and mute

Open **Settings…** with **Command-comma**. Changes save immediately and apply
to all GitHub accounts on this Mac. Choose alerts for opened, merge-ready, and merged PRs,
commits and comments by others, and issues opened in your repositories.

To ignore a repository, enter its exact **owner/repository** and press Return.
Names are case-insensitive. URLs and wildcards are not accepted. Use Remove
to restore alerts.

Filtered events stay in account-specific Recent history and will not notify
later. Paused events catch up when you resume. Manual notification tests bypass
pause, alert filters, and ignored repositories; mute and macOS permission still
apply. Pause and **Open at Login** are in the Peon menu.

## Keyboard access

In Help, **Command-C** copies selected text, **Command-A** selects all, and
**Command-W** closes the window. **Command-Shift-M** opens the Peon menu from
Help. Use arrow keys and Return to open links under **Recent Activity** or
**All Activity**.

For sign-in or notification problems, see [Help](../SUPPORT.md).
