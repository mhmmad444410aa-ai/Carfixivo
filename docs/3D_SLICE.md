# Carfixivo – real 3D tyre service vertical slice

Replaces the rejected image-based implementation with a new interactive scene. A single tyre service is the quality target, not a completed game. The owner authorised choosing 3D if superior. No previous rejected vehicle or scene is used. The existing service-order logic remains available but is not yet wired into this slice.

## Sources
- Vuena, free-low-poly-toy-cars-cc0, pinned revision 833c8ed7b16431198b15ea0caef910a08014f1ef. Blue muscle car, independent named wheel nodes, CC0. https://github.com/Vuena/free-low-poly-toy-cars-cc0
- 3DAssets.dev, Salvage and Repair Workshop: bench, pegboard, ratchet. CC0, AI-generated meshes. https://3dassets.dev/packs/salvage-and-repair-workshop
- 3DAssets.dev, Survivor Vehicle Maintenance: brake disc hub. CC0, AI-generated mesh. https://3dassets.dev/packs/survivor-vehicle-maintenance
- Original level architecture, lighting, HUD and interaction code. No music. Reodesuxz garage assets were not added because their licence disallows redistribution of raw files.

## Implemented slice
Inspection by touching the actual wheel, automatic close camera, drag real ratchet to each bolt and hold, physically move the old wheel to the tray position, move independent replacement mesh onto hub, tighten each bolt. UI communicates progress and restarts only; does not substitute for repair actions. CI downloads and validates models, converts quantized GLB assets when necessary, launches the actual rendered game, exercises projected mesh positions and saves five real screenshots. No Android build until visual review. Current reward display is demonstrative; economy, full customer loop, localisation, sound effects, wash and driving are not integrated yet. No quality claim until actual image and device review.
