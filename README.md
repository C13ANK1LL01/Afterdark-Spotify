# Afterdark Spotify
 
Unofficial Afterdark customization for Spotify on Windows 11 (Spicetify).
**v1.0.1** — 70 gaming themes, 50 F1 themes, 250 palettes and 250 original icons. 
No streaming or subscription bypass. Graphics are original fan-inspired artwork. No affiliation with Spotify, Netflix or game/racing brands.

## Installation

Download the **Setup.exe** from [Releases](../../releases) and run it. The ZIP remains available for manual installation. Windows installers are unsigned. The setup fetches missing Spotify/Spicetify prerequisites through Windows Package Manager; fresh Spotify sign-in requires the user. Follow [the package instructions](package/README.txt).

## Build from source

Requires Python 3 and Node.js. Run:
```sh
python -m pip install -r requirements.txt
python build.py
```
The generated ZIP and its extracted contents appear under `dist/`. The script validates generated icons, catalogue counts, JavaScript syntax and settings logic before packaging. Icon files are generated from source rather than committed as binaries.

## Status

Initial public test release. Live Spotify/Netflix integration and performance benchmarks have not been verified. See [test notes](package/TEST-REPORT.txt).
