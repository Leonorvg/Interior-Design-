import { createEmptyModel } from "./model.js";
import { Store } from "./store.js";
import { Viewport3D } from "./viewport3d.js";
import { Editor2D, METERS_PER_FOOT } from "./editor2d.js";

const store = new Store(createEmptyModel());

// --- 3D viewport -----------------------------------------------------
const viewport3d = new Viewport3D(document.getElementById("viewport-3d"));

// --- 2D editor -----------------------------------------------------------
const editor2dCanvas = document.getElementById("editor2d-canvas");
const editor2dEmptyMsg = document.getElementById("editor2d-empty-msg");
const statusCoords = document.getElementById("status-coords");

const editor2d = new Editor2D(editor2dCanvas, {
  onPointerMove: (world) => {
    const units = store.getModel().project.units;
    const fmt = (m) => (units === "metric" ? `${m.toFixed(2)} m` : `${(m / METERS_PER_FOOT).toFixed(2)} ft`);
    statusCoords.textContent = `x: ${fmt(world.x)} , y: ${fmt(world.y)}`;
  },
  onCalibrationPoints: ({ pixelDistance, anchor }) => {
    openCalibrationPopover(pixelDistance, anchor);
  },
});

// --- Floor plan upload ---------------------------------------------------
const uploadBtn = document.getElementById("upload-floorplan-btn");
const fileInput = document.getElementById("floorplan-file-input");
const calibrateBtn = document.getElementById("calibrate-scale-btn");
const floorplanStatus = document.getElementById("floorplan-status");

uploadBtn.addEventListener("click", () => fileInput.click());
fileInput.addEventListener("change", () => {
  const file = fileInput.files[0];
  if (!file) return;
  const reader = new FileReader();
  reader.onload = () => {
    store.update((draft) => {
      draft.floorplanImage = reader.result;
    }, { label: "upload floor plan" });
    setActiveView("2d");
  };
  reader.readAsDataURL(file);
  fileInput.value = "";
});

calibrateBtn.addEventListener("click", () => {
  setActiveView("2d");
  editor2d.startCalibration();
  statusTip.textContent = "Tip: click two points on the underlay along a wall you know the real length of.";
});

// --- Calibration popover --------------------------------------------------
const calibrationPopover = document.getElementById("calibration-popover");
const calibrationLengthInput = document.getElementById("calibration-length-input");
const calibrationUnitLabel = document.getElementById("calibration-unit-label");
const calibrationCancelBtn = document.getElementById("calibration-cancel-btn");
const calibrationConfirmBtn = document.getElementById("calibration-confirm-btn");
let pendingPixelDistance = null;

function openCalibrationPopover(pixelDistance, anchor) {
  pendingPixelDistance = pixelDistance;
  calibrationUnitLabel.textContent = store.getModel().project.units === "metric" ? "m" : "ft";
  calibrationLengthInput.value = "";
  const editorRect = editor2dCanvas.parentElement.getBoundingClientRect();
  const popW = 220;
  calibrationPopover.style.left = `${Math.min(Math.max(anchor.x - popW / 2, 8), editorRect.width - popW - 8)}px`;
  calibrationPopover.style.top = `${Math.min(anchor.y + 16, editorRect.height - 140)}px`;
  calibrationPopover.hidden = false;
  calibrationLengthInput.focus();
}

function closeCalibrationPopover() {
  calibrationPopover.hidden = true;
  pendingPixelDistance = null;
  editor2d.exitCalibration();
  statusTip.textContent = "Tip: drag to pan, scroll to zoom the floor plan.";
}

calibrationCancelBtn.addEventListener("click", closeCalibrationPopover);

calibrationConfirmBtn.addEventListener("click", () => {
  const value = parseFloat(calibrationLengthInput.value);
  if (!value || value <= 0 || pendingPixelDistance == null) return;
  const units = store.getModel().project.units;
  const realLengthMeters = units === "metric" ? value : value * METERS_PER_FOOT;
  const pixelsPerMeter = pendingPixelDistance / realLengthMeters;
  store.update((draft) => {
    draft.scale.pixelsPerMeter = pixelsPerMeter;
  }, { label: "calibrate scale" });
  closeCalibrationPopover();
});

calibrationLengthInput.addEventListener("keydown", (e) => {
  if (e.key === "Enter") calibrationConfirmBtn.click();
  if (e.key === "Escape") closeCalibrationPopover();
});

// --- Top bar: project name -------------------------------------------
const projectNameInput = document.getElementById("project-name");
projectNameInput.value = store.getModel().project.name;
projectNameInput.addEventListener("change", () => {
  const name = projectNameInput.value.trim() || "Untitled Project";
  store.update((draft) => {
    draft.project.name = name;
  }, { label: "rename project" });
});

// --- Top bar: units toggle --------------------------------------------
const unitsToggle = document.getElementById("units-toggle");
function renderUnitsToggle(model) {
  unitsToggle.textContent = model.project.units === "metric" ? "m" : "ft";
  unitsToggle.dataset.units = model.project.units;
}
unitsToggle.addEventListener("click", () => {
  store.update((draft) => {
    draft.project.units = draft.project.units === "metric" ? "imperial" : "metric";
  }, { label: "toggle units" });
});

// --- Top bar: undo/redo -------------------------------------------------
const undoBtn = document.getElementById("undo-btn");
const redoBtn = document.getElementById("redo-btn");
undoBtn.addEventListener("click", () => store.undo());
redoBtn.addEventListener("click", () => store.redo());
window.addEventListener("keydown", (e) => {
  const mod = e.ctrlKey || e.metaKey;
  if (!mod) return;
  if (e.key.toLowerCase() === "z" && !e.shiftKey) {
    e.preventDefault();
    store.undo();
  } else if (e.key.toLowerCase() === "y" || (e.key.toLowerCase() === "z" && e.shiftKey)) {
    e.preventDefault();
    store.redo();
  }
});

// --- Top bar: 2D / 3D toggle (2D editor arrives in Phase 3) ------------
const view2dBtn = document.getElementById("view-2d-btn");
const view3dBtn = document.getElementById("view-3d-btn");
const editor2dContainer = document.getElementById("editor-2d");
const viewport3dEl = document.getElementById("viewport-3d");
function setActiveView(view) {
  const is3d = view === "3d";
  view3dBtn.classList.toggle("active", is3d);
  view2dBtn.classList.toggle("active", !is3d);
  viewport3dEl.hidden = !is3d;
  editor2dContainer.hidden = is3d;
  if (!is3d) editor2d.resize();
}
view3dBtn.addEventListener("click", () => setActiveView("3d"));
view2dBtn.addEventListener("click", () => setActiveView("2d"));
setActiveView("3d");

// --- Status bar ----------------------------------------------------------
const statusScale = document.getElementById("status-scale");
const statusTip = document.getElementById("status-tip");
function renderStatusBar(model) {
  statusScale.textContent = model.scale.pixelsPerMeter
    ? `Scale: ${model.scale.pixelsPerMeter.toFixed(1)} px/m`
    : "Scale: not calibrated";
}

// --- Wire everything to store changes ------------------------------------
function render(model) {
  projectNameInput.value = model.project.name;
  renderUnitsToggle(model);
  renderStatusBar(model);
  undoBtn.disabled = !store.canUndo();
  redoBtn.disabled = !store.canRedo();

  editor2d.setModel(model);
  editor2dEmptyMsg.hidden = !!model.floorplanImage;
  calibrateBtn.disabled = !model.floorplanImage;
  floorplanStatus.textContent = model.floorplanImage
    ? model.scale.pixelsPerMeter
      ? `Calibrated: ${model.scale.pixelsPerMeter.toFixed(1)} px/m`
      : "Floor plan loaded — set the scale to continue."
    : "No floor plan uploaded yet.";
}

store.subscribe(render);
render(store.getModel());

// Expose for debugging / next phases.
window.__app = { store, viewport3d };
