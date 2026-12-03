# GitStreak — Project Guide

Native macOS app + WidgetKit extension that shows a user's GitHub contribution grid, streaks, PRs and issues on the desktop.

## Working rules
- **Discuss every change with the maintainer before making it.** Investigate and propose first; edit code only after approval.
- Tackle the issues below **one at a time**, carefully. Verify each fix before moving on.
- The app was built on macOS 27; it must also work on **macOS 14/15** (deployment target is 14.0). Test against older macOS behavior.
- It must also **build with Xcode 16** (Swift 6.0). Xcode 16's compiler is stricter: keep SwiftUI `body` expressions small, and mark constants on SwiftUI views `nonisolated` if tests read them.

## Stack
- Swift 6.0 with strict concurrency, SwiftUI, WidgetKit, Security (Keychain), Sparkle 2.6
- GitHub GraphQL API v4; OAuth device flow (client ID in `OAuthService.swift`) or a personal access token
- XcodeGen (`project.yml` is the source of truth, so don't hand-edit `.xcodeproj`), Make, `create-dmg`
- App icon: `GitStreak/AppIcon.icon` (Icon Composer), used by the app and the widget. Xcode 26+ builds it (Liquid Glass, plus `AppIcon.icns` for macOS 14/15). Xcode 16 can't read `.icon`, so both `Assets.xcassets/AppIcon.appiconset` folders hold a PNG fallback of the same name, which it uses instead (verified on Xcode 16.0 and 16.4). After changing the `.icon`, run `make icons` (Xcode 26+): it regenerates the fallback and `images/app-icon.webp` (README).
- README images (`images/*.webp`) are near-lossless WebP with their Display P3 profile kept: `cwebp -near_lossless 60 -z 9 -metadata icc in.png -o out.webp`. Without `-metadata icc` the colors shift; lossy WebP adds visible color fringes.
- Ad-hoc signed (`CODE_SIGN_IDENTITY="-"`), distributed via GitHub Releases + Sparkle appcast

## Layout
| Path | Purpose |
|---|---|
| `GitStreak/` | App target: Onboarding, Dashboard, Settings, ThemePicker, Sparkle updater. **Not sandboxed.** |
| `GitStreakWidget/` | Widget extension (7 widgets sharing `GitStreakTimelineProvider`). **Sandboxed.** |
| `GitStreakKit/` | Shared framework: `GitHub/` (API client, GraphQL, OAuth, models), `Services/` (ContributionService, StreakCalculator, TokenStorage, KeychainService), `Data/` (CacheManager, SharedContainer, UserPreferences), `DesignSystem/` |
| `GitStreakTests/` | XCTest unit tests (~40) |
| `scripts/` | `publish_release.sh` (build, sign, publish), `package_release.sh` (DMG + Sparkle zip), `update_appcast.py`, `release_notes/`, `make_icon_fallback.swift` |

## Commands
```bash
make generate   # xcodegen generate
make build      # Debug build into ./build
make test       # run unit tests
make run        # install to /Applications, register widget, launch
make check-widget
```
- Release (only on the Mac holding the Sparkle private key, i.e. the maintainer's): bump `MARKETING_VERSION`/`CURRENT_PROJECT_VERSION` in `project.yml`, update the README download link, add `scripts/release_notes/<version>.md` (GitHub release) and `.html` (in-app update notes), merge to `main`, then run `./scripts/publish_release.sh` (try `--dry-run` first). It refuses to run if the local key doesn't match `SUPublicEDKey`: an update signed with another key is rejected by every installed copy.
- If `xcode-select` still points at the Command Line Tools, prefix commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- All tests are safe to run on a developer Mac: during tests the Keychain is in-memory, token defaults use a separate `com.gitstreak.tests` suite, and `SharedContainer.url` points to a temporary folder.

## Data flow
The app fetches GitHub data (in the background every 5 min, `BackgroundController`) → `CacheManager` writes `contribution_cache.json` into `SharedContainer.url` (`~/Library/Application Support/com.gitstreak.shared/`) → the app reloads widget timelines → widgets only read the cache. **The widget never calls GitHub or touches the token.**

## API usage
- Only the app calls GitHub: **one GraphQL request every 5 min** (`GitHubGraphQL.buildQuery`), containing the contributions collection plus 8 `search` counts for PRs and issues. The widget never calls GitHub.
- A 403 with `x-ratelimit-remaining: 0` (or a "rate limit" message) becomes `GitHubAPIError.rateLimited` (`GitHubAPIClient`).

## Token storage
- The token lives in the **login Keychain** only (`KeychainService`, service `com.gitstreak.github`). The data protection Keychain is not an option: without a Team ID it fails with -34018.
- Without a Team ID, macOS ties Keychain access to each build, so **after every update the user sees one "GitStreak wants to access key…" dialog**. A self-signed certificate does not avoid this (tested). This is expected.
- If the user clicks Deny, `TokenStorage.keychainAccessDenied` stops further prompts for the session and the dashboard asks them to save the token again (which replaces the blocked item).
- Plain-text copies from ≤1.1.10 (`group.com.gitstreak` defaults, `.token_auth` file) are migrated into the Keychain and deleted only after the Keychain save succeeds.

## Known issues to tackle (in order)
Items 1–5 shipped in **1.2.0** (PR #31), released with a new Sparkle key, so 1.1.10 users must update manually once.

1. ~~Widgets not working on macOS 15~~ **Done (PR #26).** Cause: no App Group entitlement and no Team ID, so the app and the sandboxed widget used different folders. Fixed with the shared Application Support folder, hidden background mode + launch at login, and a widget that only reads the cache.
2. ~~Token stored in plaintext~~ **Done (branch `fix/token-keychain`).** Keychain saves had been failing silently (-34018). See "Token storage". Reported by a user on GitHub; released in 1.2.0, so reply to them.
3. ~~Excessive API usage~~ **Done** with #1: one fetch by the app every 5 min. See "API usage".
4. ~~Username interpolated into GraphQL search strings~~ **Done:** low risk (the username comes from GitHub itself), so instead of a rewrite, `GitHubGraphQL.isValidUsername` rejects anything but letters, numbers and hyphens before a request is built.
5. ~~PAT link requests the `repo` scope~~ **Decided: keep classic `repo,read:user`** (`OAuthService.createTokenURL`, used by Settings and Onboarding). A fine-grained read-only token was tested and misses organization work (68 vs 120 PRs, 835 vs 1365 contributions); GitHub has no read-only token covering private org repos. The UI explains why `repo` is needed and suggests "No expiration". The OAuth device flow in `OAuthService` is currently unused.
6. Housekeeping:
   - ~~Committed binary `UserPreferences.o`~~ **Done (PR #30):** removed; `*.o` ignored.
   - ~~Version numbers disagree~~ **Done (PR #30):** `MARKETING_VERSION` in `project.yml` is the single source of truth.
   - ~~Hard-coded year fallback~~ **Done (PR #30):** computed from the current year.
   - ~~README docs~~ **Done (PR #30):** background mode, launch at login, Keychain dialog, token scopes.
   - `EntitlementManager` always Pro.
   - Main app unsandboxed; ad-hoc signing.
   - No CI.
   - Little test coverage outside streak logic.
7. Ideas (optional): widget hint when data is stale (e.g. app not running or token denied).

## Commits
- Never add Claude as a co-author (no `Co-Authored-By` line).

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- When graphify-out/graph.json exists, run `graphify query "<question>"` before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. Read raw files only for lines the graph or an earlier read already located. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
