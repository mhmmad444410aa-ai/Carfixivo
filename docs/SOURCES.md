# Rebuild source register
Previous Kenney template and resources are not used.
Toolbench Low-poly Vehicles Kit 1.0: https://toolbenchdev.com/gamedev/cc0-game-assets/low-poly-vehicles-kit/ — declares CC0, eleven vehicles with separate wheels and Paint surface. https://toolbenchdev.com/downloads/lowpoly-vehicles-kit-1.0.zip
Poly Haven CC0 panoramas: garage, workshop, university_workshop, industrial_workshop_foundry, sunset_jhbcentral. https://polyhaven.com/license — build-time API requests use a unique User-Agent and verify MD5 when supplied. No API calls in game.
The import script writes manifest and provenance hashes. External assets not downloaded in the chat; CI downloads and validates them. Original GDScript for garage, no upstream gameplay copied.
Quality gates: headless import, 11 car resources, five panorama resources, smoke interactions, signed APK, package ID, file digest. APK >100,000,000 bytes is a separate acceptance check after artifact upload. Not guaranteed by source asset sizes. Device testing and remaining commercial scope still pending.
