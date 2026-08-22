// Mood board: a freeform corkboard for inspiration images and freehand
// sketches/annotations. Renders from model.moodboard ({ images, strokes });
// all mutations are reported back via callbacks so this module never
// touches the store directly - main.js owns that (same contract as
// editor2d.js). Built on Pointer Events from the start (not mouse events)
// since this is used heavily on touch devices - see editor2d.js's history
// for why that matters.
//
// Board space has no real-world scale - it's just screen pixels at zoom 1,
// panned/zoomed like the 2D editor's camera.

const IMAGE_HANDLE_PX = 11;
const DELETE_BADGE_PX = 10;
const HANDLE_HIT_PX = 16;
const ERASE_RADIUS_PX = 16;
const MAX_STORED_DIMENSION = 1100; // px, cap on stored image data to keep JSON/undo snapshots small
const DEFAULT_PLACED_DIMENSION = 260; // px, default on-board size for a newly added image

function dist(a, b) {
  return Math.hypot(a.x - b.x, a.y - b.y);
}

// Reads an image file, downsizes it if needed, and returns a compressed
// JPEG data URL plus its placed dimensions. Keeping stored images small
// matters here specifically: Store.update() structuredClone's the *whole*
// model on every edit anywhere in the app (undo/redo snapshots), so
// several full-resolution photos would slow down unrelated actions like
// dragging a wall.
export function loadImageFile(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error("Couldn't read that file."));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error("Couldn't decode that image."));
      img.onload = () => {
        const scale = Math.min(1, MAX_STORED_DIMENSION / Math.max(img.width, img.height));
        const storedW = Math.round(img.width * scale);
        const storedH = Math.round(img.height * scale);
        const canvas = document.createElement("canvas");
        canvas.width = storedW;
        canvas.height = storedH;
        const ctx = canvas.getContext("2d");
        ctx.drawImage(img, 0, 0, storedW, storedH);
        const src = canvas.toDataURL("image/jpeg", 0.86);

        const placeScale = Math.min(1, DEFAULT_PLACED_DIMENSION / Math.max(storedW, storedH));
        resolve({ src, width: storedW * placeScale, height: storedH * placeScale });
      };
      img.src = reader.result;
    };
    reader.readAsDataURL(file);
  });
}

export class MoodBoard {
  constructor(canvas, callbacks = {}) {
    this.canvas = canvas;
    this.ctx = canvas.getContext("2d");
    this.callbacks = {
      onImageUpdate: () => {},
      onImageDeleted: () => {},
      onStrokeAdded: () => {},
      onStrokesErased: () => {},
      onSelectionChange: () => {},
      onFilesDropped: () => {},
      ...callbacks,
    };

    this.model = { images: [], strokes: [] };
    this._imageCache = new Map(); // src -> HTMLImageElement

    this.camera = { offsetX: 0, offsetY: 0, zoom: 1 };
    this.tool = "select"; // "select" | "pen" | "eraser"
    this.penColor = "#c9622f";
    this.penSize = 4;

    this.selectedImageId = null;
    this._dragImage = null; // { id, mode: "move" | "resize", startWorld, orig: {x,y,width,height}, current: {x,y,width,height} }
    this._drawing = null; // { points: [x,y, x,y, ...] }
    this._erasing = null; // Set of stroke ids marked for removal this gesture

    this._isPanning = false;
    this._panStart = null;
    this._activePointers = new Map();
    this._pinch = null;
    this._pointerWorld = null; // last known world point, for the eraser radius indicator

    this._resizeObserver = new ResizeObserver(() => this._handleResize());
    this._resizeObserver.observe(canvas.parentElement);

    canvas.addEventListener("wheel", this._onWheel.bind(this), { passive: false });
    canvas.addEventListener("pointerdown", this._onPointerDown.bind(this));
    canvas.addEventListener("contextmenu", (e) => e.preventDefault());
    canvas.addEventListener("dragover", (e) => {
      if (e.dataTransfer?.types?.includes("Files")) e.preventDefault();
    });
    canvas.addEventListener("drop", this._onDrop.bind(this));
    window.addEventListener("pointermove", this._onPointerMove.bind(this));
    window.addEventListener("pointerup", this._onPointerUp.bind(this));
    window.addEventListener("pointercancel", this._onPointerUp.bind(this));

    this._handleResize();
  }

  // --- public API ---------------------------------------------------

  setModel(model) {
    this.model = model?.moodboard || { images: [], strokes: [] };
    for (const img of this.model.images) {
      if (!this._imageCache.has(img.src)) {
        const el = new Image();
        el.onload = () => this.render();
        el.src = img.src;
        this._imageCache.set(img.src, el);
      }
    }
    if (this.selectedImageId && !this.model.images.some((i) => i.id === this.selectedImageId)) {
      this.selectedImageId = null;
      this.callbacks.onSelectionChange(null);
    }
    this.render();
  }

  setTool(tool) {
    this.tool = tool;
    this.canvas.classList.toggle("is-drawing", tool === "pen" || tool === "eraser");
    if (tool !== "select" && this.selectedImageId) {
      this.selectedImageId = null;
      this.callbacks.onSelectionChange(null);
    }
    this.render();
  }

  setPenColor(color) {
    this.penColor = color;
  }

  setPenSize(size) {
    this.penSize = size;
  }

  deleteSelected() {
    if (!this.selectedImageId) return;
    this.callbacks.onImageDeleted(this.selectedImageId);
    this.selectedImageId = null;
    this.callbacks.onSelectionChange(null);
  }

  clearBoard() {
    this.selectedImageId = null;
    this.callbacks.onSelectionChange(null);
    this.callbacks.onClearBoard?.();
  }

  resize() {
    this._handleResize();
  }

  // World point at the center of the current view - used to place newly
  // added images somewhere visible rather than off in a corner.
  centerWorld() {
    return this.screenToWorld(this.canvas.clientWidth / 2, this.canvas.clientHeight / 2);
  }

  // --- coordinate transforms -----------------------------------------

  screenToWorld(sx, sy) {
    return { x: (sx - this.camera.offsetX) / this.camera.zoom, y: (sy - this.camera.offsetY) / this.camera.zoom };
  }

  worldToScreen(wx, wy) {
    return { x: wx * this.camera.zoom + this.camera.offsetX, y: wy * this.camera.zoom + this.camera.offsetY };
  }

  // --- rendering -------------------------------------------------------

  render() {
    const { ctx, canvas } = this;
    const dpr = window.devicePixelRatio || 1;
    ctx.save();
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    const w = canvas.clientWidth;
    const h = canvas.clientHeight;
    ctx.clearRect(0, 0, w, h);

    this._drawBackground(w, h);
    this._drawImages();
    this._drawStrokes();
    this._drawLiveDrawing();
    if (this.tool === "eraser" && this._pointerWorld) this._drawEraseIndicator();
    if (this.selectedImageId) this._drawSelection();

    ctx.restore();
  }

  _drawBackground(w, h) {
    const { ctx } = this;
    ctx.fillStyle = "#efe8d9";
    ctx.fillRect(0, 0, w, h);
    if (this.camera.zoom < 0.35) return;
    const step = 28 * this.camera.zoom;
    if (step < 10) return;
    const originX = this.camera.offsetX % step;
    const originY = this.camera.offsetY % step;
    ctx.fillStyle = "rgba(120, 108, 84, 0.18)";
    for (let y = originY; y < h; y += step) {
      for (let x = originX; x < w; x += step) {
        ctx.beginPath();
        ctx.arc(x, y, 1.1, 0, Math.PI * 2);
        ctx.fill();
      }
    }
  }

  _effectiveImage(item) {
    if (this._dragImage && this._dragImage.id === item.id) return this._dragImage.current;
    return { x: item.x, y: item.y, width: item.width, height: item.height };
  }

  _drawImages() {
    const { ctx } = this;
    for (const item of this.model.images) {
      const el = this._imageCache.get(item.src);
      const { x, y, width, height } = this._effectiveImage(item);
      const p = this.worldToScreen(x, y);
      const w = width * this.camera.zoom;
      const h = height * this.camera.zoom;

      ctx.save();
      ctx.shadowColor = "rgba(28,26,23,0.35)";
      ctx.shadowBlur = 14;
      ctx.shadowOffsetY = 5;
      ctx.fillStyle = "#fff";
      ctx.fillRect(p.x - 4, p.y - 4, w + 8, h + 8);
      ctx.restore();

      if (el && el.complete && el.naturalWidth) {
        ctx.drawImage(el, p.x, p.y, w, h);
      } else {
        ctx.fillStyle = "#d8d2c4";
        ctx.fillRect(p.x, p.y, w, h);
      }
      ctx.strokeStyle = "rgba(28,26,23,0.15)";
      ctx.lineWidth = 1;
      ctx.strokeRect(p.x + 0.5, p.y + 0.5, w - 1, h - 1);
    }
  }

  _strokePath(points) {
    const { ctx } = this;
    if (points.length < 4) return;
    const first = this.worldToScreen(points[0], points[1]);
    ctx.beginPath();
    ctx.moveTo(first.x, first.y);
    for (let i = 2; i < points.length; i += 2) {
      const p = this.worldToScreen(points[i], points[i + 1]);
      ctx.lineTo(p.x, p.y);
    }
    ctx.stroke();
  }

  _drawStrokes() {
    const { ctx } = this;
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    for (const stroke of this.model.strokes) {
      if (this._erasing?.has(stroke.id)) continue;
      ctx.strokeStyle = stroke.color;
      ctx.lineWidth = Math.max(1, stroke.size * this.camera.zoom);
      this._strokePath(stroke.points);
    }
  }

  _drawLiveDrawing() {
    if (!this._drawing) return;
    const { ctx } = this;
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    ctx.strokeStyle = this.penColor;
    ctx.lineWidth = Math.max(1, this.penSize * this.camera.zoom);
    this._strokePath(this._drawing.points);
  }

  _drawEraseIndicator() {
    const { ctx } = this;
    const s = this.worldToScreen(this._pointerWorld.x, this._pointerWorld.y);
    ctx.beginPath();
    ctx.arc(s.x, s.y, ERASE_RADIUS_PX, 0, Math.PI * 2);
    ctx.strokeStyle = "#c9622f";
    ctx.lineWidth = 1.5;
    ctx.setLineDash([4, 3]);
    ctx.stroke();
    ctx.setLineDash([]);
  }

  _drawSelection() {
    const item = this.model.images.find((i) => i.id === this.selectedImageId);
    if (!item) return;
    const { ctx } = this;
    const { x, y, width, height } = this._effectiveImage(item);
    const p = this.worldToScreen(x, y);
    const w = width * this.camera.zoom;
    const h = height * this.camera.zoom;

    ctx.strokeStyle = "#3c6e5e";
    ctx.lineWidth = 2;
    ctx.strokeRect(p.x, p.y, w, h);

    const handle = { x: p.x + w, y: p.y + h };
    ctx.beginPath();
    ctx.arc(handle.x, handle.y, IMAGE_HANDLE_PX / 2, 0, Math.PI * 2);
    ctx.fillStyle = "#fff";
    ctx.fill();
    ctx.strokeStyle = "#2c5346";
    ctx.lineWidth = 2;
    ctx.stroke();

    const badge = { x: p.x + w, y: p.y };
    ctx.beginPath();
    ctx.arc(badge.x, badge.y, DELETE_BADGE_PX, 0, Math.PI * 2);
    ctx.fillStyle = "#c9622f";
    ctx.fill();
    ctx.strokeStyle = "#fff";
    ctx.lineWidth = 1.5;
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(badge.x - 3.5, badge.y - 3.5);
    ctx.lineTo(badge.x + 3.5, badge.y + 3.5);
    ctx.moveTo(badge.x + 3.5, badge.y - 3.5);
    ctx.lineTo(badge.x - 3.5, badge.y + 3.5);
    ctx.strokeStyle = "#fff";
    ctx.lineWidth = 1.5;
    ctx.stroke();
  }

  // --- hit testing -----------------------------------------------------

  _imageAtPoint(world) {
    for (let i = this.model.images.length - 1; i >= 0; i--) {
      const item = this.model.images[i];
      const { x, y, width, height } = this._effectiveImage(item);
      if (world.x >= x && world.x <= x + width && world.y >= y && world.y <= y + height) return item;
    }
    return null;
  }

  _eraseAt(world) {
    const before = this._erasing.size;
    for (const stroke of this.model.strokes) {
      if (this._erasing.has(stroke.id)) continue;
      const pts = stroke.points;
      for (let i = 0; i < pts.length; i += 2) {
        if (dist(world, { x: pts[i], y: pts[i + 1] }) <= ERASE_RADIUS_PX / this.camera.zoom) {
          this._erasing.add(stroke.id);
          break;
        }
      }
    }
    if (this._erasing.size !== before) this.render();
  }

  // --- interaction -----------------------------------------------------

  _canvasPoint(evt) {
    const rect = this.canvas.getBoundingClientRect();
    return { x: evt.clientX - rect.left, y: evt.clientY - rect.top };
  }

  _onWheel(evt) {
    evt.preventDefault();
    const { x: mx, y: my } = this._canvasPoint(evt);
    const factor = evt.deltaY < 0 ? 1.1 : 1 / 1.1;
    const newZoom = Math.min(4, Math.max(0.15, this.camera.zoom * factor));
    this.camera.offsetX = mx - (mx - this.camera.offsetX) * (newZoom / this.camera.zoom);
    this.camera.offsetY = my - (my - this.camera.offsetY) * (newZoom / this.camera.zoom);
    this.camera.zoom = newZoom;
    this.render();
  }

  _cancelActiveGestures() {
    this._dragImage = null;
    this._drawing = null;
    this._erasing = null;
    this._isPanning = false;
    this._panStart = null;
    this.canvas.classList.remove("is-panning");
    this.render();
  }

  _onPointerDown(evt) {
    if (evt.pointerType === "touch") {
      try {
        this.canvas.setPointerCapture(evt.pointerId);
      } catch {
        // ignore - window listeners still cover movement
      }
      this._activePointers.set(evt.pointerId, { x: evt.clientX, y: evt.clientY });
      if (this._activePointers.size === 2) {
        this._cancelActiveGestures();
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

    if (this.tool === "pen") {
      this._drawing = { points: [world.x, world.y] };
      return;
    }

    if (this.tool === "eraser") {
      this._erasing = new Set();
      this._eraseAt(world);
      return;
    }

    // select tool
    if (this.selectedImageId) {
      const item = this.model.images.find((i) => i.id === this.selectedImageId);
      if (item) {
        const { x, y, width, height } = this._effectiveImage(item);
        const badge = { x: x + width, y };
        if (dist(world, badge) <= (DELETE_BADGE_PX + 4) / this.camera.zoom) {
          this.deleteSelected();
          return;
        }
        const handle = { x: x + width, y: y + height };
        if (dist(world, handle) <= HANDLE_HIT_PX / this.camera.zoom) {
          this._dragImage = {
            id: item.id,
            mode: "resize",
            orig: { x, y, width, height },
            current: { x, y, width, height },
          };
          return;
        }
      }
    }

    const hit = this._imageAtPoint(world);
    if (hit) {
      this.selectedImageId = hit.id;
      this.callbacks.onSelectionChange(hit.id);
      this._dragImage = {
        id: hit.id,
        mode: "move",
        startWorld: world,
        orig: { x: hit.x, y: hit.y, width: hit.width, height: hit.height },
        current: { x: hit.x, y: hit.y, width: hit.width, height: hit.height },
      };
      this.render();
      return;
    }

    if (this.selectedImageId) {
      this.selectedImageId = null;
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
      const newZoom = Math.min(4, Math.max(0.15, this.camera.zoom * factor));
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
    this._pointerWorld = world;

    if (this._drawing) {
      this._drawing.points.push(world.x, world.y);
      this.render();
    } else if (this._erasing) {
      this._eraseAt(world);
    } else if (this._dragImage) {
      if (this._dragImage.mode === "move") {
        const dx = world.x - this._dragImage.startWorld.x;
        const dy = world.y - this._dragImage.startWorld.y;
        this._dragImage.current = { ...this._dragImage.orig, x: this._dragImage.orig.x + dx, y: this._dragImage.orig.y + dy };
      } else {
        const w = Math.max(24, world.x - this._dragImage.orig.x);
        const h = Math.max(24, world.y - this._dragImage.orig.y);
        this._dragImage.current = { ...this._dragImage.orig, width: w, height: h };
      }
      this.render();
    } else if (this.tool === "eraser") {
      this.render();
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
    if (this._drawing) {
      if (this._drawing.points.length >= 4) {
        this.callbacks.onStrokeAdded({ color: this.penColor, size: this.penSize, points: this._drawing.points });
      }
      this._drawing = null;
      this.render();
    }
    if (this._erasing) {
      if (this._erasing.size > 0) this.callbacks.onStrokesErased([...this._erasing]);
      this._erasing = null;
      this.render();
    }
    if (this._dragImage) {
      this.callbacks.onImageUpdate(this._dragImage.id, this._dragImage.current);
      this._dragImage = null;
      this.render();
    }
    this._isPanning = false;
    this._panStart = null;
    this.canvas.classList.remove("is-panning");
  }

  _onDrop(evt) {
    const files = [...(evt.dataTransfer?.files || [])].filter((f) => f.type.startsWith("image/"));
    if (!files.length) return;
    evt.preventDefault();
    const p = this._canvasPoint(evt);
    const world = this.screenToWorld(p.x, p.y);
    this.callbacks.onFilesDropped(files, world);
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
