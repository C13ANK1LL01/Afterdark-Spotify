AFTERDARK SPOTIFY 1.0.2 — WINDOWS 11
Full Gaming + Formula 1 edition | Unofficial appearance extension

AUTOMATIC WINDOWS SETUP
Download the separate Setup.exe from GitHub Releases and run it. It is an unsigned, per-user installer: inspect the source and only run if you trust it. The existing ZIP is still available for manual installation.
Setup installs the standalone Spotify client and Spicetify through Windows Package Manager if missing, installs Afterdark, creates a desktop shortcut and starts Spotify. You may need to sign in to Spotify, confirm package-manager prompts or close Spotify when asked. Both Spotify editions share the same extension; changing edition replaces it. If Microsoft Store Spotify is installed, setup asks permission to remove it for the current Windows user before installing the standalone client. Declining cancels setup without removing Spotify. Your Spotify account and cloud playlists remain; local downloads/settings may be removed and you may need to sign in again. Silent updates never remove Spotify.

WHAT'S INSIDE
250 independently selectable colour palettes and 250 matching original icon designs.
70 gaming, 50 Formula 1, 40 RGB/neon, 30 premium, 30 nature/space, 30 classic.
The designs use original geometric audio-wave artwork and fan-inspired palettes, not official team/game logos.
Graphite is the initial palette. Browse/search collections, preview, favourite, randomise, customize colours and export/import local JSON settings.

INSTALL
1. Extract this ZIP to a normal folder (do not run the scripts from inside the ZIP).
2. Use the current official Spotify desktop client, preferably the installer from https://www.spotify.com/download/windows/ . Open it and sign in; let it initialize. The Microsoft Store package may not work with Spicetify.
3. If Spicetify is not installed, open Windows Terminal and run:
      winget install Spicetify.Spicetify
   Close and reopen the terminal afterwards. Official instructions:
      https://spicetify.app/docs/getting-started
4. Close Spotify. Double-click Install.cmd. It runs the included local PowerShell script with execution-policy bypass only for that process; inspect the .ps1 files first if desired. It copies the extension and icons, then applies via Spicetify. It does not download or execute remote scripts itself. If Windows warns about an unsigned script, verify the source and only proceed if you trust it.
5. Reopen Spotify. Select the Afterdark button near the lower right or press Ctrl+Shift+D.

Manual install: copy afterdark.js into %APPDATA%\spicetify\Extensions\, then run:
      spicetify config extensions afterdark.js
      spicetify apply
If the Spotify version requires a fresh backup, run spicetify backup apply.
If Spicetify reports incompatibility with Spotify, wait for a compatible Spicetify update.
The installer and uninstall scripts are untested on Windows in this environment.

ICONS
The studio changes the in-app Afterdark launcher icon independently of the palette.
For a Windows desktop icon, use Set-Shortcut-Icon.cmd and enter the numeric icon ID shown on the icon card or in icon-index.json.
The script creates an additional Afterdark Spotify desktop shortcut, launching the existing Spotify client.
It does not replace the original app binary/icon or force taskbar icon changes; Windows may cache taskbar icons.

PERFORMANCE
Reduced interface motion is on by default. There are no polling timers, injected network calls, animated backgrounds, audio hooks, ad-blocking, or streaming changes.
Only the selected palette is injected; studio cards are paginated in groups of 24; preview icons load on demand.
This is not a replacement Spotify client or a measured speed boost. RAM, CPU, startup and playback performance have not been benchmarked. Spotify updates or other Spicetify mods may affect the styling.

RESTORE / REMOVE
Studio -> Restore defaults removes the Afterdark appearance and motion overrides, clears favourites and restores the launcher icon. It returns to the underlying Spotify/Spicetify appearance, which may include other themes.
Uninstall.cmd disables only afterdark.js, reapplies Spicetify and removes the separate shortcut; icon files and local settings remain.
For a fully unmodified Spotify installation, spicetify restore removes all Spicetify modifications (including unrelated ones), so use only if desired.
Both Spotify editions use the same extension filename and settings. Install just one edition per Spotify profile; installing the other replaces it. Theme IDs 071–120 refer to different designs in the two editions, so exports are best used within the same edition.

PRIVACY
No account password, remote server, telemetry or subscription bypass. Settings are local to your Spotify profile; subscriptions and playback remain the service's responsibility.
All names of games, racing teams and services are descriptive references. Afterdark is not affiliated with them.

AUTOMATIC UPDATES
The Setup.exe registers a per-user scheduled task (at logon and every four hours). It checks only this public project's GitHub releases, including prereleases, and verifies the exact installer URL and SHA-256 asset digest before running a quiet update. Updates wait until the associated application is closed. Open Check-For-Updates.cmd to check now, or Enable/Disable-Auto-Updates.cmd to control the task. Details: update.log in the installed folder. If task registration fails, use Enable-Auto-Updates.cmd to retry. Unsigned installers are not code-signed. Live Windows task/updater testing is still needed.
