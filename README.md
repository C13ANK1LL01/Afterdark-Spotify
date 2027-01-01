# Afterdark Spotify Web 2.0.0

Independent Chrome extension for the official Spotify web player. No changes to installed Spotify, Spicetify, the Microsoft Store package, or normal Spotify shortcuts. No authentication, playback, subscriptions, ads or DRM changes. Includes 250 original icon designs and 250 colour palettes. Includes 50 Formula 1 themes.

## Install on Windows 11
1. Download the v2.0.0 Setup.exe from Releases (unsigned prerelease). Run it normally.
2. Choose your existing Chrome profile. In chrome://extensions, enable Developer mode, click Load unpacked, and choose the copied installation directory. This is a one-time Chrome approval; no browser security policy changes.
3. Confirm in setup and double-click the new **Afterdark Spotify Web** desktop shortcut. It uses the selected existing profile and official open.spotify.com site in a standalone Chrome app-mode window (no address bar or browser tabs). If Chrome/Spotify asks for sign-in, sign in normally. If login redirects away, reopen the shortcut once signed in.
4. Use the in-app Afterdark button (or extension toolbar Theme & icon studio) for themes, previews, custom colours, favourites, JSON import/export, and defaults. Use the desktop shortcut for the standalone app window; the extension popup also offers a regular Chrome tab. Ordinary Spotify tabs are not themed unless opened as an Afterdark session; both editions can coexist. Set-Shortcut-Icon.cmd changes only the Web shortcut icon. Choose-Chrome-Profile.cmd changes the selected profile; approve Load unpacked once in the new profile.

The prior native client release is not changed or restored automatically: if you previously applied Spicetify, restoring its original appearance is a separate user choice. The new installer disables only this edition's old Afterdark update task after successful setup. Legacy in-place auto-migration is deliberately blocked; install v2.0.0 manually once. Old native themes/settings do not automatically migrate; use a JSON export/import if available.

## Automatic updates
The new per-user scheduled task checks this GitHub repository at logon and every four hours. It verifies the exact GitHub asset URL and SHA-256 digest, and updates files only while Chrome is closed. Chrome can require Reload in chrome://extensions and refreshing an open tab after a local update. Existing Spotify installations are never modified. Uninstall from chrome://extensions first, then Windows Installed apps. No streaming/performance benchmarks or live Windows integration have been verified.

## Build
Python, Pillow and Node.js: pip install -r requirements.txt; python build.py. The build validates the catalogues, icons, JS syntax, settings handling and extension resources.
