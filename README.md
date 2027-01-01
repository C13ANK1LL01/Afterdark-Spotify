# Afterdark Spotify
 
Unofficial Afterdark customization for Spotify on Windows 11 (Spicetify).
**v1.0.0** — 70 gaming themes, 50 F1 themes, 250 palettes and 250 original icons. 
No streaming or subscription bypass. Graphics are original fan-inspired artwork. No affiliation with Spotify, Netflix or game/racing brands.

## Installation

Download the versioned ZIP from [Releases](../../releases) and extract it. Follow [the package instructions](package/README.txt).

## Build from source

Requires Python 3 and Node.js. Run:
```sh
python -m pip install -r requirements.txt
python build.py
```
The generated ZIP and its extracted contents appear under `dist/`. The script validates generated icons, catalogue counts, JavaScript syntax and settings logic before packaging. Icon files are generated from source rather than committed as binaries.

## Status

Initial public test release. Live Spotify/Netflix integration and performance benchmarks have not been verified. See [test notes](package/TEST-REPORT.txt).
