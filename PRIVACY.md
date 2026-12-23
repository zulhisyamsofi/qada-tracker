# Privacy and data handling

Qada Tracker is a personal project for Android and the browser. It has no account, developer-operated backend, app analytics, advertising, or cloud sync between devices.

## On-device data

SQLite stores prayer dates/statuses, dated qada completions, legacy balances, settings, and manually confirmed exemption/pause intervals. Exemptions can reveal menstrual-period information; they are not predictions or medical guidance. The database is in Android app-private storage, not application-level encrypted storage. Device security still matters.

The selected place, including saved device coordinates when used, is stored locally. Location is requested in the foreground only when the user chooses the device-location action. Coordinates are rounded to three decimal places (roughly 100 metres); the app does not maintain a location trail or request background location permission.

## External requests

Prayer-time requests go over HTTPS to `api.waktusolat.app`. The selected place coordinates appear in the GPS zone-lookup URL, including coordinates for a dropdown place. Subsequent calendar requests use the resolved zone and month. Android's calendar worker can refresh the timetable in the background using the saved place. The provider can receive these requests, IP address, and ordinary network metadata; its own practices apply. Prayer statuses, qada entries, and exemption intervals are not sent in these requests.

Notifications are scheduled locally by Android, not remote push messages. Permission denial or Android power restrictions can suppress them. Notification contents can be visible on the lock screen according to device settings.

## Android automatic backup

When backup is turned on in the phone's settings, Android copies the journal to the user's own Google account, normally about once a day, and can restore it when the app is installed again or when a new phone is set up. The copy holds the same data as the journal: prayer records, settings, exemption intervals, the saved place with its coordinates, and the journal replaced by the last restore, if any. Google documents it as end-to-end encrypted on Android 9 or later when the phone has a screen lock. The developer cannot read it. Alarm bookkeeping and the date of the last export are left out.

To stop these copies, turn off backup for the phone, or for Qada Tracker where the phone offers that choice, in Android settings. Existing copies are managed in the user's Google account. A direct transfer from an old phone to a new one can also include the journal.

## Export, deletion, and repository samples

Manual backups are unencrypted JSON containing records and settings, including exemption intervals and saved place coordinates. The user chooses the destination with Android's document picker; choosing a cloud-backed destination is an explicit export outside the app. Restore validates the file and asks before replacing local records atomically. The replaced journal stays on the device as one safety copy until the next restore or until the app's data is removed.

Uninstalling normally removes app-private data. Exported backups remain wherever the user saved them and must be deleted separately. If automatic backup was on, a copy can remain in the user's Google account and return when the app is reinstalled. No developer server holds a copy to delete or recover.

Repository tests and current portfolio screenshots use synthetic journal records and sample prayer timetables. Never attach real journals, backup JSON, sensitive screenshots, or device logs to public issues.

## Live browser app

The [GitHub Pages app](https://zulhisyamsofi.github.io/qada-tracker/) keeps the journal, settings, cached timetables, and any exemption or pause dates in browser storage on the device. The app does not encrypt that storage itself. GitHub serves the site and can receive page and asset requests, IP addresses, and other connection information under its [privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). Journal and backup contents are handled on the device.

The live web app uses the prayer-time requests described above while it is open. The location action is optional. Choose a place from the list to look up its public coordinates without granting device location access. To stop using a saved device location, select a place from the list and revoke the site's location permission in your browser if you granted it.

Once the journal has records, the app asks the browser to keep them rather than clear them when storage runs low or the site is unused. The browser decides, and **Settings → Backups** shows the answer. The date of the last export is also kept in browser storage.

Use **Settings → Export backup** to download a JSON backup. Clear the site's website data in the browser or installed web app to remove its local journal. If you use both Safari and the Home Screen app, check both for a local copy. This can also remove saved settings and prayer times. Exported files remain wherever you saved them and can be removed separately. The developer cannot retrieve a journal from a server after it is cleared.

## Portfolio browser demo

The separate web entry point uses synthetic records and a fixed sample calendar, with no real prayer-time API or device-location lookup. Edits persist only in that browser/origin via IndexedDB; Reset demo replaces them with sample data. The static hosting provider receives ordinary page/asset requests and associated network metadata. Browser storage and exports are not encrypted by the app. Do not import real personal backups into the public demonstration. Android notification and widget features are not implemented in the demo.
