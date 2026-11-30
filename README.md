# New direction: external asset evaluation
Previous preview was visually rejected; none of its scenes, screenshots, cropped art, or mechanics is active in this branch. This branch intentionally has no APK workflow. The main branch is preserved for history.
 
## Verified source candidates
- Devil's Workshop: https://opengameart.org/content/2d-car-pack-0 — CC0, six vehicles and multiple views; direct zip from publisher page. 
- Unluck Studio: https://opengameart.org/content/side-view-cars-game-assets — CC0, side view cars and street props; direct zip.
- Grab3D Cozy Cars: https://grab3d.com/sprites/cozy-cars/ — CC0, 24 vehicles in 10 views; download ZIP directly, not old failed model API.
- NaiduHub: https://naiduhub.itch.io/realisticvehiclespack — 20 separate bodies/wheels, free for projects according to publisher. Not committed: direct download access and redistribution rights need review.
- Pixel-Brush: https://pixel-brush.itch.io/garage-tycoon-asset-pack — 470 sprites including props, parts, backgrounds, UI; commercial project use stated. Not committed: pixel art direction differs and download/redistribution need review.
 
CI independently downloads and inspects direct public CC0 ZIPs; reports failures per source and creates contact sheets from actual PNGs, not generated mockups. The runner does not publish the archives as an APK. An asset pack is not accepted merely because it downloads: select a unified art direction and require an actual engine vertical slice with a playable full service order.
 
## New gameplay
Choose a customer order, find faults through diagnosis, select the correct tools and parts, complete ordered repair operations, then run a three-checkpoint vehicle test and deliver to earn payment. Inventory consumption and replenishment matter. Four service orders and four repair types implemented as independent logic; no visual game yet. Reject incorrect tool/step, incomplete service and double rewards in tests.
 
Next implementation must use actual independent assets with consistent perspective, a real interactive scene, and device playtest. No promise of matching earlier concept art, no APK padding, no fabricated screenshots. This is a partial development branch, not a game release.
