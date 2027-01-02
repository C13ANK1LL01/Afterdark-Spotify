# Realistic original icon art (v1)

Ten original rendered 5×5 icon atlases, each 960×960 RGBA WebP, with 192×192 cells. The tiles are individual miniature scenes/objects, not a common recoloured logo. IDs 001–025 use `sheet-01.webp`, IDs 026–050 use `sheet-02.webp`, and so on through IDs 226–250. Within each sheet, the ID order is left to right, top to bottom. The catalogue names, categories, palette colors and IDs have not changed. All artwork is bundled at build time; no external image requests are required by Spotify. The artwork is original imagery based on generic visual concepts, not official game, racing-team or Spotify assets.

`catalog.icon` extracts the matching tile. `build.py` creates the Windows ICO with multiple resolutions, PNG and small WebP in-app preview from that same source. Transparent margins are preserved for Windows display.
