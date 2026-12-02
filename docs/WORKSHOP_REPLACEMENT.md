# Workshop replacement – Tevy assets
Replaces the previous block-based room with Tevy's complete Car Workshop v2, two-post lift v1, and tool chest / bench v1 (all CC0). The pinned publisher GLB URLs and named moving parts are checked in tools/import_3d_slice.py. Source pages:
- https://tevy.dev/models/workshop-building
- https://tevy.dev/models/two-post-lift
- https://tevy.dev/models/tool-chest-bench
Original building geometry and its textures are kept. Roller doors open via scale. The adjacent lift is decorative for this iteration, not yet a functioning lift. Current vehicle, ratchet, hub and tested repair state machine retained. Cameras and lights adjusted for the interior; the actual layout and visual quality must be verified against the rendered shots. The build performs geometry decompression and dequantization before Godot imports the assets. No paid assets purchased. No APK issued: current milestone is workshop visual and tyre-repair regression validation. CI produces six genuine screenshots and a combined contact sheet; failures should not be treated as visual approval.
