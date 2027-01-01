# Afterdark Spotify Native v3.0.1

Independent Windows 11 x64 desktop companion built with C# / .NET WinForms. No browser wrapper, extension, Electron, Chrome, Spicetify, Spotify account credentials, or modification to normal Spotify. Normal Spotify (Store or standalone) is the playback engine. Uses Windows System Media Transport Controls to read the official Spotify session and send only supported media commands. No audio is extracted, captured, downloaded, or altered.

## Install
1. Download this edition's v3.0.1 Setup.exe from Releases and run it. This is a new native install, not a silent migration from v1/v2. The installer uses a separate per-user folder and creates a **Afterdark Spotify Native** desktop shortcut. Spotify itself is not installed, removed, or patched.
2. Open normal Spotify and sign in there, then start a song. Minimize the official client if you like. Open Afterdark from its Native desktop shortcut. If no session appears, click Open Spotify or Refresh session. Spotify must expose its Windows media session.
3. The companion shows title, artist, album and timeline when available; play/pause, next, previous and seek are enabled only when supported by the official session. Library browsing, search, playlists and account management remain in official Spotify; paste an official Spotify content link in Afterdark to open it in the client.
4. Theme studio: 250 palettes and 250 original ICO designs (70 gaming, 50 Formula 1), preview, category/search, favourites, custom colours, import/export JSON, restore defaults, and optional desktop icon update. Responsive two-column player, native sidebar and custom controls, album artwork from the active Spotify session (if available), no interface animations. Prior settings can be imported from a compatible JSON export.
5. Automatic updates check GitHub at logon and every four hours, verify exact release asset URL and SHA-256 digest, and defer while this Afterdark app is open. No resident updater. v3 disables only its edition's older Afterdark updater tasks, leaving prior installations and Spotify unchanged. Remove unwanted old extensions manually.

## Memory design
Native WinForms controls, no web engine, one bounded current-track artwork thumbnail, no artwork cache, no background network polling, no login/token store, event-driven Windows session changes and a 1-second timeline timer only during visible active playback. On-demand Measure app RAM button shows working set and private bytes. The official Spotify process is separate and still uses its own RAM. No measured savings are claimed until actual Windows use is benchmarked.

## Build and validation
Requires Python/Pillow and .NET 10 Windows Desktop SDK. Run python build.py, then dotnet publish native/Afterdark.csproj -c Release -r win-x64 --self-contained true. The GitHub Windows workflow builds self-contained x64 executables, runs catalogue/settings/session-filter/URL self-tests, tests updater verification, compiles unsigned NSIS installers and publishes the files. Live playback and CPU/RAM on a user's PC are not verified. Portable ZIP users can open app/AfterdarkSpotifyNative.exe; use Setup.exe for shortcuts and scheduled updates.
