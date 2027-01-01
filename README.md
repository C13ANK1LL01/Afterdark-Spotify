# Afterdark Spotify
 
Unofficial Afterdark customization for Spotify on Windows 11 (Spicetify).
**v1.0.3** — 70 gaming themes, 50 F1 themes, 250 palettes and 250 original icons. 
No streaming or subscription bypass. Graphics are original fan-inspired artwork. No affiliation with Spotify, Netflix or game/racing brands.

## Installation

Download the **Setup.exe** from [Releases](../../releases) and run it. The ZIP remains available for manual installation. Windows installers are unsigned. The setup fetches missing Spotify/Spicetify prerequisites through Windows Package Manager; fresh Spotify sign-in requires the user. If Microsoft Store Spotify is installed, setup offers to remove it for the current Windows user before installing the standalone client; this requires confirmation and may remove local downloads/settings. Background updates never remove Spotify. Follow [the package instructions](package/README.txt).

## Build from source

Requires Python 3 and Node.js. Run:
```sh
python -m pip install -r requirements.txt
python build.py
```
The generated ZIP and its extracted contents appear under `dist/`. The script validates generated icons, catalogue counts, JavaScript syntax and settings logic before packaging. Icon files are generated from source rather than committed as binaries.

## Status

Initial public test release. Live Spotify/Netflix integration and performance benchmarks have not been verified. See [test notes](package/TEST-REPORT.txt).

AUTOMATIC UPDATES
The Setup.exe registers a per-user scheduled task (at logon and every four hours). It checks only this public project's GitHub releases, including prereleases, and verifies the exact installer URL and SHA-256 asset digest before running a quiet update. Updates wait until the associated application is closed. Open Check-For-Updates.cmd to check now, or Enable/Disable-Auto-Updates.cmd to control the task. Details: update.log in the installed folder. If task registration fails, use Enable-Auto-Updates.cmd to retry. Unsigned installers are not code-signed. Live Windows task/updater testing is still needed.
