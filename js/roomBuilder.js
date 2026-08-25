// Builds the 3D room (walls, floor, ceiling) from the model's wall list.
// World mapping: 2D plan (x, y) in meters -> 3D (x, 0, y), with height
// extruded along +Y. Floor/ceiling shapes come from closed loops found in
// the wall graph (walls sharing exact endpoints, from Phase 3's point
// snapping); walls that aren't part of a closed loop still render as
// walls, they just don't get a floor/ceiling patch.

import * as THREE from "three";
import { buildFloorMaterial, buildWallMaterial } from "./materials.js";

const WALL_COLOR = "#d9d2c2";
const CEILING_COLOR = "#f6f3ec";
const DEFAULT_FLOOR_KEY = "wood-light";

function keyOf(point) {
  return `${point[0].toFixed(4)},${point[1].toFixed(4)}`;
}

// Finds simple closed polygons in the wall graph: connected components
// where every vertex has exactly two incident walls form one cycle each
// (a connected 2-regular graph is always a single simple cycle).
export function findClosedLoops(walls) {
  const adjacency = new Map(); // key -> [{ to, wallId }]
  const pointOf = new Map(); // key -> [x,y]

  for (const wall of walls) {
    const aKey = keyOf(wall.start);
    const bKey = keyOf(wall.end);
    if (aKey === bKey) continue; // zero-length wall, ignore
    pointOf.set(aKey, wall.start);
    pointOf.set(bKey, wall.end);
    if (!adjacency.has(aKey)) adjacency.set(aKey, []);
    if (!adjacency.has(bKey)) adjacency.set(bKey, []);
    adjacency.get(aKey).push({ to: bKey, wallId: wall.id });
    adjacency.get(bKey).push({ to: aKey, wallId: wall.id });
  }

  const visited = new Set();
  const loops = [];

  for (const startKey of adjacency.keys()) {
    if (visited.has(startKey)) continue;

    const component = new Set([startKey]);
    const stack = [startKey];
    while (stack.length) {
      const k = stack.pop();
      for (const edge of adjacency.get(k)) {
        if (!component.has(edge.to)) {
          component.add(edge.to);
          stack.push(edge.to);
        }
      }
    }
    for (const k of component) visited.add(k);

    const isSimpleCycle = component.size >= 3 && [...component].every((k) => adjacency.get(k).length === 2);
    if (!isSimpleCycle) continue;

    const loopKeys = [];
    let current = startKey;
    let prevKey = null;
    do {
      loopKeys.push(current);
      const edges = adjacency.get(current);
      const nextEdge = edges[0].to === prevKey ? edges[1] : edges[0];
      prevKey = current;
      current = nextEdge.to;
    } while (current !== startKey && loopKeys.length <= component.size);

    if (loopKeys.length === component.size) {
      loops.push({
        points: loopKeys.map((k) => pointOf.get(k)),
        wallIds: [...new Set(loopKeys.flatMap((k) => adjacency.get(k).map((e) => e.wallId)))],
      });
    }
  }

  return loops;
}

export class RoomBuilder {
  constructor(scene) {
    this.scene = scene;
    this.group = new THREE.Group();
    this.group.name = "room";
    scene.add(this.group);

    this.wallMaterial = buildWallMaterial(WALL_COLOR, "");
    this._wallColor = WALL_COLOR;
    this._wallPattern = "";
    this.ceilingMaterial = new THREE.MeshStandardMaterial({ color: CEILING_COLOR, roughness: 0.95, side: THREE.DoubleSide });
    this._floorKey = null;
    this.floorMaterial = null; // built lazily once we know the room's footprint size

    // Hidden by default: an orbit camera above an enclosed room mostly
    // just sees the ceiling's exterior. Walkthrough mode (Phase 8) turns
    // this on since from inside you're meant to see it overhead.
    this.ceilingVisible = false;
  }

  setCeilingVisible(visible) {
    this.ceilingVisible = visible;
    for (const child of this.group.children) {
      if (child.userData.isCeiling) child.visible = visible;
    }
  }

  update(model) {
    this._clear();
    this._applyMaterials(model.materials);

    for (const wall of model.walls) {
      const openings = model.openings.filter((o) => o.wallId === wall.id);
      const mesh = this._buildWallMesh(wall, openings);
      if (mesh) this.group.add(mesh);
    }

    const loops = findClosedLoops(model.walls);
    for (const loop of loops) {
      const heights = loop.wallIds
        .map((id) => model.walls.find((w) => w.id === id)?.height)
        .filter((h) => typeof h === "number");
      const ceilingHeight = heights.length ? Math.min(...heights) : 2.6;
      this.group.add(this._buildFloor(loop.points));
      this.group.add(this._buildCeiling(loop.points, ceilingHeight));
    }
  }

  _applyMaterials(materials) {
    const wallColor = materials?.walls || WALL_COLOR;
    const wallPattern = materials?.wallPattern || "";
    const wallCustomImage = materials?.wallCustomImage || "";
    const wallPatternScale = materials?.wallPatternScale || 1;
    if (
      wallColor !== this._wallColor ||
      wallPattern !== this._wallPattern ||
      wallCustomImage !== this._wallCustomImage ||
      wallPatternScale !== this._wallPatternScale
    ) {
      this._wallColor = wallColor;
      this._wallPattern = wallPattern;
      this._wallCustomImage = wallCustomImage;
      this._wallPatternScale = wallPatternScale;
      this.wallMaterial.map?.dispose();
      this.wallMaterial.dispose();
      this.wallMaterial = buildWallMaterial(wallColor, wallPattern, wallCustomImage, wallPatternScale);
    }
    this.ceilingMaterial.color.set(materials?.ceiling || CEILING_COLOR);

    const floorKey = materials?.floor || DEFAULT_FLOOR_KEY;
    if (floorKey !== this._floorKey) {
      this._floorKey = floorKey;
      this.floorMaterial?.map?.dispose();
      this.floorMaterial?.dispose();
      this.floorMaterial = buildFloorMaterial(floorKey);
    }
  }

  // Builds the wall as an extruded 2D shape (length x height, in the wall's
  // own local plane) with a rectangular hole cut for each door/window, then
  // extrudes it by the wall's thickness. A wall with no openings just gets
  // an extruded plain rectangle - same code path either way.
  _buildWallMesh(wall, openings) {
    const dx = wall.end[0] - wall.start[0];
    const dy = wall.end[1] - wall.start[1];
    const length = Math.hypot(dx, dy);
    if (length < 1e-6) return null;

    const half = length / 2;
    const shape = new THREE.Shape();
    shape.moveTo(-half, 0);
    shape.lineTo(half, 0);
    shape.lineTo(half, wall.height);
    shape.lineTo(-half, wall.height);
    shape.closePath();

    for (const opening of openings) {
      const centerU = -half + opening.position * length;
      const halfW = opening.width / 2;
      const loU = Math.max(-half, centerU - halfW);
      const hiU = Math.min(half, centerU + halfW);
      const sill = opening.sill || 0;
      const loV = Math.max(0, sill);
      const hiV = Math.min(wall.height, sill + opening.height);
      if (hiU <= loU || hiV <= loV) continue;

      const hole = new THREE.Path();
      hole.moveTo(loU, loV);
      hole.lineTo(hiU, loV);
      hole.lineTo(hiU, hiV);
      hole.lineTo(loU, hiV);
      hole.closePath();
      shape.holes.push(hole);
    }

    const geometry = new THREE.ExtrudeGeometry(shape, { depth: wall.thickness, bevelEnabled: false });
    geometry.translate(0, 0, -wall.thickness / 2);
    geometry.computeVertexNormals();

    const mesh = new THREE.Mesh(geometry, this.wallMaterial);
    mesh.position.set((wall.start[0] + wall.end[0]) / 2, 0, (wall.start[1] + wall.end[1]) / 2);
    mesh.rotation.y = -Math.atan2(dy, dx);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    return mesh;
  }

  // Builds a flat horizontal polygon directly in world (x, y, z) - no
  // Shape+rotateX round trip, which flips the loop's Z sign for one of the
  // two rotation directions and silently mirrors the mesh away from the
  // walls it's supposed to match. UVs are set to (x, z) directly, in
  // meters, matching how buildFloorMaterial's repeat is scaled.
  _horizontalPolygon(points, y, faceUp) {
    const vector2s = points.map(([x, z]) => new THREE.Vector2(x, z));
    const triangles = THREE.ShapeUtils.triangulateShape(vector2s, []);
    const positions = [];
    const uvs = [];
    for (const [x, z] of points) {
      positions.push(x, y, z);
      uvs.push(x, z);
    }
    const indices = [];
    for (const [a, b, c] of triangles) {
      if (faceUp) indices.push(a, c, b);
      else indices.push(a, b, c);
    }
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute("position", new THREE.Float32BufferAttribute(positions, 3));
    geometry.setAttribute("uv", new THREE.Float32BufferAttribute(uvs, 2));
    geometry.setIndex(indices);
    geometry.computeVertexNormals();
    return geometry;
  }

  _buildFloor(points) {
    // Slightly above y=0 to avoid z-fighting with the viewport's world grid,
    // which sits exactly at y=0.
    const geometry = this._horizontalPolygon(points, 0.003, true);
    const mesh = new THREE.Mesh(geometry, this.floorMaterial);
    mesh.receiveShadow = true;
    return mesh;
  }

  _buildCeiling(points, height) {
    const geometry = this._horizontalPolygon(points, height, false);
    const mesh = new THREE.Mesh(geometry, this.ceilingMaterial);
    mesh.receiveShadow = true;
    mesh.visible = this.ceilingVisible;
    mesh.userData.isCeiling = true;
    return mesh;
  }

  _clear() {
    for (const child of [...this.group.children]) {
      child.geometry?.dispose();
      this.group.remove(child);
    }
  }
}
