// 2D floor-plan editor: underlay image + scale calibration (Phase 2), wall
// drawing/editing (Phase 3), door/window placement (Phase 5). Renders from
// the model; all mutations are reported back to the caller via callbacks so
// this module never touches the store directly - main.js owns that.
//
// Coordinate system: world (0,0) = image pixel (0,0), 1 world unit = 1
// meter, always - independent of the metric/imperial display toggle.

const ASSUMED_PIXELS_PER_METER = 100; // only used before calibration, for framing
const METERS_PER_FOOT = 0.3048;
const GRID_STEP = 0.1; // meters - grid snap granularity
const POINT_SNAP_PX = 12; // screen px radius for snapping to existing wall points
const RIGHT_ANGLE_SNAP_DEG = 6;
const WALL_HIT_PX = 8;
const ENDPOINT_HANDLE_PX = 6;

const OPENING_DEFAULTS = {
  door: { width: 0.9, height: 2.1, sill: 0 },
  window: { width: 1.2, height: 1.2, sill: 0.9 },
};

const ROTATE_HANDLE_OFFSET = 0.3; // meters beyond the item's front edge
const ROTATE_HANDLE_PX = 6;
const ROTATE_SNAP_DEG = 3;

function dist(a, b) {
  return Math.hypot(a.x - b.x, a.y - b.y);
}

function closestPointOnSegment(p, a, b) {
  const abx = b.x - a.x;
  const aby = b.y - a.y;
  const lenSq = abx * abx + aby * aby;
  let t = lenSq === 0 ? 0 : ((p.x - a.x) * abx + (p.y - a.y) * aby) / lenSq;
  t = Math.max(0, Math.min(1, t));
  return { x: a.x + abx * t, y: a.y + aby * t, t };
}

function roundTo(value, step) {
  return Math.round(value / step) * step;
}

function sameElement(a, b) {
  return !!a && !!b && a.kind === b.kind && a.id === b.id;
}

export class Editor2D {
  constructor(canvas, callbacks = {}) {
    this.canvas = canvas;
    this.ctx = canvas.getContext("2d");
    this.callbacks = {
      onPointerMove: () => {},
      onCalibrationPoints: () => {},
      onWallSegmentAdded: () => {},
      onWallUpdate: () => {},
      onOpeningAdded: () => {},
      onOpeningUpdate: () => {},
      onFurnitureDropped: () => {},
      onFurnitureUpdate: () => {},
      onSelectionChange: () => {},
      ...callbacks,
    };

    this.model = null;
    this.image = null;
    this._imageSrc = null;

    this.camera = { offsetX: 0, offsetY: 0, zoom: 150 }; // zoom = screen px per world meter
    this.tool = "select"; // "select" | "calibrate" | "wall" | "door" | "window"

    this.calibrationPoints = [];
    this._wallChainLast = null; // world point or null
    this._wallHover = null; // snapped preview point while drawing

    this.selectedElement = null; // { kind: "wall" | "opening" | "furniture", id } | null
    this._dragEndpoint = null; // { wallId, which, current: {x,y} }
    this._dragWholeWall = null; // { wallId, startMouseWorld, origStart, origEnd, current: {start,end} }
    this._dragOpening = null; // { openingId, wallId, current: position (0..1) }
    this._dragFurniture = null; // { id, mode: "move" | "rotate", startMouseWorld, origPosition, origRotation, current: {position, rotation} }
    this._snapIndicator = null; // world point currently being point-snapped to, for visual feedback

    this._isPanning = false;
    this._panStart = null;
    this._activePointers = new Map(); // touch pointerId -> {x, y} (client coords), for pinch-zoom
    this._pinch = null; // { lastDist, lastMid: canvas point } while two touch pointers are down
    this._resizeObserver = new ResizeObserver(() => this._handleResize());
    this._resizeObserver.observe(canvas.parentElement);

    canvas.addEventListener("wheel", this._onWheel.bind(this), { passive: false });
    canvas.addEventListener("pointerdown", this._onPointerDown.bind(this));
    canvas.addEventListener("dblclick", this._onDblClick.bind(this));
    canvas.addEventListener("contextmenu", this._onContextMenu.bind(this));
    canvas.addEventListener("dragover", this._onDragOver.bind(this));
    canvas.addEventListener("drop", this._onDrop.bind(this));
    window.addEventListener("pointermove", this._onPointerMove.bind(this));
    window.addEventListener("pointerup", this._onPointerUp.bind(this));
    window.addEventListener("pointercancel", this._onPointerUp.bind(this));

    this._handleResize();
  }

  // --- public API ---------------------------------------------------

  setModel(model) {
    const prevSrc = this._imageSrc;
    this.model = model;
    if (model.floorplanImage !== this._imageSrc) {
      this._imageSrc = model.floorplanImage;
      if (model.floorplanImage) {
        const img = new Image();
        img.onload = () => {
          this.image = img;
          if (!prevSrc) this._fitToView();
          this.render();
        };
        img.src = model.floorplanImage;
      } else {
        this.image = null;
      }
    }
    if (this.selectedElement) {
      const lookup = { wall: model.walls, opening: model.openings, furniture: model.furniture };
      const stillExists = lookup[this.selectedElement.kind]?.some((el) => el.id === this.selectedElement.id);
      if (!stillExists) {
        this.selectedElement = null;
        this.callbacks.onSelectionChange(null);
      }
    }
    this.render();
  }

  setTool(tool) {
    this.tool = tool;
    this.calibrationPoints = [];
    this._wallChainLast = null;
    this._wallHover = null;
    this.canvas.classList.toggle("is-calibrating", tool === "calibrate");
    this.canvas.classList.toggle("is-drawing", tool === "wall" || tool === "door" || tool === "window");
    if (tool !== "select") {
      this.selectedElement = null;
      this.callbacks.onSelectionChange(null);
    }
    this.render();
  }

  startCalibration() {
    this.setTool("calibrate");
  }

  exitCalibration() {
    this.setTool("select");
  }

  cancelActiveDraw() {
    this._wallChainLast = null;
    this._wallHover = null;
    this.render();
  }

  clearSelection() {
    if (!this.selectedElement) return;
    this.selectedElement = null;
    this.callbacks.onSelectionChange(null);
    this.render();
  }

  displayPixelsPerMeter() {
    const calibrated = this.model?.scale?.pixelsPerMeter;
    return calibrated && calibrated > 0 ? calibrated : ASSUMED_PIXELS_PER_METER;
  }

  resize() {
    this._handleResize();
  }

  // --- coordinate transforms -----------------------------------------

  screenToWorld(sx, sy) {
    return {
      x: (sx - this.camera.offsetX) / this.camera.zoom,
      y: (sy - this.camera.offsetY) / this.camera.zoom,
    };
  }

  worldToScreen(wx, wy) {
    return {
      x: wx * this.camera.zoom + this.camera.offsetX,
      y: wy * this.camera.zoom + this.camera.offsetY,
    };
  }

  worldToImagePx(wx, wy) {
    const ppm = this.displayPixelsPerMeter();
    return { x: wx * ppm, y: wy * ppm };
  }

  worldDistancePerScreenPx() {
    return 1 / this.camera.zoom;
  }

  // --- snapping ----------------------------------------------------------

  // Finds the nearest existing wall endpoint (across all walls, or excluding
  // one specific endpoint being dragged) within screen-pixel radius.
  _findPointSnap(rawWorld, excludeKey) {
    if (!this.model) return null;
    let best = null;
    let bestScreenDist = Infinity;
    const rawScreen = this.worldToScreen(rawWorld.x, rawWorld.y);
    for (const wall of this.model.walls) {
      for (const which of ["start", "end"]) {
        const key = `${wall.id}:${which}`;
        if (key === excludeKey) continue;
        const pt = { x: wall[which][0], y: wall[which][1] };
        const screen = this.worldToScreen(pt.x, pt.y);
        const d = dist(rawScreen, screen);
        if (d < bestScreenDist) {
          bestScreenDist = d;
          best = pt;
        }
      }
    }
    return bestScreenDist <= POINT_SNAP_PX ? best : null;
  }

  // Combines point-snap, right-angle-snap (relative to a reference point,
  // e.g. the previous chain point or a wall's other endpoint), and grid snap.
  _snapPoint(rawWorld, { reference = null, excludeKey = null } = {}) {
    const pointSnap = this._findPointSnap(rawWorld, excludeKey);
    if (pointSnap) {
      this._snapIndicator = pointSnap;
      return pointSnap;
    }
    this._snapIndicator = null;

    if (reference) {
      const dx = rawWorld.x - reference.x;
      const dy = rawWorld.y - reference.y;
      const angleDeg = (Math.atan2(dy, dx) * 180) / Math.PI;
      const nearestAxis = Math.round(angleDeg / 90) * 90;
      const angleDiff = Math.abs(((angleDeg - nearestAxis + 180) % 360) - 180);
      if (angleDiff <= RIGHT_ANGLE_SNAP_DEG) {
        const rad = (nearestAxis * Math.PI) / 180;
        const length = Math.hypot(dx, dy);
        const snappedLength = roundTo(length, GRID_STEP);
        return {
          x: reference.x + Math.cos(rad) * snappedLength,
          y: reference.y + Math.sin(rad) * snappedLength,
        };
      }
    }

    return { x: roundTo(rawWorld.x, GRID_STEP), y: roundTo(rawWorld.y, GRID_STEP) };
  }

  // --- openings: geometry helpers -----------------------------------------

  _wallLength(wall) {
    return dist({ x: wall.start[0], y: wall.start[1] }, { x: wall.end[0], y: wall.end[1] });
  }

  _effectiveOpeningPosition(opening) {
    if (this._dragOpening && this._dragOpening.openingId === opening.id) return this._dragOpening.current;
    return opening.position;
  }

  _openingsOverlap(wallId, t, width, wallLength, excludeOpeningId) {
    const halfFrac = wallLength > 0 ? width / 2 / wallLength : 0;
    const newMin = t - halfFrac;
    const newMax = t + halfFrac;
    return this.model.openings.some((o) => {
      if (o.wallId !== wallId || o.id === excludeOpeningId) return false;
      const oHalfFrac = wallLength > 0 ? o.width / 2 / wallLength : 0;
      const oMin = o.position - oHalfFrac;
      const oMax = o.position + oHalfFrac;
      return newMin < oMax && oMin < newMax;
    });
  }

  _openingAtPoint(world) {
    if (!this.model) return null;
    const marginWorld = WALL_HIT_PX / this.camera.zoom;
    let best = null;
    let bestDist = Infinity;
    for (const opening of this.model.openings) {
      const wall = this.model.walls.find((w) => w.id === opening.wallId);
      if (!wall) continue;
      const a = { x: wall.start[0], y: wall.start[1] };
      const b = { x: wall.end[0], y: wall.end[1] };
      const length = this._wallLength(wall);
      if (length < 1e-6) continue;
      const dirX = (b.x - a.x) / length;
      const dirY = (b.y - a.y) / length;
      const perpX = -dirY;
      const perpY = dirX;
      const t = this._effectiveOpeningPosition(opening);
      const center = { x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t };
      const rel = { x: world.x - center.x, y: world.y - center.y };
      const along = rel.x * dirX + rel.y * dirY;
      const across = rel.x * perpX + rel.y * perpY;
      const halfWidth = opening.width / 2;
      const halfThickness = wall.thickness / 2;
      if (Math.abs(along) <= halfWidth + marginWorld && Math.abs(across) <= halfThickness + marginWorld) {
        const d = Math.abs(across);
        if (d < bestDist) {
          bestDist = d;
          best = opening;
        }
      }
    }
    return best;
  }

  // --- furniture: geometry helpers ----------------------------------------

  _effectiveFurniture(item) {
    if (this._dragFurniture && this._dragFurniture.id === item.id) return this._dragFurniture.current;
    return { position: { x: item.position[0], y: item.position[1] }, rotation: item.rotation };
  }

  // Local-space rectangle corners (before rotation/translation): X = width,
  // Y = depth, matching dimensions[0]/[1].
  _furnitureCorners(item, position, rotation) {
    const hw = item.dimensions[0] / 2;
    const hd = item.dimensions[1] / 2;
    const cos = Math.cos(rotation);
    const sin = Math.sin(rotation);
    const local = [
      { x: -hw, y: -hd },
      { x: hw, y: -hd },
      { x: hw, y: hd },
      { x: -hw, y: hd },
    ];
    return local.map((p) => ({
      x: position.x + p.x * cos - p.y * sin,
      y: position.y + p.x * sin + p.y * cos,
    }));
  }

  _rotateHandleWorld(item, position, rotation) {
    const hd = item.dimensions[1] / 2 + ROTATE_HANDLE_OFFSET;
    const cos = Math.cos(rotation);
    const sin = Math.sin(rotation);
    return { x: position.x - hd * sin, y: position.y + hd * cos };
  }

  _furnitureAtPoint(world) {
    if (!this.model) return null;
    for (let i = this.model.furniture.length - 1; i >= 0; i--) {
      const item = this.model.furniture[i];
      const { position, rotation } = this._effectiveFurniture(item);
      const cos = Math.cos(-rotation);
      const sin = Math.sin(-rotation);
      const dx = world.x - position.x;
      const dy = world.y - position.y;
      const localX = dx * cos - dy * sin;
      const localY = dx * sin + dy * cos;
      if (Math.abs(localX) <= item.dimensions[0] / 2 && Math.abs(localY) <= item.dimensions[1] / 2) {
        return item;
      }
    }
    return null;
  }

  // --- rendering -------------------------------------------------------

  render() {
    const { ctx, canvas } = this;
    const dpr = window.devicePixelRatio || 1;
    ctx.save();
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, canvas.clientWidth, canvas.clientHeight);

    this._drawWorldGrid();
    if (this.image) this._drawUnderlay();
    this._drawWalls();
    this._drawOpenings();
    this._drawFurnitureItems();
    if (this.tool === "wall") this._drawWallDraft();
    if (this.tool === "calibrate") this._drawCalibrationLine();
    if (this._snapIndicator && this.tool !== "select") this._drawSnapIndicator();

    ctx.restore();
  }

  _drawWorldGrid() {
    const { ctx, canvas } = this;
    const w = canvas.clientWidth;
    const h = canvas.clientHeight;
    ctx.fillStyle = "#f2efe8";
    ctx.fillRect(0, 0, w, h);

    if (this.camera.zoom < 20) return;
    const step = 1;
    const topLeft = this.screenToWorld(0, 0);
    const bottomRight = this.screenToWorld(w, h);

    ctx.strokeStyle = "#e2dccf";
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let x = Math.floor(topLeft.x / step) * step; x <= bottomRight.x; x += step) {
      const sx = this.worldToScreen(x, 0).x;
      ctx.moveTo(sx, 0);
      ctx.lineTo(sx, h);
    }
    for (let y = Math.floor(topLeft.y / step) * step; y <= bottomRight.y; y += step) {
      const sy = this.worldToScreen(0, y).y;
      ctx.moveTo(0, sy);
      ctx.lineTo(w, sy);
    }
    ctx.stroke();

    const origin = this.worldToScreen(0, 0);
    ctx.strokeStyle = "#c7bfae";
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(origin.x - 8, origin.y);
    ctx.lineTo(origin.x + 8, origin.y);
    ctx.moveTo(origin.x, origin.y - 8);
    ctx.lineTo(origin.x, origin.y + 8);
    ctx.stroke();
  }

  _drawUnderlay() {
    const { ctx, image } = this;
    const ppm = this.displayPixelsPerMeter();
    const topLeft = this.worldToScreen(0, 0);
    const scale = this.camera.zoom / ppm;
    ctx.globalAlpha = 0.55;
    ctx.drawImage(image, topLeft.x, topLeft.y, image.width * scale, image.height * scale);
    ctx.globalAlpha = 1;
  }

  _effectiveWallGeometry(wall) {
    if (this._dragEndpoint && this._dragEndpoint.wallId === wall.id) {
      const p = this._dragEndpoint.current;
      return {
        start: this._dragEndpoint.which === "start" ? p : { x: wall.start[0], y: wall.start[1] },
        end: this._dragEndpoint.which === "end" ? p : { x: wall.end[0], y: wall.end[1] },
      };
    }
    if (this._dragWholeWall && this._dragWholeWall.wallId === wall.id) {
      return this._dragWholeWall.current;
    }
    return { start: { x: wall.start[0], y: wall.start[1] }, end: { x: wall.end[0], y: wall.end[1] } };
  }

  _formatLength(meters) {
    const units = this.model?.project?.units || "metric";
    return units === "metric" ? `${meters.toFixed(2)} m` : `${(meters / METERS_PER_FOOT).toFixed(2)} ft`;
  }

  _drawWalls() {
    if (!this.model) return;
    for (const wall of this.model.walls) {
      const { start, end } = this._effectiveWallGeometry(wall);
      const isSelected = sameElement(this.selectedElement, { kind: "wall", id: wall.id });
      this._drawWallSegment(start, end, wall.thickness, isSelected);
      this._drawDimensionLabel(start, end);
      if (isSelected) this._drawEndpointHandles(start, end);
    }
  }

  _drawWallSegment(start, end, thickness, selected) {
    const { ctx } = this;
    const s = this.worldToScreen(start.x, start.y);
    const e = this.worldToScreen(end.x, end.y);
    const dx = e.x - s.x;
    const dy = e.y - s.y;
    const len = Math.hypot(dx, dy) || 1;
    const nx = (-dy / len) * (thickness * this.camera.zoom) / 2;
    const ny = (dx / len) * (thickness * this.camera.zoom) / 2;

    ctx.beginPath();
    ctx.moveTo(s.x + nx, s.y + ny);
    ctx.lineTo(e.x + nx, e.y + ny);
    ctx.lineTo(e.x - nx, e.y - ny);
    ctx.lineTo(s.x - nx, s.y - ny);
    ctx.closePath();
    ctx.fillStyle = selected ? "#3c6e5e" : "#46423c";
    ctx.fill();
    if (selected) {
      ctx.strokeStyle = "#2c5346";
      ctx.lineWidth = 2;
      ctx.stroke();
    }
  }

  _drawEndpointHandles(start, end) {
    const { ctx } = this;
    for (const p of [start, end]) {
      const s = this.worldToScreen(p.x, p.y);
      ctx.beginPath();
      ctx.arc(s.x, s.y, ENDPOINT_HANDLE_PX, 0, Math.PI * 2);
      ctx.fillStyle = "#fff";
      ctx.fill();
      ctx.strokeStyle = "#2c5346";
      ctx.lineWidth = 2;
      ctx.stroke();
    }
  }

  _drawDimensionLabel(start, end) {
    const { ctx } = this;
    const lengthMeters = dist(start, end);
    if (lengthMeters < 0.01) return;
    const s = this.worldToScreen(start.x, start.y);
    const e = this.worldToScreen(end.x, end.y);
    const mid = { x: (s.x + e.x) / 2, y: (s.y + e.y) / 2 };
    const dx = e.x - s.x;
    const dy = e.y - s.y;
    const len = Math.hypot(dx, dy) || 1;
    const offset = 16;
    const nx = (-dy / len) * offset;
    const ny = (dx / len) * offset;
    const labelPos = { x: mid.x + nx, y: mid.y + ny };

    const text = this._formatLength(lengthMeters);
    ctx.font = "600 11px -apple-system, sans-serif";
    const textWidth = ctx.measureText(text).width;
    const padX = 5;
    const padY = 3;
    ctx.fillStyle = "rgba(250, 248, 244, 0.92)";
    ctx.fillRect(labelPos.x - textWidth / 2 - padX, labelPos.y - 7 - padY, textWidth + padX * 2, 14 + padY * 2 - 6);
    ctx.fillStyle = "#1c1a17";
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.fillText(text, labelPos.x, labelPos.y);
  }

  _drawWallDraft() {
    const { ctx } = this;
    if (this._wallChainLast && this._wallHover) {
      const s = this.worldToScreen(this._wallChainLast.x, this._wallChainLast.y);
      const h = this.worldToScreen(this._wallHover.x, this._wallHover.y);
      ctx.beginPath();
      ctx.moveTo(s.x, s.y);
      ctx.lineTo(h.x, h.y);
      ctx.strokeStyle = "#3c6e5e";
      ctx.lineWidth = 3;
      ctx.setLineDash([7, 5]);
      ctx.stroke();
      ctx.setLineDash([]);
      this._drawDimensionLabel(this._wallChainLast, this._wallHover);
    }
    if (this._wallChainLast) {
      const s = this.worldToScreen(this._wallChainLast.x, this._wallChainLast.y);
      ctx.beginPath();
      ctx.arc(s.x, s.y, 5, 0, Math.PI * 2);
      ctx.fillStyle = "#3c6e5e";
      ctx.fill();
    }
  }

  _drawCalibrationLine() {
    const { ctx } = this;
    const points = this.calibrationPoints.map((p) => this.worldToScreen(p.x, p.y));
    for (const p of points) {
      ctx.beginPath();
      ctx.arc(p.x, p.y, 5, 0, Math.PI * 2);
      ctx.fillStyle = "#3c6e5e";
      ctx.fill();
      ctx.strokeStyle = "#fff";
      ctx.lineWidth = 2;
      ctx.stroke();
    }
    if (points.length === 2) {
      ctx.beginPath();
      ctx.moveTo(points[0].x, points[0].y);
      ctx.lineTo(points[1].x, points[1].y);
      ctx.strokeStyle = "#3c6e5e";
      ctx.lineWidth = 2;
      ctx.setLineDash([6, 4]);
      ctx.stroke();
      ctx.setLineDash([]);
    }
  }

  _drawSnapIndicator() {
    const { ctx } = this;
    const s = this.worldToScreen(this._snapIndicator.x, this._snapIndicator.y);
    ctx.beginPath();
    ctx.arc(s.x, s.y, 9, 0, Math.PI * 2);
    ctx.strokeStyle = "#c9622f";
    ctx.lineWidth = 2;
    ctx.stroke();
  }

  _drawOpenings() {
    if (!this.model) return;
    for (const opening of this.model.openings) {
      const wall = this.model.walls.find((w) => w.id === opening.wallId);
      if (!wall) continue;
      const isSelected = sameElement(this.selectedElement, { kind: "opening", id: opening.id });
      this._drawOpening(wall, opening, isSelected);
    }
  }

  _drawOpening(wall, opening, selected) {
    const { ctx } = this;
    const a = { x: wall.start[0], y: wall.start[1] };
    const b = { x: wall.end[0], y: wall.end[1] };
    const length = this._wallLength(wall);
    if (length < 1e-6) return;
    const dirX = (b.x - a.x) / length;
    const dirY = (b.y - a.y) / length;
    const perpX = -dirY;
    const perpY = dirX;
    const t = this._effectiveOpeningPosition(opening);
    const center = { x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t };
    const halfWidth = opening.width / 2;
    const halfThickness = wall.thickness / 2;

    const p1 = this.worldToScreen(center.x - dirX * halfWidth, center.y - dirY * halfWidth);
    const p2 = this.worldToScreen(center.x + dirX * halfWidth, center.y + dirY * halfWidth);
    const thickPx = halfThickness * this.camera.zoom;
    const nx = perpX * thickPx;
    const ny = perpY * thickPx;

    // Cut a gap in the wall fill so the opening reads clearly.
    ctx.beginPath();
    ctx.moveTo(p1.x + nx, p1.y + ny);
    ctx.lineTo(p2.x + nx, p2.y + ny);
    ctx.lineTo(p2.x - nx, p2.y - ny);
    ctx.lineTo(p1.x - nx, p1.y - ny);
    ctx.closePath();
    ctx.fillStyle = opening.type === "window" ? "#d7e6ec" : "#f2efe8";
    ctx.fill();
    if (selected) {
      ctx.strokeStyle = "#3c6e5e";
      ctx.lineWidth = 2;
      ctx.stroke();
    }

    if (opening.type === "door") {
      const radiusPx = opening.width * this.camera.zoom;
      const leafTip = { x: p1.x + perpX * radiusPx, y: p1.y + perpY * radiusPx };
      ctx.beginPath();
      ctx.moveTo(p1.x, p1.y);
      ctx.lineTo(leafTip.x, leafTip.y);
      ctx.strokeStyle = selected ? "#2c5346" : "#7a746a";
      ctx.lineWidth = 1.5;
      ctx.stroke();

      const startAngle = Math.atan2(leafTip.y - p1.y, leafTip.x - p1.x);
      const endAngle = Math.atan2(p2.y - p1.y, p2.x - p1.x);
      ctx.beginPath();
      ctx.arc(p1.x, p1.y, radiusPx, startAngle, endAngle);
      ctx.strokeStyle = "#b7b0a4";
      ctx.lineWidth = 1;
      ctx.setLineDash([3, 3]);
      ctx.stroke();
      ctx.setLineDash([]);
    } else {
      for (const frac of [0.32, 0.68]) {
        const ox = -nx + 2 * nx * frac;
        const oy = -ny + 2 * ny * frac;
        ctx.beginPath();
        ctx.moveTo(p1.x + ox, p1.y + oy);
        ctx.lineTo(p2.x + ox, p2.y + oy);
        ctx.strokeStyle = "#4a7a94";
        ctx.lineWidth = 1.5;
        ctx.stroke();
      }
    }
  }

  _drawFurnitureItems() {
    if (!this.model) return;
    for (const item of this.model.furniture) {
      const isSelected = sameElement(this.selectedElement, { kind: "furniture", id: item.id });
      this._drawFurnitureItem(item, isSelected);
    }
  }

  _drawFurnitureItem(item, selected) {
    const { ctx } = this;
    const { position, rotation } = this._effectiveFurniture(item);
    const corners = this._furnitureCorners(item, position, rotation).map((p) => this.worldToScreen(p.x, p.y));

    ctx.beginPath();
    ctx.moveTo(corners[0].x, corners[0].y);
    for (let i = 1; i < corners.length; i++) ctx.lineTo(corners[i].x, corners[i].y);
    ctx.closePath();
    ctx.fillStyle = item.color || "#a89c86";
    ctx.globalAlpha = 0.85;
    ctx.fill();
    ctx.globalAlpha = 1;
    ctx.strokeStyle = selected ? "#3c6e5e" : "rgba(28,26,23,0.35)";
    ctx.lineWidth = selected ? 2 : 1;
    ctx.stroke();

    // front-facing tick so orientation reads at a glance
    const frontMid = { x: (corners[2].x + corners[3].x) / 2, y: (corners[2].y + corners[3].y) / 2 };
    const center = { x: (corners[0].x + corners[2].x) / 2, y: (corners[0].y + corners[2].y) / 2 };
    ctx.beginPath();
    ctx.moveTo(center.x, center.y);
    ctx.lineTo(frontMid.x, frontMid.y);
    ctx.strokeStyle = "rgba(28,26,23,0.4)";
    ctx.lineWidth = 1;
    ctx.stroke();

    if (selected) {
      const handle = this.worldToScreen(
        this._rotateHandleWorld(item, position, rotation).x,
        this._rotateHandleWorld(item, position, rotation).y
      );
      ctx.beginPath();
      ctx.moveTo(center.x, center.y);
      ctx.lineTo(handle.x, handle.y);
      ctx.strokeStyle = "#3c6e5e";
      ctx.lineWidth = 1;
      ctx.setLineDash([3, 3]);
      ctx.stroke();
      ctx.setLineDash([]);

      ctx.beginPath();
      ctx.arc(handle.x, handle.y, ROTATE_HANDLE_PX, 0, Math.PI * 2);
      ctx.fillStyle = "#fff";
      ctx.fill();
      ctx.strokeStyle = "#2c5346";
      ctx.lineWidth = 2;
      ctx.stroke();
    }
  }

  // --- interaction -----------------------------------------------------

  _canvasPoint(evt) {
    const rect = this.canvas.getBoundingClientRect();
    return { x: evt.clientX - rect.left, y: evt.clientY - rect.top };
  }

  _onWheel(evt) {
    evt.preventDefault();
    const { x: mx, y: my } = this._canvasPoint(evt);
    const factor = evt.deltaY < 0 ? 1.12 : 1 / 1.12;
    const newZoom = Math.min(2000, Math.max(10, this.camera.zoom * factor));
    this.camera.offsetX = mx - (mx - this.camera.offsetX) * (newZoom / this.camera.zoom);
    this.camera.offsetY = my - (my - this.camera.offsetY) * (newZoom / this.camera.zoom);
    this.camera.zoom = newZoom;
    this.render();
  }

  _wallAtPoint(world) {
    if (!this.model) return null;
    const thresholdWorld = WALL_HIT_PX / this.camera.zoom;
    let best = null;
    let bestDist = Infinity;
    for (const wall of this.model.walls) {
      const a = { x: wall.start[0], y: wall.start[1] };
      const b = { x: wall.end[0], y: wall.end[1] };
      const closest = closestPointOnSegment(world, a, b);
      const d = dist(world, closest);
      if (d < bestDist) {
        bestDist = d;
        best = wall;
      }
    }
    return bestDist <= thresholdWorld ? best : null;
  }

  _endpointAtPoint(wall, world) {
    const thresholdWorld = (ENDPOINT_HANDLE_PX + 4) / this.camera.zoom;
    for (const which of ["start", "end"]) {
      const p = { x: wall[which][0], y: wall[which][1] };
      if (dist(world, p) <= thresholdWorld) return which;
    }
    return null;
  }

  _cancelActiveDrags() {
    this._dragEndpoint = null;
    this._dragWholeWall = null;
    this._dragOpening = null;
    this._dragFurniture = null;
    this._isPanning = false;
    this._panStart = null;
    this._snapIndicator = null;
    this.canvas.classList.remove("is-panning");
    this.render();
  }

  _onPointerDown(evt) {
    if (evt.pointerType === "touch") {
      try {
        this.canvas.setPointerCapture(evt.pointerId);
      } catch {
        // ignore - not critical, window listeners still cover movement
      }
      this._activePointers.set(evt.pointerId, { x: evt.clientX, y: evt.clientY });
      if (this._activePointers.size === 2) {
        this._cancelActiveDrags();
        const pts = [...this._activePointers.values()];
        const midClient = { x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2 };
        this._pinch = {
          lastDist: dist(pts[0], pts[1]) || 1,
          lastMid: this._canvasPoint({ clientX: midClient.x, clientY: midClient.y }),
        };
        return;
      }
      if (this._activePointers.size > 2) return;
    }
    if (evt.button !== 0) return;
    const p = this._canvasPoint(evt);
    const world = this.screenToWorld(p.x, p.y);

    if (this.tool === "calibrate") {
      if (this.calibrationPoints.length >= 2) return;
      this.calibrationPoints.push(world);
      this.render();
      if (this.calibrationPoints.length === 2) {
        const [w1, w2] = this.calibrationPoints;
        const p1 = this.worldToImagePx(w1.x, w1.y);
        const p2 = this.worldToImagePx(w2.x, w2.y);
        const pixelDistance = Math.hypot(p2.x - p1.x, p2.y - p1.y);
        const anchor = this.worldToScreen((w1.x + w2.x) / 2, (w1.y + w2.y) / 2);
        this.callbacks.onCalibrationPoints({ pixelDistance, anchor });
      }
      return;
    }

    if (this.tool === "wall") {
      const reference = this._wallChainLast;
      const snapped = this._snapPoint(world, { reference });
      if (this._wallChainLast) {
        this.callbacks.onWallSegmentAdded({ start: this._wallChainLast, end: snapped });
      }
      this._wallChainLast = snapped;
      this.render();
      return;
    }

    if (this.tool === "door" || this.tool === "window") {
      const hitWall = this._wallAtPoint(world);
      if (!hitWall) return;
      const a = { x: hitWall.start[0], y: hitWall.start[1] };
      const b = { x: hitWall.end[0], y: hitWall.end[1] };
      const length = this._wallLength(hitWall);
      if (length < 1e-6) return;
      const defaults = OPENING_DEFAULTS[this.tool];
      const halfFrac = Math.min(0.5, defaults.width / 2 / length);
      const rawT = closestPointOnSegment(world, a, b).t;
      const t = Math.max(halfFrac, Math.min(1 - halfFrac, rawT));
      if (this._openingsOverlap(hitWall.id, t, defaults.width, length, null)) return;
      this.callbacks.onOpeningAdded({ wallId: hitWall.id, type: this.tool, position: t });
      return;
    }

    // select tool
    if (this.selectedElement?.kind === "furniture") {
      const item = this.model.furniture.find((f) => f.id === this.selectedElement.id);
      if (item) {
        const { position, rotation } = this._effectiveFurniture(item);
        const handle = this._rotateHandleWorld(item, position, rotation);
        const handleThreshold = (ROTATE_HANDLE_PX + 4) / this.camera.zoom;
        if (dist(world, handle) <= handleThreshold) {
          this._dragFurniture = {
            id: item.id,
            mode: "rotate",
            origPosition: position,
            current: { position, rotation },
          };
          return;
        }
      }
    }

    const hitFurniture = this._furnitureAtPoint(world);
    if (hitFurniture) {
      this.selectedElement = { kind: "furniture", id: hitFurniture.id };
      this.callbacks.onSelectionChange(this.selectedElement);
      this._dragFurniture = {
        id: hitFurniture.id,
        mode: "move",
        startMouseWorld: world,
        origPosition: { x: hitFurniture.position[0], y: hitFurniture.position[1] },
        current: { position: { x: hitFurniture.position[0], y: hitFurniture.position[1] }, rotation: hitFurniture.rotation },
      };
      this.render();
      return;
    }

    const hitOpening = this._openingAtPoint(world);
    if (hitOpening) {
      this.selectedElement = { kind: "opening", id: hitOpening.id };
      this.callbacks.onSelectionChange(this.selectedElement);
      this._dragOpening = { openingId: hitOpening.id, wallId: hitOpening.wallId, current: hitOpening.position };
      this.render();
      return;
    }

    if (this.selectedElement?.kind === "wall") {
      const selectedWall = this.model.walls.find((w) => w.id === this.selectedElement.id);
      if (selectedWall) {
        const which = this._endpointAtPoint(selectedWall, world);
        if (which) {
          this._dragEndpoint = {
            wallId: selectedWall.id,
            which,
            current: { x: selectedWall[which][0], y: selectedWall[which][1] },
          };
          return;
        }
      }
    }

    const hitWall = this._wallAtPoint(world);
    if (hitWall) {
      this.selectedElement = { kind: "wall", id: hitWall.id };
      this.callbacks.onSelectionChange(this.selectedElement);
      this._dragWholeWall = {
        wallId: hitWall.id,
        startMouseWorld: world,
        origStart: { x: hitWall.start[0], y: hitWall.start[1] },
        origEnd: { x: hitWall.end[0], y: hitWall.end[1] },
        current: { start: { x: hitWall.start[0], y: hitWall.start[1] }, end: { x: hitWall.end[0], y: hitWall.end[1] } },
      };
      this.render();
      return;
    }

    if (this.selectedElement) {
      this.selectedElement = null;
      this.callbacks.onSelectionChange(null);
      this.render();
    }

    this._isPanning = true;
    this._panStart = { x: evt.clientX, y: evt.clientY, offsetX: this.camera.offsetX, offsetY: this.camera.offsetY };
    this.canvas.classList.add("is-panning");
  }

  _onPointerMove(evt) {
    if (evt.pointerType === "touch" && this._activePointers.has(evt.pointerId)) {
      this._activePointers.set(evt.pointerId, { x: evt.clientX, y: evt.clientY });
    }
    if (this._pinch && this._activePointers.size === 2) {
      const pts = [...this._activePointers.values()];
      const d = dist(pts[0], pts[1]) || 1;
      const midClient = { x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2 };
      const mid = this._canvasPoint({ clientX: midClient.x, clientY: midClient.y });
      const factor = d / this._pinch.lastDist;
      const newZoom = Math.min(2000, Math.max(10, this.camera.zoom * factor));
      const worldAtOldMid = this.screenToWorld(this._pinch.lastMid.x, this._pinch.lastMid.y);
      this.camera.zoom = newZoom;
      this.camera.offsetX = mid.x - worldAtOldMid.x * newZoom;
      this.camera.offsetY = mid.y - worldAtOldMid.y * newZoom;
      this._pinch.lastDist = d;
      this._pinch.lastMid = mid;
      this.render();
      return;
    }

    if (this._isPanning && this._panStart) {
      this.camera.offsetX = this._panStart.offsetX + (evt.clientX - this._panStart.x);
      this.camera.offsetY = this._panStart.offsetY + (evt.clientY - this._panStart.y);
      this.render();
    }

    const p = this._canvasPoint(evt);
    const world = this.screenToWorld(p.x, p.y);

    if (this._dragEndpoint) {
      const wall = this.model.walls.find((w) => w.id === this._dragEndpoint.wallId);
      const otherWhich = this._dragEndpoint.which === "start" ? "end" : "start";
      const reference = wall ? { x: wall[otherWhich][0], y: wall[otherWhich][1] } : null;
      const snapped = this._snapPoint(world, {
        reference,
        excludeKey: `${this._dragEndpoint.wallId}:${this._dragEndpoint.which}`,
      });
      this._dragEndpoint.current = snapped;
      this.render();
    } else if (this._dragWholeWall) {
      const dx = world.x - this._dragWholeWall.startMouseWorld.x;
      const dy = world.y - this._dragWholeWall.startMouseWorld.y;
      this._dragWholeWall.current = {
        start: { x: this._dragWholeWall.origStart.x + dx, y: this._dragWholeWall.origStart.y + dy },
        end: { x: this._dragWholeWall.origEnd.x + dx, y: this._dragWholeWall.origEnd.y + dy },
      };
      this.render();
    } else if (this._dragOpening) {
      const wall = this.model.walls.find((w) => w.id === this._dragOpening.wallId);
      const opening = this.model.openings.find((o) => o.id === this._dragOpening.openingId);
      if (wall && opening) {
        const a = { x: wall.start[0], y: wall.start[1] };
        const b = { x: wall.end[0], y: wall.end[1] };
        const length = this._wallLength(wall);
        const halfFrac = length > 0 ? Math.min(0.5, opening.width / 2 / length) : 0;
        let t = closestPointOnSegment(world, a, b).t;
        const snappedDist = roundTo(t * length, GRID_STEP);
        t = length > 0 ? snappedDist / length : 0;
        t = Math.max(halfFrac, Math.min(1 - halfFrac, t));
        this._dragOpening.current = t;
        this.render();
      }
    } else if (this._dragFurniture) {
      const item = this.model.furniture.find((f) => f.id === this._dragFurniture.id);
      if (item) {
        if (this._dragFurniture.mode === "move") {
          const dx = world.x - this._dragFurniture.startMouseWorld.x;
          const dy = world.y - this._dragFurniture.startMouseWorld.y;
          this._dragFurniture.current = {
            position: { x: this._dragFurniture.origPosition.x + dx, y: this._dragFurniture.origPosition.y + dy },
            rotation: item.rotation,
          };
        } else {
          const dx = world.x - this._dragFurniture.origPosition.x;
          const dy = world.y - this._dragFurniture.origPosition.y;
          let rotation = Math.atan2(dy, dx) + Math.PI / 2;
          const nearest15 = Math.round(rotation / (Math.PI / 12)) * (Math.PI / 12);
          const diffDeg = Math.abs(((rotation - nearest15) * 180) / Math.PI);
          if (diffDeg <= ROTATE_SNAP_DEG) rotation = nearest15;
          this._dragFurniture.current = { position: this._dragFurniture.origPosition, rotation };
        }
        this.render();
      }
    } else if (this.tool === "wall" && this._wallChainLast) {
      this._wallHover = this._snapPoint(world, { reference: this._wallChainLast });
      this.render();
    }

    if (evt.target === this.canvas || this._isPanning) {
      this.callbacks.onPointerMove(world);
    }
  }

  _onPointerUp(evt) {
    if (evt.pointerType === "touch") {
      this._activePointers.delete(evt.pointerId);
      if (this._pinch) {
        if (this._activePointers.size < 2) this._pinch = null;
        return;
      }
    }
    if (this._dragEndpoint) {
      this.callbacks.onWallUpdate(this._dragEndpoint.wallId, { [this._dragEndpoint.which]: this._dragEndpoint.current });
      this._dragEndpoint = null;
      this._snapIndicator = null;
      this.render();
    }
    if (this._dragWholeWall) {
      this.callbacks.onWallUpdate(this._dragWholeWall.wallId, this._dragWholeWall.current);
      this._dragWholeWall = null;
      this.render();
    }
    if (this._dragOpening) {
      this.callbacks.onOpeningUpdate(this._dragOpening.openingId, { position: this._dragOpening.current });
      this._dragOpening = null;
      this.render();
    }
    if (this._dragFurniture) {
      const { position, rotation } = this._dragFurniture.current;
      this.callbacks.onFurnitureUpdate(this._dragFurniture.id, { position: [position.x, position.y], rotation });
      this._dragFurniture = null;
      this.render();
    }
    this._isPanning = false;
    this._panStart = null;
    this.canvas.classList.remove("is-panning");
  }

  _onDblClick() {
    if (this.tool === "wall") this.cancelActiveDraw();
  }

  _onContextMenu(evt) {
    if (this.tool === "wall" && this._wallChainLast) {
      evt.preventDefault();
      this.cancelActiveDraw();
    }
  }

  _onDragOver(evt) {
    if (evt.dataTransfer?.types?.includes("application/x-furniture-type")) evt.preventDefault();
  }

  _onDrop(evt) {
    const type = evt.dataTransfer?.getData("application/x-furniture-type");
    if (!type) return;
    evt.preventDefault();
    const canvasPoint = this._canvasPoint(evt);
    const world = this.screenToWorld(canvasPoint.x, canvasPoint.y);
    this.callbacks.onFurnitureDropped({ type, position: { x: roundTo(world.x, GRID_STEP), y: roundTo(world.y, GRID_STEP) } });
  }

  _fitToView() {
    if (!this.image) return;
    const ppm = this.displayPixelsPerMeter();
    const w = this.canvas.clientWidth;
    const h = this.canvas.clientHeight;
    const imgWMeters = this.image.width / ppm;
    const imgHMeters = this.image.height / ppm;
    const zoom = Math.min(w / imgWMeters, h / imgHMeters) * 0.85;
    this.camera.zoom = zoom;
    this.camera.offsetX = (w - imgWMeters * zoom) / 2;
    this.camera.offsetY = (h - imgHMeters * zoom) / 2;
  }

  _handleResize() {
    const dpr = window.devicePixelRatio || 1;
    const { clientWidth, clientHeight } = this.canvas.parentElement;
    this.canvas.width = clientWidth * dpr;
    this.canvas.height = clientHeight * dpr;
    this.canvas.style.width = `${clientWidth}px`;
    this.canvas.style.height = `${clientHeight}px`;
    this.render();
  }
}

export { METERS_PER_FOOT, OPENING_DEFAULTS };
