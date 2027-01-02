# Changelog

Each version tag identifies one feature edition.

## v1.46.0 — Five home-screen widgets

Android has five widget designs, and you can place any mix of them. Add them from **Settings → Tools & help → Home-screen widgets**, or from your launcher.

- **Tiles:** all five prayers with their times. It replaces the previous widget, including ones already on your home screen.
- **Bar:** a slim bar where the current prayer opens wider.
- **Ring:** the day's five prayers around the current one. Tap it to mark the current prayer.
- **Now:** the current prayer large, with the other four below.
- **Rows:** a small Today screen, and the only widget that can also mark a prayer missed, once its time has ended.

The widgets now show prayer times, use the app's font, and move to the next prayer when it starts. Missed is red in every theme.

## v1.45.0 — Unmarked prayer reminder

Fifteen minutes before a prayer's time ends, Android asks "Have you prayed Asar?" if that prayer is still unmarked. A prayer marked Done or Missed, in the app or on the widget, is never asked about, and neither is an exempt one. Marking the prayer removes the question.

- Zohor, Asar, and Maghrib end when the next prayer starts. Subuh ends at sunrise. Isyak is asked about 15 minutes before midnight.
- **Mark as done** on the notification records the prayer without opening the app.
- **Settings → Notifications → Unmarked prayer reminder** turns it on or off. It starts on for anyone who already has prayer-time notifications on, and off for everyone else.

## v1.44.1 — Safer backups

- A backup made to slow the app down can no longer freeze it. History and Qada also stay fast after years of records.
- Records with times from another time zone open wherever you travel.
- A backup file's size is checked before it is loaded, and Android no longer keeps a temporary copy of a restored file.
- A file that is not a backup now gets a plain message, in English and Malay.
- Other websites can no longer show the web app inside their own pages.

## v1.44.0 — About page

**Settings → Tools & help → About** replaces the Personal edition line. It has a disclaimer, the source of the prayer times and a note that the app is not affiliated with JAKIM or WaktuSolat, a privacy summary, the copyright notice, and the licenses of the fonts and packages. It is in English and Malay.

## v1.43.0 — Older qada

**Qada → Add older qada** records prayers owed from before you started using the app. Enter a number for each prayer, or choose a From and To month and let the app count the days. Exempt days each month can be left out, and prayers already recorded in History are never counted twice.

Each prayer then has one **Before (start date)** row on Qada. **Made up** takes one off, with Undo, and **Edit older qada** corrects what is left. Counts in the thousands now have separators.

Older starting counts from earlier versions, which were read-only, use the same row. Backups keep the same format.

## v1.42.0 — Animations

- **Today:** the screen assembles itself when the app opens. Done fills from the middle, draws its check mark, and releases a small burst. Missed sends a "+1" to the Qada icon, which turns as it lands. Rings fill clockwise, counts roll, and a wave runs through all five prayers when the last one is performed.
- **Qada:** a made-up date slides away and its "−1" flies to the total, which then rolls down. Undo brings the date back.
- **Everywhere:** the navigation pill slides between tabs, pages and calendar months slide in, and theme and color changes fade.

Prayer rows keep their place while marking. All of this is skipped when the phone is set to remove animations. The saved theme now appears at once on launch, without a moment of Mint grid first.

## v1.41.0 — Appearance in one place

Theme and Colors moved out of the Settings list into a popup. **Settings → Preferences → Appearance** shows the current choice and opens it. Each tap applies at once.

## v1.40.3 — Color choices and navigation icons

**Settings → Preferences → Colors** offers nine combinations: Mint and forest, White and mint, White and blue, Blue and yellow, Teal and mango, Green and lime, Navy and pink, Plum and lilac, and Charcoal and sand. The two white ones have an off-white background with softly colored cards. Each works with all four themes in light and dark mode. The choice is saved with the journal and included in backups, and existing installations keep mint. Missed stays red in every combination.

The home-screen widget follows the colors. With Original, combinations other than mint use the flat widget look.

The navigation bar is now one rounded bar in every theme. The open tab is a smaller pill with its icon and name, and the other tabs are icons. The missed-prayer count sits on the History icon.

Mint grid no longer shows the small progress ring beside the date.

## v1.39.0 — Safer records

- **Saving:** the app, home-screen widget, and alarms now share Android's own database library. Before, the app carried a second copy, and the two could cancel each other's file locks while saving. Existing records stay in place.
- **Wrong phone date:** the journal opens even when the phone's date is earlier than the newest record.
- **Rescue options:** if the journal cannot be opened, the error screen offers **Save a copy** and **Restore backup** next to **Retry**. A damaged database file is no longer deleted automatically.
- **Undo last restore:** restoring a backup keeps the journal it replaces. **Settings → Backups → Undo last restore** brings it back, and switches again if needed.
- **Android automatic backup:** when backup is on in the phone's settings, Android saves the journal to your Google account and can restore it after a reinstall or on a new phone.
- **Last export:** Settings shows the date of the last exported backup.
- **Web app:** asks the browser to keep your records, and shows the answer in Settings.

## v1.38.2 — Prayer time outages no longer block marking

- When today's prayer times cannot load, Done and Missed still work in the app, and the home-screen widget still marks prayers performed. Start times are checked again as soon as times are available. Isyak still cannot be marked Missed before midnight.
- Today shows a short message with a **Retry** button instead of asking for a pull-down refresh.
- Today's times now load even when the service has no timetable yet for the next month, such as January during December. A short outage is retried once.
- Saved times appear immediately while a refresh is running, and a shorter download cannot replace a saved timetable that reaches further.

## v1.38.0 — Mint grid redesign and themes

A new design, Mint grid, is the default on new and existing installations. **Settings → Preferences → Theme** switches between Mint grid, Grid, Ring, and Original, which keeps the previous look. The choice is saved with the journal and included in backups. Older backups still restore, and use Mint grid.

- **Mint grid:** Today shows five large rows with prayer times and one-tap Done and Missed. History marks each day with five ticks.
- **Grid:** a ring of the day's prayers above simple rows.
- **Ring:** tap a prayer on the ring to mark it done. Recorded prayers are only selected, so a stray tap cannot clear one.
- **Qada** in the new themes shows the total, one count per prayer, and full-width dates with **Made up**. Progress moves to the bottom of History.
- The home-screen widget follows the theme. Every theme supports light and dark mode, Malay, large text, and high contrast.
- The Missed button is now translated in Malay (Tertinggal).

This version has a new signing key, so Android cannot install it over v1.37.0 or earlier. See [Moving to v1.38.0](USER_GUIDE.md#moving-to-v1380).

## Unreleased — Browser portfolio demo

Adds a static Flutter web demonstration sharing the Android screens and domain logic. It uses separate IndexedDB-backed SQLite storage, synthetic records, fixed sample times, a visible demo banner, and Reset demo. Android notifications/widgets remain unavailable on the browser. Native database initialization and platform detection are conditionally imported so Android keeps its existing storage and service behavior. Uses JavaScript-safe replacement ID bounds and retires stale Undo messages when resetting the demo. Includes build/hosting instructions and a zipped static site; no live deployment is claimed.

## v1.37.0 — Clearer prayer cards and Subuh cutoff

Today and History use higher-contrast prayer cards in light and dark mode. Each recorded state uses a matching icon, label, card edge, and selected button. Completed qada uses a double-ring check.

Subuh can be marked Missed from the scheduled Syuruk (sunrise). An early tap shows the Syuruk time and leaves the prayer record and qada balance unchanged. Isyak remains valid until the following day’s Subuh.

## v1.36.0 — Missed prayer window cutoff

Today and History keep Missed tappable and accept a new mark when the next scheduled prayer starts. Isyak uses Subuh on the following day, including when marking Isyak from History after midnight. An early tap shows the next prayer’s start time in English or Malay and leaves the prayer record and qada balance unchanged. Done and clearing an existing Missed mark work as before.

## v1.35.0 — Stable prayer updates and start-time checks

Ordinary prayer updates keep the loaded timetable instead of briefly showing a loading message and moving Today’s list. Prayer card typography and status lines keep their dimensions stable when Done is selected, including narrow screens and scrolled positions. Real place changes, manual refresh, midnight, and resume still refresh prayer times.

### Prevent early Missed marks

New Missed marks for today now require a valid matching timetable and a reached prayer start time, using the shared transactional validation that already protects Done. Early attempts show an English/Malay start-time message and change neither the record nor its qada balance. Reopening a dated qada completion into a current-day miss follows the same rule. Clearing marks, editing past dates, keeping existing confirmations, and confirmed restores remain available.

## v1.34.0 — Compact prayer rows and focused qada navigation

Displays prayer times and prayer-start messages in 12-hour AM/PM format, including Android prayer alerts. Stored timetables and alarm instants remain unchanged. Compacts prayer cards with right-aligned Done/Missed actions and preserved state colours. Qada date entries keep their date and Open date action in one horizontal row, including narrow/enlarged-text layouts. Opening a date scrolls to, highlights, and focuses that exact prayer on History or Today.

Calendar and History badges now count confirmed past misses awaiting dated qada only. Unrecorded prayers remain editable and excluded from qada totals but add no badge. The walkthrough is centered with more space, a larger available content area, and preserved scrollbar clearance. English/Malay guidance reflects the badge change. Settings layout is unchanged.

## v1.33.0 — History, Qada, and prayer actions

Navigation is Today, Qada, History, Settings. Progress and replacement history live in Qada. History has per-date red counts of past unrecorded prayers and unreplaced misses; its navigation badge sums prayers instead of days. Completed qada and exemptions are excluded. Each qada balance opens a newest-first missed-date list linking to the exact History date. Removes History’s missed-prayer list and all review prompts/bulk-review buttons.

Today and History replace checkboxes and menus with green Done and red Missed buttons. Missed saves without confirmation. Tapping a selected button clears to Unrecorded. Done on a missed prayer records dated qada; clearing completed qada removes its linked entry and mark atomically. Prayer-start checks and legacy replacement linking are preserved. Settings is organized into consistent icon rows and groups, with language, theme, location, tracking pauses, notifications, backups, and tools. Updates English/Malay labels and the seven-step walkthrough.

## v1.32.0 — Records and Today refinements

Styles Language options with rounded borders and a selected checkmark in both themes. Records shows five always-visible prayer balances beneath a plain Outstanding qada heading, with only counts boxed and no combined total or expansion. Adds space before Replacement history and calendar checkmarks for dates whose five prayers are performed or have dated qada completions.

Today completes a missed prayer’s qada through its checkbox, showing Qada completed without inline Complete/Undo qada buttons. Preserves dated replacement accounting and prayer-start validation. Transient messages explicitly expire after four seconds, including those with an Undo action, and newer messages clear the queue. Updates English/Malay walkthrough guidance.

## v1.31.0 — Unified Records and dated qada

Combines Qada and History into Records, with Today and Progress as the other tabs. Complete qada on a missed prayer saves a one-unit replacement linked to that exact date. Shows Qada completed, provides Undo, and supports transactional correction to Performed. A missed-prayer list and replacement history sit alongside the calendar and review flow. Removes starting-balance input and generic +1/quantity controls. Existing starting balances remain read-only; older replacements can be explicitly linked without a second deduction. Widgets display linked completions and send corrections to the app. Includes all UI and English/Malay changes.

## v1.30.0 — English and Malay language selection

Adds Settings → Language / Bahasa with persistent English/Bahasa Melayu selection, localized interface, dates, pickers, new prayer/check-in alerts and widget feedback. Choices survive restart and backup. Includes the prior UI editions; retained master opt-ins and prayer records are unchanged.

## v1.29.0 — Menstrual period date settings

Clarifies that exempt-date settings cover manually confirmed menstrual-period dates and tracking pauses. Keeps confirmed performed/missed records. No cycle prediction or new health-data collection is introduced.

## v1.28.0 — Simpler prayer cards

Removes the repeated Starts at subtitle while retaining one parenthesized prayer time and the start-time guard. Removes individual Mark exempt menu actions while preserving existing exemptions and date-range management.

## v1.27.0 — Qada before History

Orders tabs Today, Qada, History, Progress and updates the History badge and walkthrough targets to match.

## v1.26.0 — Consistent navigation rounding

Aligns navigation destination corners with the surrounding rounded bar and its inset. Keeps all existing navigation and prayer behavior.

## v1.25.0 — Walkthrough scrollbar spacing

Reserves a dedicated gutter between the walkthrough scrollbar and its title, description, hints, and notification-setup controls. Text wraps within the content area while the scrollbar stays separate. Keeps the existing tour navigation and checks clearance across all steps, enlarged text, both themes, and rotation.

## v1.24.0 — Focused History navigation

Keeps current-day prayer editing on Today. History defaults to yesterday and supports earlier-date review and corrections; choosing today from its calendar or date picker opens Today. The first tracking day shows a helper message with a Go to Today action while earlier dates remain available for optional backfill. Review badges, exempt dates, rollover handling, and the separate qada replacement ledger are retained.

## v1.23.0 — Exempt prayers and tracking pause

Confirm individual exempt prayers, date ranges, or an ongoing tracking pause. Ranges preserve existing performed and missed records; resume from a chosen prayer today or tomorrow. Exempt prayers add no qada, do not need review, and are excluded from required-prayer totals. Their prayer-time alerts are silenced by default; daily check-ins ignore them. Widgets show a muted dash and open the app for exempt prayers. Includes configurable reminders and one-tap qada from v1.21.0–v1.22.0.

## v1.22.0 — Configurable reminders

Choose a phone-local daily check-in time (11 PM by default) and select individual prayer-time alerts in the shared Notifications settings. Choices survive master-switch changes, restart, and backup/restore. Android reads preferences from SQLite when scheduling and delivering, rejects stale deselected alerts, and clears their displayed notifications. Includes the quick-qada action from v1.21.0.

## v1.21.0 — One-tap qada completions

Adds a +1 action beside each prayer’s outstanding qada count, with immediate saving and Undo for the exact replacement entry. The action is disabled at zero and serialized balance checks prevent over-recording. Existing quantity entry and replacement history remain available. Daily prayer records and historical misses stay separate.

## v1.20.0 — Cleaner notification settings

Removes the notification testing/diagnostics expander and unused test-alert interfaces. Both reminder switches remain together. Android notification/alarm settings links appear only when an enabled reminder needs access; daily and prayer-channel permission checks remain independent. Includes the v1.16–v1.19 qada tooltip polish, titled/padded 4 × 1 widget, restored Today cards/circular progress panel, and simpler Dark mode settings. Existing widgets may need a small vertical resize or re-adding to accommodate the title.

## v1.19.0 — Simpler dark-mode settings

Removes the redundant Appearance dropdown. The Settings Dark mode switch and app-bar shortcut remain, with persistent theme changes and backup compatibility. Existing system-following preferences remain supported until a manual light/dark selection is made.

## v1.18.0 — Restored roomy Today cards

Restores Today’s original prayer-card padding, spacing, and rounded progress panel with a circular completion counter. Location controls stay in Settings and reviews stay in History. The tested 390 × 844 layout shows all five prayers without scrolling; shorter screens and enlarged text scroll without shrinking controls.

## v1.17.0 — Titled and padded home-screen widget

Adds a compact Qada Tracker title above the five padded prayer boxes while retaining the 4 × 1 target. Title, background, and gaps open Today; prayer boxes keep toggling performed/unrecorded with the existing recording rules. Minimum content size is 280 × 80 dp. Existing launcher placements may need a small vertical resize or re-adding.

## v1.16.0 — Qada formula tooltip polish

Removes the oversized circular border from the qada info button while keeping its accessible tap area. The formula popup now has a bounded width, screen-edge clearance, internal padding, rounded corners, and readable theme-aware text. Six popup checks cover light/dark, narrow screens, and enlarged text.

## v1.15.0 — Unified notification settings

Groups Prayer-time notifications and Daily check-in reminder in Settings → Notifications, preserving their independent choices. Location settings contain only place/timetable controls. Adds shared permission checks, a same-channel test alert, rescheduling, and Android alarm/notification/battery settings links. The 11 PM check-in now triggers when any prayer is unrecorded, and stays until all five are confirmed. Repairs cached prayer alarms on startup/resume, separates channel checks, and retains the existing 15-minute stale-delivery cutoff. Removes repeated Qada Tracker screen subtitles.

## release-tools-v1.1.0 — Private APK transfer fallback

Lets the existing checked-release workflow read APKs from a temporary private GitHub transfer commit when the external 72-hour host is unavailable. Source tags, filenames, file sizes, SHA-256 hashes, draft status, and uploaded digests remain verified. No signing keys or personal data are transferred. The temporary branch is removed after successful publication; APKs are attached to private releases.

## v1.14.0 — Focused Today checklist

Opens Today directly to all five prayer cards without scrolling at normal font sizes on the tested phone layouts. Moves saved location controls to Settings → Prayer times & location, keeps review above History’s calendar, and updates the walkthrough. Large text remains scrollable with full touch targets.

## v1.13.0 — History review badges and calendar

Adds a red History badge counting past days with unrecorded prayers, matching calendar date rings, and a review prompt above the calendar. Partial corrections, bulk review, long gaps, optional historical records, and midnight/resume update the markers without turning unrecorded prayers into qada.

## v1.12.0 — Smaller optimized APKs

Replaces debug distribution with optimized release APKs: Dart ahead-of-time compilation and tree shaking, R8 Android code shrinking, resource shrinking, and icon tree shaking. Includes ARM64, 32-bit ARM, x86-64, and a universal fallback. Keeps the existing app signer for in-place upgrades and preserves the WorkManager entry point across updates. No features or journal data removed.

## v1.11.0 — Prayer-card status styling

Performed prayer cards use green borders and softer text, confirmed misses use bold red styling, and past unrecorded prayers use amber styling with a needs-review label. The cues apply to Today, History, and daily review without changing prayer statuses or qada rules. High-contrast mode retains fully opaque completed text.

## v1.10.0 — Prayer-reminder consent

Adds a first-launch prayer-reminder setup step with notifications preselected for new Android users, a place selector, explicit permission consent, optional alarm access, and a way to continue without alerts. Existing opt-outs are preserved. Settings links directly to prayer-time notification controls; onboarding and Settings share permission/channel checks and scheduling/cancellation. Tour navigation adapts to narrow screens and large text.

## v1.9.0 — First-launch walkthrough

Adds a seven-step tour over the real app screens with highlighted controls, Next/Back/Skip, saved dismissal, and replay from Settings. First-time users see it automatically; existing journals retain their normal startup. Guide taps cannot change records. Light/dark, large text, reduced motion, rotation, interrupted tours, and write-failure retry are covered. The optional walkthrough preference is included in backups with a backward-compatible default.

## v1.8.0 — Rounded splash icon

Rounds the green icon background while retaining the crescent and checkmark. The icon used by Android’s splash and launcher now has transparent rounded corners.

## v1.7.0 — Consistent cards and editable history

Makes all weekly/monthly Progress cards full width and moves the outstanding-qada formula into an adjacent tappable info tooltip. History supports manual records before first launch, including confirmed misses and corrections, without moving the tracking start or creating review items for untouched gaps. Optional historical days are included in review/progress only while they contain a confirmed record. Persistence, backup validation, and negative-balance protection cover these older records.

## v1.6.0 — Compact toggleable widget

Changes the home-screen widget from 4 × 2 to 4 × 1, removes the header/footer, and opens Today when its padding or gaps are tapped. Repeated prayer taps toggle performed/unrecorded, with offline clearing and existing time/qada checks preserved. Release uploads accept a supplied checked manifest for new feature editions.

## release-tools-v1.0.1 — Draft asset addressing

Uses explicit release IDs and the official asset-upload API so the hosted runner can attach files to drafts created by the publishing integration.

## release-tools-v1.0.0 — Private release uploads

Adds a pinned GitHub workflow that transfers the already-checked APKs into draft releases, verifying the source tag, size, and SHA-256. Uses GitHub's repository-scoped runner token, with no personal token or signing key stored. App versions and application sources are unchanged.

## v1.5.0 — Integrated times and recording validation

Times beside Today prayer labels, four-tab navigation, and start-time checks in the app and widget.

## v1.4.0 — Home-screen prayer widget

Five native launcher buttons, shared SQLite records, rollover, and safe app/widget edits.

## v1.3.0 — Dark mode and glass UI

Persistent theme toggles, rounded glass panels, bordered controls, and bundled Nunito.

## v1.2.0 — Malaysian prayer times

Place/GPS selection, JAKIM zone times, offline cache, and prayer alerts.

## v1.1.0 — Daily check-in reminders

Local 11 PM reminders when no prayers have been recorded.

## v1.0.0 — Initial app

Daily tracking, review, history, qada ledger, progress, themes, and manual backups.
