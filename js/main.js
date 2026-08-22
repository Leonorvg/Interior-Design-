import { createEmptyModel } from "./model.js";
import { Store } from "./store.js";
import { Viewport3D } from "./viewport3d.js";

const store = new Store(createEmptyModel());

// --- 3D viewport -----------------------------------------------------
const viewport3d = new Viewport3D(document.getElementById("viewport-3d"));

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
const editor2d = document.getElementById("editor-2d");
const viewport3dEl = document.getElementById("viewport-3d");
function setActiveView(view) {
  const is3d = view === "3d";
  view3dBtn.classList.toggle("active", is3d);
  view2dBtn.classList.toggle("active", !is3d);
  viewport3dEl.hidden = !is3d;
  editor2d.hidden = is3d;
}
view3dBtn.addEventListener("click", () => setActiveView("3d"));
view2dBtn.addEventListener("click", () => setActiveView("2d"));
setActiveView("3d");

// --- Status bar ----------------------------------------------------------
const statusScale = document.getElementById("status-scale");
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
}

store.subscribe(render);
render(store.getModel());

// Expose for debugging / next phases.
window.__app = { store, viewport3d };
