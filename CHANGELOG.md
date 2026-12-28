# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

<!-- Gene - Dec, 28, 2026: add v2.0.0 changelog entry -->
## [2.0.0] - 2026-12-28

### Added
- **Pure-std Rust v2 Engine (`engine_v2`)**: Added streaming SHA-256 and FNV-1a 64-bit post-transfer verification, 5 conflict policies (Skip, Overwrite, Keep Newer, Keep Larger, Auto-Rename), token-bucket bandwidth throttling, file size and glob include/exclude filters, OS free disk space pre-flight checks, live byte throughput telemetry, and structured failed-file retry lists.
- **Dry-Run Previews & Safe Quarantine**: Added Dry-Run simulation previews on Transfer, Copy, and Delete screens that report matched files, total bytes, and conflicts without modifying disk, plus a Quarantine Manager to restore or permanently purge staged files.
- **Duplicate File Finder (SHA-256)**: Added a 3-stage parallel native Rust duplicate scanner (file size grouping, 4 KB head/tail hash, full SHA-256 verification) with auto-select strategies (Keep Oldest, Keep Newest, Keep Shortest Path) and safe quarantine cleanup.
- **Multi-Step Automation Pipelines**: Added Drift v3 `Pipelines` and `FailedFileEntries` tables, a sequential pipeline runner with stop-on-error and scheduling, and an Automation Pipelines screen.
- **Pro FTP/SFTP Upgrades**: Added SFTP PEM/OpenSSH private-key authentication, SHA-256 Trust-On-First-Use (TOFU) and pinned host-key verification, and a bounded multi-worker parallel FTP uploader with rolling speed and ETA tracking.
- **Cross-Platform Server Idle Gate & Alerts**: Extended server traffic idle monitoring to macOS (`netstat -ibn`) and Linux (`/proc/net/dev`) alongside Windows PDH, and added native desktop notifications plus Slack, Microsoft Teams, Discord, and generic HTTP webhooks.
- **Desktop Workbench Tools & Headless CLI**: Added a persistent Global Activity Dock, live throughput sparkline strip, global Command Palette (`Cmd+K` / `Ctrl+K`), searchable log console, CSV and JSON History audit exports, and headless CLI runners (`bin/files_utility_cli.dart` and `--headless`).

### Security
- **Cross-Platform Native Secret Storage**: Extended `CredentialObfuscator` with macOS Keychain (`keychain:v1:`) and Linux Secret Service (`secretservice:v1:`) backends alongside Windows DPAPI, and stripped webhook URLs and SSH passphrases from exported profile bundles.

### Fixed
- **History Screen Compact Viewport Layout**: Fixed header and operation card text truncation in `HistoryScreen` so all tabs and CSV/JSON export controls fit cleanly at `980x680`.

<!-- Gene - Dec, 20, 2026: add v1.2.8 changelog entry -->
## [1.2.8] - 2026-12-20

### Fixed
- **Copy resume skipped remaining subfolders**: Root and parent folders now wait until every nested subfolder finishes before being marked complete, and aborted files stay pending for the next resume.
- **Unscheduled runs locked the UI**: Transfer and Copy now default `When Complete` to `Stop`, disable the toggle when `Run Time` is off, and only arm the next daily run when `Run Time` is turned on.
- **Windows path case check and Copy validation**: Nested destination skipping now compares paths case-insensitively on Windows, and Copy rejects identical source and destination folders before starting.
- **Read-only files on Windows**: Copy overwrite, cross-volume move cleanup, and Delete now clear the read-only attribute and retry once when removal or replacement hits access denied.
- **Deep Windows and NAS paths**: Enabled `longPathAware` in the Windows manifest and added `\\?\` and `\\?\UNC\` extended-length prefixing for long paths.
- **Server idle warmup race**: Resetting or disposing the Windows PDH sampler mid-warmup now reports unavailable instead of a false `0 B/s` idle sample.
- **FTP connect and reconnect retries**: Initial folder connections and reconnects after a server-busy pause now retry up to `retryCount` instead of aborting the rest of the pass.
- **Copy stop flush and cleanup**: Stopping Copy waits briefly in the background for `progress.json` to finish writing before disposing worker handles, scans all saved pair indices beyond 20, and clears timers, logs, and history if polling hits an error.
- **Window exit cleanup**: Closing the app window now stops active operations, waits briefly for Copy progress to flush, flushes buffered logs, and closes SQLite.
- **Profile reload and test isolation**: Dropped duplicate provider reloads after profile selection and skipped saving recent folders in FTP when `persistSettings` is off.

### Changed
- **Application Support storage**: Moved the SQLite database, logs, and checkpoint files from `Documents/FilesUtility` to the OS Application Support folder (with one-time copy-over for existing installs) to avoid Windows OneDrive sync locks.
- **Store User Manual and logs**: Microsoft Store builds now describe automatic Store updates instead of the hidden in-app updater, and Transfer resume logs explain that remaining files are scanned from source.
- **Store MSIX verification and Rust cleanup**: Added `sqlite3.dll`, `vcruntime140.dll`, and `msvcp140.dll` to the Release workflow's MSIX entry check and resolved all Rust Clippy warnings.

### Security
- **Windows DPAPI credential storage**: Saved FTP passwords on Windows are now protected with `CryptProtectData` / `CryptUnprotectData` bound to the Windows account and profile ID, while keeping decoding support for older `v1:` entries and macOS/Linux.

<!-- Gene - Dec, 3, 2026: Add v1.2.7 changelog entry -->
## [1.2.7] - 2026-12-03

### Added
- **Windows Server Incoming-Activity Idle Gate**: Added a `Pause when server is busy` Switch toggle, quiet-wait cooldown selector (`1`–`30 min`), sensitivity presets (`High` / `Normal` / `Low`), and a main-screen status pill across Transfer, Copy, and FTP. Queries Windows Server incoming SMB/IIS PDH counters (`pdh.dll`) without Admin elevation so jobs wait before starting and pause mid-run when client/website traffic is active.
- **Scrollable Profile Table & Scoped Import/Export**: Added a searchable, scrollable profile management table with rename, pin, and credential-free Profile Bundle JSON import/export.

### Changed
- **Drift SQLite Persistence**: Migrated local configuration and run history storage from `sqflite` to Drift + `sqlite3` with automatic v1-to-v2 schema and history migration.

### Fixed
- **Rust Lifecycle & Scheduler Responsiveness**: Prevented UI freezes during native Rust engine stop/destroy and fixed scheduled re-run deadlock edge cases.

<!-- Gene - Nov, 26, 2026: Added v1.2.5 changelog entry covering native Rust engines and Count Files enhancements -->
## [1.2.5] - 2026-11-26

### Added
- **Native Rust File Engines**: Converted Transfer, Copy, Count, Delete, and FTP local scanning to native Rust engines with Win32 `CopyFileExW`/`MoveFileExW` parallelization and a live scanning file counter in Transfer & Copy.
- **Count Files Filters, Folder Size & Date Range**: Added file-type filter checkboxes with an excluded counter, total folder size calculation with a **Get Folder Size** button, and a **Check Date Range** button tracking oldest and latest file dates.

### Changed
- **Rust Engine Optimizations & Lifecycle Safety**: Optimized native engines, hardened provider lifecycle safety, and removed the window title counter.

<!-- Gene - Nov, 24, 2026: Added v1.2.4 changelog entry covering FTP scheduling enhancements, Store publishing automation, and CI/test fixes -->
## [1.2.4] - 2026-11-24

### Added
- **Per-Source FTP Scheduling, Date Filters & Run Selected**: Added per-source weekly/monthly scheduling, per-source date filter overrides, monthly completion tracking/reset, and a **Run Selected** picker for targeted FTP uploads.
- **Global Weekly Presets & Monthly FTP Schedule**: Added quick weekly schedule presets (Weekdays, Weekends, Sat Only, Sun Only) and once-a-month global FTP scheduling.
- **Automated Microsoft Store MSIX Publishing**: Added automated `msstore` CLI publishing and MSIX content verification in `.github/workflows/release.yml` (with manual `publish_to_store`/`store_draft` `workflow_dispatch` inputs) and documentation in `RELEASING.md`.

### Fixed
- **FTP Settings Cross-Profile Save Guard**: Prevented in-flight `FtpFilesProvider._writeSettings()` writes from leaking settings across profiles or after provider disposal.
- **Deterministic FTP Scan Ordering**: Sorted discovered subdirectories and scanned files alphabetically so upload ordering is consistent across Linux, macOS, and Windows filesystems.
- **Windows Installer Version Parsing & Test Stability**: Anchored the `pubspec.yaml` version regex in `scripts/build_windows_installer.ps1` to ignore commented lines, and hardened FTP provider and path-clearing tests for cross-platform CI stability.

<!-- Gene - Nov, 24, 2026: Added v1.2.2 changelog entry for FTP start/end run-time window and Microsoft Store release pipeline polish -->
## [1.2.2] - 2026-11-24

### Added
- **FTP Start & End Run-Time Window**: Added configurable Start and End run times for scheduled FTP uploads (same-day and overnight midnight-crossover windows), automatic clean shutdown at End time with Repeat re-arming, missed-window handling, `Start == End` unlimited runtime mode, SQLite persistence with legacy migration, and JSON settings export/import support.

### Fixed
- **FTP Screen Layout & Store CI Artifact Isolation**: Wrapped the FTP action/stats bar responsively below `1060px` to prevent overflow at `980x680` when Schedule is enabled; isolated unsigned `windows-store-msix` CI artifacts from public GitHub Releases and guarded `publish-release` to run only on `v*` tag pushes.

<!-- Gene - Nov, 23, 2026: Added v1.2.1 changelog entry for Microsoft Store MSIX release and recent FTP/security updates -->
## [1.2.1] - 2026-11-23

### Added
- **Microsoft Store MSIX Release Pipeline**: Added `scripts/build_windows_store_msix.ps1`, the `build-windows-store` CI job in `.github/workflows/release.yml`, and `PRIVACY.md` for Microsoft Store submissions.
- **Compile-Time Store Update Gate**: Added `STORE_BUILD` support (`AppInfo.isStoreBuild` / `UpdateProvider.updatesDisabled`) to disable GitHub Releases self-update checks and hide the manual update button in Microsoft Store builds.
- **FTP Progress, Reconnect & JSON Import/Export**: Added live per-file FTP upload progress, idle reconnect recovery, configurable log retention pruning, `config.ini`/`.env` migration import, and credential-free JSON Import/Export for FTP and Copy settings.

### Changed
- **Store-Compliant MSIX Icon Scaling**: Switched `msix_config.logo_path` in `pubspec.yaml` from `.ico` to `assets/icon/app_icon.png` (`1024x1024`) for clean Windows Store tile generation.

### Security
- **Zero-Secrets Cleanup**: Removed credentials, personal identities, and internal server names from repository files and settings exports.

<!-- Gene - Nov, 22, 2026: Added v1.2.0 changelog entry -->
## [1.2.0] - 2026-11-22

### Added
- **FTP Upload Module**: Native FTP/FTPS/FTPES/SFTP upload support (`ftpconnect`) with V1 automation, obfuscated credential storage, per-profile settings, and operational window scheduler.
- **Transfer Quick Presets**: Quick date-range presets for configuring file transfer filters faster.
- **Signed & Notarized macOS Packaging**: Apple Developer ID code signing, Hardened Runtime entitlements, and automated Apple Notarization & stapling in `scripts/build_macos_dmg.sh`.

### Changed
- **Modern Soft Neumorphism Theme**: Upgraded light and dark themes across all screens, cards, inputs, tables, and dialogs to a Batterie-matched Soft Slate & Dark Slate neumorphic palette.

### Fixed
- **Opaque macOS Header Bar**: Stopped passing `backgroundColor: Colors.transparent` and `titleBarStyle: TitleBarStyle.normal` to `WindowOptions` and explicitly enforced `isOpaque = true`, `titlebarAppearsTransparent = false`, and `NSColor.windowBackgroundColor` in `MainFlutterWindow.swift`.
- **Transfer Date Filter & Update Cache**: Fixed Transfer date filter path nesting and defaults, and ensured corrupt cached release JSON no longer breaks startup update checks.

## [1.1.0] - 2026-08-30

### Added
- **Linux Platform Support**: GTK desktop target with `.tar.gz` and `.deb` packaging (`scripts/build_linux_packages.sh`) and a `.desktop` entry, wired into the CI and release workflows.
- **In-App Update Checker**: On launch the app checks GitHub Releases (throttled to once per 24h) and offers new versions in an update dialog, with a manual "Check for updates" button on the dashboard. Windows downloads the Inno installer and silently upgrades in place before relaunching; macOS and Linux open the release download page. Users can defer ("Later") or permanently skip a version.
- **In-App User Manual**: Searchable manual dialog covering every operation, reachable from a help button on each screen and from the `F1` shortcut, with contextual keyboard shortcuts throughout the app.

### Changed
- Refreshed the theme colour palettes and made light mode the default.

### Fixed
- **Delete/Copy/Transfer/Count no longer escape the folder you selected.** The file walkers list with `followLinks: false` but then re-followed symbolic links by hand, with no check that the target stayed inside the chosen root. A symlink inside a Delete target could cause files *outside* it to be deleted. All five link-handling sites now resolve the real path and skip anything that falls outside the root, failing closed when a path cannot be resolved.
- **Transfer no longer overwrites an existing destination file.** A move wrote straight over the destination and then deleted the source, leaving no copy of the file that was already there. Name clashes are now skipped, logged, and counted so they surface in the run summary.
- **Cleared path fields stay cleared.** Source/Destination/Target were only persisted when non-null, so a field you cleared silently came back from the database on the next profile switch or app start — including the Delete target.
- **Transfer resume state is loaded before the UI reports it**, so a run started immediately after launch no longer reads a null resume marker and loses its resume point.

## [1.0.0] - 2026-08-27

### Added
- **Batch Transfer Engine**: High-performance same-volume renaming and cross-volume verified copy-then-delete with atomic swap and size check.
- **Batch Copy Engine**: Multi-source to multi-destination directory synchronization with configurable execution ordering and SMB rate-limiting.
- **Batch Delete Engine**: Targeted file purging based on modification timestamp matching (selected years and months) with automatic empty folder cleanup.
- **Dry-Run Count Engine**: Fast filesystem traversal auditing file quantities, folder hierarchy, and total volume footprint.
- **Filtering System**: Time-based filtering supporting age threshold ("older than N days/months/years"), custom date intervals, and recursive/shallow scans.
- **Execution Scheduler**: Configurable operational windows (e.g. 00:00–06:00 on designated weekdays) with auto-pause, auto-resume, and cycle re-arming.
- **Profiles Management**: Multiple isolated configurations with dedicated run parameters and independent SQLite history stores.
- **Persistence & Audit Trail**: SQLite per-profile history database recording metrics per `RunID` and timestamped plaintext audit logs.
- **Resumption & Checkpointing**: Real-time progress checkpointing allowing interrupted scans to resume from the last scanned directory.
- **Multi-Platform UI**: Modern desktop interface with warm theme palette, light/dark mode support, responsive layouts, and system tray / window management.
- **Platform Packaging**: Inno Setup Windows installer script (`inno_bundle`), MSIX packaging configuration, and macOS DMG packaging automation script (`scripts/build_macos_dmg.sh`).
- **Continuous Integration & Delivery**: GitHub Actions workflows for multi-platform quality checks (`ci.yml`) and automated binary release publishing (`release.yml`).
- **Community Health**: Issue templates for bug reports and feature requests, pull request checklist, and security policy.

### Changed
- Brand identity synchronized to `genexis.dev` (`dev.genexis.filesutility`) across macOS, Windows, and Web bundle identifiers.
- Generated full-bleed 1024x1024 application icons across macOS `.xcassets`, Windows `.ico`, and Web icons.

### Security
- Complete offline design: zero external network dependencies, zero telemetry, and local-only data persistence in `Documents/FilesUtility/`.

<!-- Gene - Nov, 22, 2026: Updated changelog comparison links for v1.2.0 -->
<!-- [Unreleased]: https://github.com/bluegene37/files_utility/compare/v1.1.0...HEAD -->
<!-- Gene - Dec, 28, 2026: update changelog comparison links for v2.0.0 -->
<!-- [Unreleased]: https://github.com/bluegene37/files_utility/compare/v1.2.0...HEAD -->
[Unreleased]: https://github.com/bluegene37/files_utility/compare/v2.0.0...HEAD
[2.0.0]: https://github.com/bluegene37/files_utility/compare/v1.2.8...v2.0.0
[1.2.0]: https://github.com/bluegene37/files_utility/compare/v1.1.2...v1.2.0
[1.1.0]: https://github.com/bluegene37/files_utility/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/bluegene37/files_utility/releases/tag/v1.0.0
