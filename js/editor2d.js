// 2D floor-plan editor: shows the uploaded floor plan image as a
// semi-transparent underlay and drives scale calibration (draw a
// reference line, enter its real length, lock pixels-per-meter).
// Wall/door/window tracing (Phase 3) will draw on top of this same
// world-meter coordinate system: world (0,0) = image pixel (0,0),
// and 1 world unit = 1 meter, always, regardless of the display-unit
// toggle (which only affects labels/inputs).

const ASSUMED_PIXELS_PER_METER = 100; // only used before calibration, for framing
const METERS_PER_FOOT = 0.3048;

export class Editor2D {
  constructor(canvas, { onCalibrationPoints, onPointerMove } = {}) {
    this.canvas = canvas;
    this.ctx = canvas.getContext("2d");
    this.onCalibrationPoints = onCalibrationPoints || (() => {});
    this.onPointerMove = onPointerMove || (() => {});

    this.model = null;
    this.image = null;
    this._imageSrc = null;

    this.camera = { offsetX: 0, offsetY: 0, zoom: 150 }; // zoom = screen px per world meter
    this.mode = "select"; // "select" | "calibrate"
    this.calibrationPoints = []; // world-space {x,y} points (max 2)

    this._isPanning = false;
    this._panStart = null;
    this._resizeObserver = new ResizeObserver(() => this._handleResize());
    this._resizeObserver.observe(canvas.parentElement);

    canvas.addEventListener("wheel", this._onWheel.bind(this), { passive: false });
    canvas.addEventListener("mousedown", this._onMouseDown.bind(this));
    window.addEventListener("mousemove", this._onMouseMove.bind(this));
    window.addEventListener("mouseup", this._onMouseUp.bind(this));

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
    this.render();
  }

  startCalibration() {
    this.mode = "calibrate";
    this.calibrationPoints = [];
    this.canvas.classList.add("is-calibrating");
    this.render();
  }

  exitCalibration() {
    this.mode = "select";
    this.calibrationPoints = [];
    this.canvas.classList.remove("is-calibrating");
    this.render();
  }

  resize() {
    this._handleResize();
  }

  displayPixelsPerMeter() {
    const calibrated = this.model?.scale?.pixelsPerMeter;
    return calibrated && calibrated > 0 ? calibrated : ASSUMED_PIXELS_PER_METER;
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

  // --- rendering -------------------------------------------------------

  render() {
    const { ctx, canvas } = this;
    const dpr = window.devicePixelRatio || 1;
    ctx.save();
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, canvas.clientWidth, canvas.clientHeight);

    this._drawWorldGrid();
    if (this.image) this._drawUnderlay();
    if (this.mode === "calibrate") this._drawCalibrationLine();

    ctx.restore();
  }

  _drawWorldGrid() {
    const { ctx, canvas } = this;
    const w = canvas.clientWidth;
    const h = canvas.clientHeight;
    ctx.fillStyle = "#f2efe8";
    ctx.fillRect(0, 0, w, h);

    if (this.camera.zoom < 20) return; // too zoomed out, skip grid to avoid moire
    const step = 1; // 1 meter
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

    // world origin marker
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
    ctx.globalAlpha = 0.65;
    ctx.drawImage(image, topLeft.x, topLeft.y, image.width * scale, image.height * scale);
    ctx.globalAlpha = 1;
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

  _onMouseDown(evt) {
    const p = this._canvasPoint(evt);
    if (this.mode === "calibrate") {
      if (this.calibrationPoints.length >= 2) return; // waiting on popover
      const world = this.screenToWorld(p.x, p.y);
      this.calibrationPoints.push(world);
      this.render();
      if (this.calibrationPoints.length === 2) {
        const [w1, w2] = this.calibrationPoints;
        const p1 = this.worldToImagePx(w1.x, w1.y);
        const p2 = this.worldToImagePx(w2.x, w2.y);
        const pixelDistance = Math.hypot(p2.x - p1.x, p2.y - p1.y);
        const anchor = this.worldToScreen((w1.x + w2.x) / 2, (w1.y + w2.y) / 2);
        this.onCalibrationPoints({ pixelDistance, anchor });
      }
      return;
    }
    this._isPanning = true;
    this._panStart = { x: evt.clientX, y: evt.clientY, offsetX: this.camera.offsetX, offsetY: this.camera.offsetY };
    this.canvas.classList.add("is-panning");
  }

  _onMouseMove(evt) {
    if (this._isPanning && this._panStart) {
      this.camera.offsetX = this._panStart.offsetX + (evt.clientX - this._panStart.x);
      this.camera.offsetY = this._panStart.offsetY + (evt.clientY - this._panStart.y);
      this.render();
    }
    if (evt.target === this.canvas || this._isPanning) {
      const p = this._canvasPoint(evt);
      const world = this.screenToWorld(p.x, p.y);
      this.onPointerMove(world);
    }
  }

  _onMouseUp() {
    this._isPanning = false;
    this._panStart = null;
    this.canvas.classList.remove("is-panning");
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

export { METERS_PER_FOOT };
