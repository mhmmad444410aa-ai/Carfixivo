# Carfixivo — real 3D restoration (0.6.0 preview)

Restored the previously successful Godot 4.6 mesh-based implementation (two GLB vehicles, independent wheels, 3D repair, two-sided wash and progressive body paint). The 2.5D prototype remains in backup-2d-preview-2026-12-02, not in the active game. Native screen-touch routing is shared across all four scenes; mouse remains supported on desktop. The Android preview workflow tests projected 3D interactions, native touch navigation, paint persistence, and APK signatures before publishing an artifact. Device performance and visual quality require hands-on verification. This is a preview, not a commercial release. The original model import pipeline and existing icon are retained pending new art review.

## 0.6.1 — stability checkpoint
Restores saved paint in the showroom, commits vehicle selection only after save succeeds, cancels active touches on application pause or focus loss in all scenes, and adds regression checks for interrupted gestures and independent showroom paint. All existing mesh-render and Android export tests remain required. This is stage 1, not the full 20-item roadmap.

## 0.7.0 visual stage
Main menu open-front 3D workshop with modeled roller door, cabinets, shelves and lane markings; directional light shadows; stacked service rail and original depth UI skin; revised scalable launcher artwork. Existing repair, wash, paint and touch behavior is preserved. Visual acceptance and real-device frame rate remain to be checked after CI. The icon is original SVG art, not a claim of a 3D-rendered store asset.

## 0.7.1 — gameplay stage 3A
Original procedural mechanical sound effects for ratchet, tyre fitting, water and scrubbing; independent worn tyre material finish; exposed 3D brake disc and caliper; nearest projected bolt selection and tool reset; adjusted wash and paint visuals. Tests check tyre material, brake visibility and water sound start/stop. Polishing and scratch repair are reserved for stage 3B after this build succeeds. No music; no conversion to 2D.

## 0.7.2 — gameplay stage 3B
Independent 3D detailing service using ray-projected scratch meshes on eligible body panels, a modeled rotary tool, gradual two-step sanding and polishing on both sides, original tool sound, interruption safety and a fifth menu button. CI checks rendered scratches, progressive removal, stage order, audio shutoff and both vehicle variants; existing tests remain mandatory. The service is a standalone preview and does not yet connect to the planned career progression.

## 0.8.0 — career stage 4A
40 sequentially unlocked service orders with one to four required services and two currently approved vehicles; offline atomic career saves, virtual coins paid once per completed order, dedicated touch-enabled order board, and completion hooks in all four existing 3D services. Free play remains available. These are combinations of existing service types, not 40 distinct environments. Six additional vehicle models, battery/oil, driving and shop upgrades are later 4B+ work, not included here.

## 0.8.1 — career stage 4B
Permanent offline shop with four purchasable showroom upgrades: LED lighting, premium cabinet, lift and compressor. Prices and ownership persist atomically with career progress and no duplicate charges. Upgrades add actual 3D geometry or lighting to the main showroom; they do not alter service difficulty. Regression tests cover purchases, reload and touch UI. No real-money purchases. Vehicle expansion and new mechanical services remain outstanding.

## 0.8.2 — fleet expansion
Six original procedural 3D vehicle models (hatch, SUV, pickup, van, sedan, roadster) alongside the two approved external GLBs. Independent wheels, separate paintable body, glazing and trim; all eight selectable in free play. Existing career order mapping is preserved for save compatibility. New vehicle service tests are mandatory before Android export. New models are stylised authored geometry, not externally sourced production models.

### 0.8.2 renderer fix
Procedural primitives are baked into ArrayMesh resources with explicit surface-owned base materials; the replacement wheel owns its copied mesh resources. This addresses the GLES3 null-material diagnostics observed after the first successful new-vehicle repair simulation. Fleet checks now require valid base and active materials. No existing render or gameplay gate is removed.
