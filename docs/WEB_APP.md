# Qada Tracker web app

Open the web app in Safari on your iPhone. From the Share menu, choose **Add to Home Screen**, turn on **Open as Web App** if Safari offers it, and then tap **Add**. Open Qada Tracker from that icon before importing a backup so you use the storage for the installed app.

Choose your area under **Settings → Prayer times & location**. Today and History use the same live Malaysian prayer timetable and recording rules as Android. The Home Screen icon launches the app. Scheduled prayer alerts and prayer buttons on the Home Screen are Android features.

To move your journal, choose **Settings → Export backup** on Android and transfer the JSON file to Files on the iPhone. Open **Settings → Restore backup** in the web app, select the file, and confirm. Restoring replaces the journal in the web app.

The journal lives in browser storage on this device. The host serves the app files and does not store your journal. Keep periodic JSON backups, especially before clearing site data, removing the Home Screen app, or changing devices. Use one open copy of the app at a time. Opening the app requires a connection. Cached prayer times can still be used if the prayer-time service is temporarily unavailable after the app loads.

The web app links to its [privacy notice](https://zulhisyamsofi.github.io/qada-tracker/privacy.html) under **Settings → Tools & help → Privacy & data**.

## Build

```bash
./scripts/build-web-app.sh /qada-tracker/
```

Serve the contents of `build/web-app` over HTTPS at `/qada-tracker/`. For an HTTPS host that serves the app at its root, omit the argument. Keep the manifest, icons, SQLite Wasm binary, and Drift worker with the build. The [portfolio demo](WEB_DEMO.md) has its own build, storage, and sample data.
