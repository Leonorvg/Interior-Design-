# Atelier — 3D Room Designer

Browser-based interior design tool: trace a floor plan, extrude it into a
scaled 3D room, furnish and light it, then walk through and export a
proposal.

All 9 phases of the original build plan are complete - MVP done. See
"Status" below for what each phase added, or just run it and try it.

## Running it

No build step. Three.js is vendored locally under `vendor/three/` (no CDN
dependency, works offline). Because the app uses ES modules (`import`), it
must be served over `http://`, not opened as a `file://` URL.

```bash
cd Interior-Design-
python3 -m http.server 8000
# then open http://localhost:8000
```

Any static file server works (`npx serve`, VS Code "Live Server", etc.).

## Status

Building in phases per the project spec.

- **Phase 1 (done):** App shell (top bar, left/right panels, canvas, status
  bar), empty orbitable 3D viewport, JSON data model, undo/redo history.
- **Phase 2 (done):** Upload a floor plan image, see it as a semi-transparent
  underlay in the 2D editor (pan/zoom), draw a reference line and enter its
  real length to calibrate `scale.pixelsPerMeter`. Cursor coordinates and
  scale show in the status bar in the current unit system.
- **Phase 3 (done):** Wall tool (`W`) draws a chained polyline of walls with
  snap-to-grid (10cm), snap-to-existing-point (closes loops exactly), and
  snap-to-right-angle. Every wall shows a live dimension label. Select tool
  (`V`) picks a wall, drags its endpoints or its whole body, and the right
  panel lets you edit start/end/thickness/height numerically or delete it
  (Delete/Backspace). All of it is undoable.
- **Phase 4 (done):** The 3D view extrudes every wall into a real box (its
  own thickness/height) and finds closed loops in the wall graph to build a
  floor + ceiling for each enclosed room. Switching to 3D auto-frames the
  room. The ceiling is hidden by default in orbit view (so you can see
  inside an enclosed room from above) - toggle it with the "Ceiling"
  button in the top bar.
- **Phase 5 (done):** Door (`D`) and Window (`N`) tools place openings on a
  wall by clicking it; they snap to a sensible default size and won't
  overlap an existing opening. In 3D each wall is built as an extruded
  shape with a real hole cut for every opening (doors to the floor,
  windows floating at their sill height), not just a solid box. Openings
  are selectable/draggable-along-the-wall/editable/deletable in 2D just
  like walls, with their own inspector panel.
- **Phase 6 (done):** A categorized, searchable furniture catalog (Bedroom,
  Living, Work, Decor - 11 items) in the left panel. Drag an item onto the
  2D plan (or click it) to place it; each type renders as a parametric,
  recognizable Three.js shape (not just a box) in 3D. Select an item to
  move it (drag its body), rotate it (drag its handle, snaps near 15°
  increments), or edit position/rotation/dimensions/color exactly in the
  inspector - all reflected live in 3D, all undoable.
- **Phase 7 (done):** A Materials panel with a curated wall-paint palette (7
  colors + custom picker), 5 floor finishes (light/dark wood, tile, carpet,
  concrete - each a small procedurally-generated canvas texture, no image
  assets) and 3 ceiling tones. A Lighting panel drives the sun by
  azimuth/elevation/intensity (live preview while dragging, one undo step
  per completed adjustment) and lets you add/position/delete point-light
  lamps, each shown as a small glowing marker in 3D. Fixed a real bug found
  while building this: the floor mesh was mirrored across the Z axis
  (a sign slip in the old Shape+rotateX approach) and z-fighting with the
  world grid, so it never actually lined up with the walls or read as
  anything but a flat color - both are fixed by building the floor/ceiling
  geometry directly in world coordinates instead.
- **Phase 8 (done):** "Walk" in the top bar drops you into first-person mode
  at 1.6m eye height, starting at the room's center and facing it. Mouse
  looks around (via pointer lock - click Walk again or press Esc to leave),
  WASD/arrow keys move at a fixed speed parallel to the floor regardless of
  where you're looking, so looking up/down never makes you fly. Entering
  auto-shows the ceiling (the orbit view hides it deliberately, but you're
  meant to see it from inside).
- **Phase 9 (done):** Save writes the whole model to a `.json` file named
  after the project; Load reads one back (merged onto a fresh empty model,
  so an older/partial file still loads) and resets undo history, same as
  starting a new session. Export renders the current 3D view to a `.png`.
  A "List" button opens a furniture list for a proposal: grouped by
  item/dimensions/price into name, dimensions, quantity, price, and
  subtotal, with a running total and a "Export CSV" button (also added an
  optional Price field to the furniture inspector, since the data model
  didn't have one yet).

## Project structure

```
index.html        # app shell / layout
css/style.css      # design system
js/model.js         # data model (createEmptyModel)
js/store.js          # Store: state + undo/redo history
js/viewport3d.js      # Three.js scene, camera, lights, controls, sun, lamps
js/walkthrough.js      # first-person WASD + pointer-lock mouse look
js/editor2d.js          # 2D canvas: underlay image, pan/zoom, walls, calibration
js/roomBuilder.js         # extrudes walls/floor/ceiling into 3D from the model
js/materials.js            # curated wall/ceiling colors + procedural floor textures
js/furnitureCatalog.js       # catalog data + parametric 3D builders per item type
js/furnitureManager.js         # builds/updates the 3D furniture group from the model
js/main.js                        # wires DOM <-> store <-> viewport/editor/managers,
                                   # save/load, PNG export, furniture list
vendor/three/            # vendored Three.js r160 (module + OrbitControls + PointerLockControls)
```

## Known limitations / good next steps

- No CV-based extraction from the floor plan image (by design - see the
  spec's Scope section); tracing is manual.
- The wall graph only builds a floor/ceiling for simple closed loops
  (every vertex degree 2). A T-junction interior partition wall won't get
  a floor patch on its own; this covers the common single-room case well
  but not multi-room floor plans with dividing walls.
- No collision in walkthrough mode - you can walk through walls/furniture.
- Style presets, cost estimates, multi-variant comparison, an in-3D tape
  measure, and time-of-day sun animation are the spec's nice-to-haves and
  aren't built.
