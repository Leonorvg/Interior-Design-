import { createEmptyModel, generateId } from "./model.js";
import { Store } from "./store.js";
import { Viewport3D } from "./viewport3d.js";
import { Editor2D, METERS_PER_FOOT, OPENING_DEFAULTS } from "./editor2d.js";
import { MoodBoard, loadImageFile } from "./moodboard.js";
import { readImageFile, toDataURL, coverCropDataURL, averageColorHex } from "./imageUtils.js";
import { RoomBuilder } from "./roomBuilder.js";
import { FurnitureManager } from "./furnitureManager.js";
import { FURNITURE_CATALOG, getCatalogItem, defaultColorFor } from "./furnitureCatalog.js";
import { WALL_PAINT_PRESETS, WALL_PATTERN_PRESETS, CEILING_PAINT_PRESETS, FLOOR_PRESETS } from "./materials.js";

const DEFAULT_WALL_THICKNESS = 0.1;
const DEFAULT_WALL_HEIGHT = 2.6;

function toHexColor(num) {
  return `#${num.toString(16).padStart(6, "0")}`;
}

const store = new Store(createEmptyModel());
let selectedElement = null; // { kind: "wall" | "opening" | "furniture", id } | null

// --- 3D viewport -----------------------------------------------------
const walkthroughOverlay = document.getElementById("walkthrough-overlay");
const walkthroughBtn = document.getElementById("walkthrough-btn");

const viewport3d = new Viewport3D(document.getElementById("viewport-3d"), {
  onWalkthroughLockChange: (locked) => {
    walkthroughOverlay.hidden = !locked;
    walkthroughBtn.classList.toggle("active", locked);
    if (locked) {
      roomBuilder.setCeilingVisible(true);
      statusTip.textContent = "Walkthrough: WASD to move, mouse to look, Esc to exit.";
    } else {
      statusTip.textContent = TOOL_TIPS[editor2d.tool] || "Tip: drag to pan, scroll to zoom.";
    }
  },
});
const roomBuilder = new RoomBuilder(viewport3d.scene);
const furnitureManager = new FurnitureManager(viewport3d.scene);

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
  onWallSegmentAdded: ({ start, end }) => {
    store.update((draft) => {
      draft.walls.push({
        id: generateId("wall"),
        start: [start.x, start.y],
        end: [end.x, end.y],
        thickness: DEFAULT_WALL_THICKNESS,
        height: DEFAULT_WALL_HEIGHT,
      });
    }, { label: "draw wall" });
  },
  onWallUpdate: (wallId, patch) => {
    store.update((draft) => {
      const wall = draft.walls.find((w) => w.id === wallId);
      if (!wall) return;
      if (patch.start) wall.start = [patch.start.x, patch.start.y];
      if (patch.end) wall.end = [patch.end.x, patch.end.y];
    }, { label: "move wall" });
  },
  onOpeningAdded: ({ wallId, type, position }) => {
    const defaults = OPENING_DEFAULTS[type];
    store.update((draft) => {
      draft.openings.push({
        id: generateId(type),
        wallId,
        type,
        position,
        width: defaults.width,
        height: defaults.height,
        sill: defaults.sill,
      });
    }, { label: `add ${type}` });
  },
  onOpeningUpdate: (openingId, patch) => {
    store.update((draft) => {
      const opening = draft.openings.find((o) => o.id === openingId);
      if (opening) Object.assign(opening, patch);
    }, { label: "move opening" });
  },
  onFurnitureDropped: (drop) => handleFurnitureDropped(drop),
  onFurnitureUpdate: (furnitureId, patch) => {
    store.update((draft) => {
      const item = draft.furniture.find((f) => f.id === furnitureId);
      if (item) Object.assign(item, patch);
    }, { label: "move furniture" });
  },
  onSelectionChange: (element) => {
    selectedElement = element;
    furnitureManager.setSelected(element?.kind === "furniture" ? element.id : null);
    renderInspector(store.getModel());
  },
});

// --- Mood board ------------------------------------------------------------
const moodboardCanvas = document.getElementById("moodboard-canvas");
const moodboardEmptyMsg = document.getElementById("moodboard-empty-msg");
let selectedMoodboardImageId = null;

function addMoodboardImages(files, atWorld) {
  let index = 0;
  for (const file of files) {
    loadImageFile(file)
      .then(({ src, width, height }) => {
        const cascade = index++ * 22;
        const x = (atWorld?.x ?? moodboard.centerWorld().x) - width / 2 + cascade;
        const y = (atWorld?.y ?? moodboard.centerWorld().y) - height / 2 + cascade;
        store.update((draft) => {
          draft.moodboard.images.push({ id: generateId("img"), src, x, y, width, height });
        }, { label: "add mood board image" });
      })
      .catch((err) => window.alert(err.message));
  }
}

const moodboard = new MoodBoard(moodboardCanvas, {
  onImageUpdate: (imageId, patch) => {
    store.update((draft) => {
      const item = draft.moodboard.images.find((i) => i.id === imageId);
      if (item) Object.assign(item, patch);
    }, { label: "move mood board image" });
  },
  onImageDeleted: (imageId) => {
    store.update((draft) => {
      draft.moodboard.images = draft.moodboard.images.filter((i) => i.id !== imageId);
    }, { label: "delete mood board image" });
  },
  onStrokeAdded: (stroke) => {
    store.update((draft) => {
      draft.moodboard.strokes.push({ id: generateId("stroke"), ...stroke });
    }, { label: "sketch" });
  },
  onStrokesErased: (strokeIds) => {
    const ids = new Set(strokeIds);
    store.update((draft) => {
      draft.moodboard.strokes = draft.moodboard.strokes.filter((s) => !ids.has(s.id));
    }, { label: "erase sketch" });
  },
  onSelectionChange: (imageId) => {
    selectedMoodboardImageId = imageId;
  },
  onFilesDropped: (files, world) => addMoodboardImages(files, world),
  onClearBoard: () => {
    store.update((draft) => {
      draft.moodboard.images = [];
      draft.moodboard.strokes = [];
    }, { label: "clear mood board" });
  },
});

const moodboardAddImageBtn = document.getElementById("moodboard-add-image-btn");
const moodboardFileInput = document.getElementById("moodboard-file-input");
moodboardAddImageBtn.addEventListener("click", () => moodboardFileInput.click());
moodboardFileInput.addEventListener("change", () => {
  addMoodboardImages([...moodboardFileInput.files]);
  moodboardFileInput.value = "";
});

const boardToolSelectBtn = document.getElementById("board-tool-select-btn");
const boardToolPenBtn = document.getElementById("board-tool-pen-btn");
const boardToolEraserBtn = document.getElementById("board-tool-eraser-btn");
const boardToolButtons = { select: boardToolSelectBtn, pen: boardToolPenBtn, eraser: boardToolEraserBtn };
function setBoardTool(tool) {
  moodboard.setTool(tool);
  for (const [name, btn] of Object.entries(boardToolButtons)) btn.classList.toggle("active", name === tool);
}
boardToolSelectBtn.addEventListener("click", () => setBoardTool("select"));
boardToolPenBtn.addEventListener("click", () => setBoardTool("pen"));
boardToolEraserBtn.addEventListener("click", () => setBoardTool("eraser"));

const PEN_COLORS = ["#2b2620", "#c9622f", "#3c6e5e", "#4a7a94", "#9fb3c2", "#c9a98f", "#ffffff"];
const penColorSwatches = document.getElementById("pen-color-swatches");
for (const color of PEN_COLORS) {
  const btn = document.createElement("button");
  btn.type = "button";
  btn.className = "swatch";
  btn.title = color;
  btn.style.background = color;
  btn.addEventListener("click", () => {
    moodboard.setPenColor(color);
    for (const b of penColorSwatches.querySelectorAll("button.swatch")) b.classList.toggle("active", b === btn);
  });
  penColorSwatches.appendChild(btn);
}
penColorSwatches.querySelector("button.swatch").classList.add("active");

const penSizeInput = document.getElementById("pen-size");
penSizeInput.addEventListener("input", () => moodboard.setPenSize(parseFloat(penSizeInput.value)));

document.getElementById("moodboard-clear-btn").addEventListener("click", () => {
  if (store.getModel().moodboard.images.length === 0 && store.getModel().moodboard.strokes.length === 0) return;
  moodboard.clearBoard();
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
  setTool("calibrate");
  statusTip.textContent = "Tip: click two points on the underlay along a wall you know the real length of.";
});

// --- Tools: select / wall / door / window ----------------------------------
const toolSelectBtn = document.getElementById("tool-select-btn");
const toolWallBtn = document.getElementById("tool-wall-btn");
const toolDoorBtn = document.getElementById("tool-door-btn");
const toolWindowBtn = document.getElementById("tool-window-btn");
const toolButtons = { select: toolSelectBtn, wall: toolWallBtn, door: toolDoorBtn, window: toolWindowBtn, calibrate: null };

const TOOL_TIPS = {
  select: "Tip: drag to pan, scroll to zoom. Click a wall or opening to select it.",
  wall: "Tip: click to place wall points. Double-click, Enter, or Esc to finish.",
  door: "Tip: click a wall to place a door on it.",
  window: "Tip: click a wall to place a window on it.",
};

function setTool(tool) {
  editor2d.setTool(tool);
  for (const [name, btn] of Object.entries(toolButtons)) {
    if (btn) btn.classList.toggle("active", name === tool);
  }
  if (TOOL_TIPS[tool]) statusTip.textContent = TOOL_TIPS[tool];
}

toolSelectBtn.addEventListener("click", () => {
  setActiveView("2d");
  setTool("select");
});
toolWallBtn.addEventListener("click", () => {
  setActiveView("2d");
  setTool("wall");
});
toolDoorBtn.addEventListener("click", () => {
  setActiveView("2d");
  setTool("door");
});
toolWindowBtn.addEventListener("click", () => {
  setActiveView("2d");
  setTool("window");
});

// --- Furniture catalog: build the DOM, wire drag sources + search ---------
const furnitureCatalogEl = document.getElementById("furniture-catalog");
const furnitureSearchInput = document.getElementById("furniture-search");

function handleFurnitureDropped({ type, position }) {
  const item = getCatalogItem(type);
  if (!item) return;
  store.update((draft) => {
    draft.furniture.push({
      id: generateId(type),
      type,
      position: [position.x, position.y],
      rotation: 0,
      dimensions: [...item.dimensions],
      color: toHexColor(defaultColorFor(type)),
      material: "",
    });
  }, { label: `place ${item.label}` });
}

function buildFurnitureCatalogUI() {
  for (const category of FURNITURE_CATALOG) {
    const categoryEl = document.createElement("div");
    categoryEl.className = "catalog-category";

    const header = document.createElement("button");
    header.type = "button";
    header.className = "catalog-category__header";
    header.innerHTML = `${category.category} <svg viewBox="0 0 24 24" width="12" height="12"><path fill="currentColor" d="M7 10l5 5 5-5z"/></svg>`;
    header.addEventListener("click", () => categoryEl.classList.toggle("collapsed"));
    categoryEl.appendChild(header);

    const itemsEl = document.createElement("div");
    itemsEl.className = "catalog-category__items";
    for (const item of category.items) {
      const itemEl = document.createElement("div");
      itemEl.className = "catalog-item";
      itemEl.draggable = true;
      itemEl.dataset.type = item.type;
      itemEl.dataset.label = item.label.toLowerCase();
      itemEl.innerHTML = `
        <span class="catalog-item__swatch" style="background:${toHexColor(defaultColorFor(item.type))}"></span>
        <span class="catalog-item__label">${item.label}</span>
        <span class="catalog-item__dims">${item.dimensions[0].toFixed(2)}×${item.dimensions[1].toFixed(2)}m</span>
      `;
      itemEl.addEventListener("dragstart", (e) => {
        e.dataTransfer.setData("application/x-furniture-type", item.type);
        e.dataTransfer.effectAllowed = "copy";
      });
      itemEl.addEventListener("click", () => {
        setActiveView("2d");
        const model = store.getModel();
        const xs = model.walls.flatMap((w) => [w.start[0], w.end[0]]);
        const ys = model.walls.flatMap((w) => [w.start[1], w.end[1]]);
        const position = xs.length
          ? { x: (Math.min(...xs) + Math.max(...xs)) / 2, y: (Math.min(...ys) + Math.max(...ys)) / 2 }
          : { x: 0, y: 0 };
        handleFurnitureDropped({ type: item.type, position });
      });
      itemsEl.appendChild(itemEl);
    }
    categoryEl.appendChild(itemsEl);
    furnitureCatalogEl.appendChild(categoryEl);
  }
}
buildFurnitureCatalogUI();

furnitureSearchInput.addEventListener("input", () => {
  const query = furnitureSearchInput.value.trim().toLowerCase();
  for (const categoryEl of furnitureCatalogEl.querySelectorAll(".catalog-category")) {
    let anyVisible = false;
    for (const itemEl of categoryEl.querySelectorAll(".catalog-item")) {
      const matches = !query || itemEl.dataset.label.includes(query);
      itemEl.style.display = matches ? "" : "none";
      if (matches) anyVisible = true;
    }
    categoryEl.style.display = anyVisible ? "" : "none";
    categoryEl.classList.toggle("collapsed", !!query ? false : categoryEl.classList.contains("collapsed"));
  }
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
  setTool("select");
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

function isTypingTarget(e) {
  const tag = e.target.tagName;
  return tag === "INPUT" || tag === "TEXTAREA" || e.target.isContentEditable;
}

window.addEventListener("keydown", (e) => {
  const mod = e.ctrlKey || e.metaKey;
  if (mod) {
    if (e.key.toLowerCase() === "z" && !e.shiftKey) {
      e.preventDefault();
      store.undo();
    } else if (e.key.toLowerCase() === "y" || (e.key.toLowerCase() === "z" && e.shiftKey)) {
      e.preventDefault();
      store.redo();
    }
    return;
  }
  if (isTypingTarget(e)) return;

  if (e.key === "Escape") {
    if (!calibrationPopover.hidden) closeCalibrationPopover();
    else editor2d.cancelActiveDraw();
  } else if (e.key.toLowerCase() === "v") {
    setActiveView("2d");
    setTool("select");
  } else if (e.key.toLowerCase() === "w") {
    setActiveView("2d");
    setTool("wall");
  } else if (e.key.toLowerCase() === "d") {
    setActiveView("2d");
    setTool("door");
  } else if (e.key.toLowerCase() === "n") {
    setActiveView("2d");
    setTool("window");
  } else if ((e.key === "Delete" || e.key === "Backspace") && selectedElement) {
    e.preventDefault();
    deleteSelected();
  } else if ((e.key === "Delete" || e.key === "Backspace") && selectedMoodboardImageId) {
    e.preventDefault();
    moodboard.deleteSelected();
  }
});

// --- Top bar: 2D / 3D / Board toggle ------------------------------------
const view2dBtn = document.getElementById("view-2d-btn");
const view3dBtn = document.getElementById("view-3d-btn");
const viewBoardBtn = document.getElementById("view-board-btn");
const editor2dContainer = document.getElementById("editor-2d");
const viewport3dEl = document.getElementById("viewport-3d");
const moodboardContainer = document.getElementById("moodboard");
const panelMoodboard = document.getElementById("panel-moodboard");
function setActiveView(view) {
  view3dBtn.classList.toggle("active", view === "3d");
  view2dBtn.classList.toggle("active", view === "2d");
  viewBoardBtn.classList.toggle("active", view === "board");
  viewport3dEl.hidden = view !== "3d";
  editor2dContainer.hidden = view !== "2d";
  moodboardContainer.hidden = view !== "board";
  panelMoodboard.hidden = view !== "board";

  if (view === "2d") {
    editor2d.resize();
    return;
  }
  if (view === "board") {
    moodboard.resize();
    return;
  }

  const model = store.getModel();
  if (model.walls.length === 0) return;
  const xs = model.walls.flatMap((w) => [w.start[0], w.end[0]]);
  const ys = model.walls.flatMap((w) => [w.start[1], w.end[1]]);
  const heights = model.walls.map((w) => w.height);
  viewport3d.frameRoom({
    minX: Math.min(...xs),
    maxX: Math.max(...xs),
    minZ: Math.min(...ys),
    maxZ: Math.max(...ys),
    maxHeight: Math.max(...heights),
  });
}
view3dBtn.addEventListener("click", () => setActiveView("3d"));
view2dBtn.addEventListener("click", () => setActiveView("2d"));
viewBoardBtn.addEventListener("click", () => setActiveView("board"));
setActiveView("3d");

// --- Ceiling visibility toggle (orbit view hides it so you can see in) --
const ceilingToggle = document.getElementById("ceiling-toggle");
ceilingToggle.addEventListener("click", () => {
  const visible = !roomBuilder.ceilingVisible;
  roomBuilder.setCeilingVisible(visible);
  ceilingToggle.textContent = visible ? "Ceiling: on" : "Ceiling: off";
});

// --- Walkthrough: first-person WASD + mouse look ---------------------------
walkthroughBtn.addEventListener("click", () => {
  if (viewport3d.walkthrough.active) {
    viewport3d.exitWalkthrough();
    return;
  }
  setActiveView("3d");
  const model = store.getModel();
  const xs = model.walls.flatMap((w) => [w.start[0], w.end[0]]);
  const ys = model.walls.flatMap((w) => [w.start[1], w.end[1]]);
  const start = xs.length
    ? { x: (Math.min(...xs) + Math.max(...xs)) / 2, z: (Math.min(...ys) + Math.max(...ys)) / 2 }
    : { x: 0, z: 0 };
  viewport3d.enterWalkthrough(start);
});

// --- Save / Load / Export -------------------------------------------------
function downloadBlob(blob, filename) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

function safeFileBase(name) {
  return (name || "design").trim().replace(/[^a-z0-9-_]+/gi, "-").replace(/^-+|-+$/g, "") || "design";
}

const saveBtn = document.getElementById("save-btn");
const loadBtn = document.getElementById("load-btn");
const loadFileInput = document.getElementById("load-file-input");
const exportBtn = document.getElementById("export-btn");

saveBtn.addEventListener("click", () => {
  const model = store.getModel();
  const json = JSON.stringify(model, null, 2);
  downloadBlob(new Blob([json], { type: "application/json" }), `${safeFileBase(model.project.name)}.json`);
});

loadBtn.addEventListener("click", () => loadFileInput.click());
loadFileInput.addEventListener("change", () => {
  const file = loadFileInput.files[0];
  if (!file) return;
  const reader = new FileReader();
  reader.onload = () => {
    try {
      const parsed = JSON.parse(reader.result);
      if (!parsed || typeof parsed !== "object" || !Array.isArray(parsed.walls)) {
        throw new Error("This file doesn't look like an Atelier design.");
      }
      const model = { ...createEmptyModel(), ...parsed };
      store.load(model);
      selectedElement = null;
      editor2d.clearSelection();
      furnitureManager.setSelected(null);
      statusTip.textContent = `Loaded "${model.project.name}".`;
    } catch (err) {
      window.alert(`Couldn't load that file: ${err.message}`);
    }
  };
  reader.readAsText(file);
  loadFileInput.value = "";
});

exportBtn.addEventListener("click", () => {
  setActiveView("3d");
  requestAnimationFrame(() => {
    const dataUrl = viewport3d.captureImage();
    const a = document.createElement("a");
    a.href = dataUrl;
    a.download = `${safeFileBase(store.getModel().project.name)}.png`;
    document.body.appendChild(a);
    a.click();
    a.remove();
  });
});

// --- Furniture list (for a proposal) ---------------------------------------
const furnitureListBtn = document.getElementById("furniture-list-btn");
const furnitureListModal = document.getElementById("furniture-list-modal");
const furnitureListCloseBtn = document.getElementById("furniture-list-close-btn");
const furnitureListTbody = document.getElementById("furniture-list-tbody");
const furnitureListTotal = document.getElementById("furniture-list-total");
const furnitureListEmpty = document.getElementById("furniture-list-empty");
const furnitureListTable = document.getElementById("furniture-list-table");
const furnitureListCsvBtn = document.getElementById("furniture-list-csv-btn");
const furnitureListTitle = document.getElementById("furniture-list-title");

function groupFurnitureForList(furniture) {
  const groups = new Map();
  for (const item of furniture) {
    const catalogItem = getCatalogItem(item.type);
    const name = catalogItem?.label || item.type;
    const dims = item.dimensions.map((d) => d.toFixed(2)).join(" × ");
    const key = `${name}|${dims}|${item.price || 0}`;
    if (!groups.has(key)) groups.set(key, { name, dims, price: item.price || 0, qty: 0 });
    groups.get(key).qty += 1;
  }
  return [...groups.values()];
}

function currentFurnitureList() {
  return groupFurnitureForList(store.getModel().furniture);
}

function renderFurnitureList() {
  const rows = currentFurnitureList();
  furnitureListTitle.textContent = `Furniture List — ${store.getModel().project.name}`;
  furnitureListTable.hidden = rows.length === 0;
  furnitureListEmpty.hidden = rows.length > 0;
  furnitureListTbody.innerHTML = "";
  let total = 0;
  let anyPriced = false;
  for (const row of rows) {
    const subtotal = row.price * row.qty;
    if (row.price > 0) anyPriced = true;
    total += subtotal;
    const tr = document.createElement("tr");
    const cells = [row.name, row.dims, String(row.qty), row.price > 0 ? `$${row.price.toFixed(2)}` : "—", subtotal > 0 ? `$${subtotal.toFixed(2)}` : "—"];
    for (const text of cells) {
      const td = document.createElement("td");
      td.textContent = text;
      tr.appendChild(td);
    }
    furnitureListTbody.appendChild(tr);
  }
  furnitureListTotal.textContent = anyPriced ? `$${total.toFixed(2)}` : "—";
}

furnitureListBtn.addEventListener("click", () => {
  renderFurnitureList();
  furnitureListModal.hidden = false;
});
furnitureListCloseBtn.addEventListener("click", () => { furnitureListModal.hidden = true; });
furnitureListModal.addEventListener("click", (e) => {
  if (e.target === furnitureListModal) furnitureListModal.hidden = true;
});

furnitureListCsvBtn.addEventListener("click", () => {
  const rows = currentFurnitureList();
  const csvEscape = (v) => `"${String(v).replace(/"/g, '""')}"`;
  const lines = [["Item", "Dimensions (m)", "Qty", "Price", "Subtotal"].map(csvEscape).join(",")];
  for (const row of rows) {
    const subtotal = row.price * row.qty;
    lines.push([row.name, row.dims, row.qty, row.price.toFixed(2), subtotal.toFixed(2)].map(csvEscape).join(","));
  }
  downloadBlob(new Blob([lines.join("\n")], { type: "text/csv" }), `${safeFileBase(store.getModel().project.name)}-furniture-list.csv`);
});

// --- Inspector: wall properties -------------------------------------------
const inspectorEmpty = document.getElementById("inspector-empty");
const inspectorWall = document.getElementById("inspector-wall");
const wallStartX = document.getElementById("wall-start-x");
const wallStartY = document.getElementById("wall-start-y");
const wallEndX = document.getElementById("wall-end-x");
const wallEndY = document.getElementById("wall-end-y");
const wallThickness = document.getElementById("wall-thickness");
const wallHeight = document.getElementById("wall-height");
const wallLengthReadout = document.getElementById("wall-length-readout");
const wallDeleteBtn = document.getElementById("wall-delete-btn");

function deleteWall(wallId) {
  store.update((draft) => {
    draft.walls = draft.walls.filter((w) => w.id !== wallId);
    draft.openings = draft.openings.filter((o) => o.wallId !== wallId);
  }, { label: "delete wall" });
  editor2d.clearSelection();
  selectedElement = null;
}

function deleteSelected() {
  if (!selectedElement) return;
  if (selectedElement.kind === "wall") deleteWall(selectedElement.id);
  else if (selectedElement.kind === "opening") deleteOpening(selectedElement.id);
  else if (selectedElement.kind === "furniture") deleteFurniture(selectedElement.id);
}

wallDeleteBtn.addEventListener("click", () => {
  if (selectedElement?.kind === "wall") deleteWall(selectedElement.id);
});

function updateSelectedWall(patch) {
  if (selectedElement?.kind !== "wall") return;
  store.update((draft) => {
    const wall = draft.walls.find((w) => w.id === selectedElement.id);
    if (wall) Object.assign(wall, patch);
  }, { label: "edit wall" });
}

wallStartX.addEventListener("change", () => updateSelectedWall({ start: [parseFloat(wallStartX.value) || 0, parseFloat(wallStartY.value) || 0] }));
wallStartY.addEventListener("change", () => updateSelectedWall({ start: [parseFloat(wallStartX.value) || 0, parseFloat(wallStartY.value) || 0] }));
wallEndX.addEventListener("change", () => updateSelectedWall({ end: [parseFloat(wallEndX.value) || 0, parseFloat(wallEndY.value) || 0] }));
wallEndY.addEventListener("change", () => updateSelectedWall({ end: [parseFloat(wallEndX.value) || 0, parseFloat(wallEndY.value) || 0] }));
wallThickness.addEventListener("change", () => updateSelectedWall({ thickness: Math.max(0.02, parseFloat(wallThickness.value) || DEFAULT_WALL_THICKNESS) }));
wallHeight.addEventListener("change", () => updateSelectedWall({ height: Math.max(0.1, parseFloat(wallHeight.value) || DEFAULT_WALL_HEIGHT) }));

// --- Inspector: opening (door/window) properties ---------------------------
const inspectorOpening = document.getElementById("inspector-opening");
const openingTypeLabel = document.getElementById("opening-type-label");
const openingOffset = document.getElementById("opening-offset");
const openingWidth = document.getElementById("opening-width");
const openingHeight = document.getElementById("opening-height");
const openingSill = document.getElementById("opening-sill");
const openingSillField = document.getElementById("opening-sill-field");
const openingDeleteBtn = document.getElementById("opening-delete-btn");

function deleteOpening(openingId) {
  store.update((draft) => {
    draft.openings = draft.openings.filter((o) => o.id !== openingId);
  }, { label: "delete opening" });
  editor2d.clearSelection();
  selectedElement = null;
}

openingDeleteBtn.addEventListener("click", () => {
  if (selectedElement?.kind === "opening") deleteOpening(selectedElement.id);
});

function updateSelectedOpening(patch) {
  if (selectedElement?.kind !== "opening") return;
  store.update((draft) => {
    const opening = draft.openings.find((o) => o.id === selectedElement.id);
    if (opening) Object.assign(opening, patch);
  }, { label: "edit opening" });
}

function currentSelectedWallLength() {
  const opening = store.getModel().openings.find((o) => o.id === selectedElement?.id);
  const wall = opening && store.getModel().walls.find((w) => w.id === opening.wallId);
  return wall ? Math.hypot(wall.end[0] - wall.start[0], wall.end[1] - wall.start[1]) : 0;
}

openingOffset.addEventListener("change", () => {
  const length = currentSelectedWallLength();
  if (length <= 0) return;
  const offset = Math.max(0, parseFloat(openingOffset.value) || 0);
  updateSelectedOpening({ position: Math.max(0, Math.min(1, offset / length)) });
});
openingWidth.addEventListener("change", () => updateSelectedOpening({ width: Math.max(0.1, parseFloat(openingWidth.value) || 0.9) }));
openingHeight.addEventListener("change", () => updateSelectedOpening({ height: Math.max(0.1, parseFloat(openingHeight.value) || 1) }));
openingSill.addEventListener("change", () => updateSelectedOpening({ sill: Math.max(0, parseFloat(openingSill.value) || 0) }));

// --- Inspector: furniture properties ---------------------------------------
const inspectorFurniture = document.getElementById("inspector-furniture");
const furnitureTypeLabel = document.getElementById("furniture-type-label");
const furnitureX = document.getElementById("furniture-x");
const furnitureY = document.getElementById("furniture-y");
const furnitureRotation = document.getElementById("furniture-rotation");
const furnitureWidth = document.getElementById("furniture-width");
const furnitureDepth = document.getElementById("furniture-depth");
const furnitureHeight = document.getElementById("furniture-height");
const furnitureColor = document.getElementById("furniture-color");
const furniturePrice = document.getElementById("furniture-price");
const furnitureDeleteBtn = document.getElementById("furniture-delete-btn");

function deleteFurniture(furnitureId) {
  store.update((draft) => {
    draft.furniture = draft.furniture.filter((f) => f.id !== furnitureId);
  }, { label: "delete furniture" });
  editor2d.clearSelection();
  furnitureManager.setSelected(null);
  selectedElement = null;
}

furnitureDeleteBtn.addEventListener("click", () => {
  if (selectedElement?.kind === "furniture") deleteFurniture(selectedElement.id);
});

function updateSelectedFurniture(patch) {
  if (selectedElement?.kind !== "furniture") return;
  store.update((draft) => {
    const item = draft.furniture.find((f) => f.id === selectedElement.id);
    if (item) Object.assign(item, patch);
  }, { label: "edit furniture" });
}

furnitureX.addEventListener("change", () => updateSelectedFurniture({ position: [parseFloat(furnitureX.value) || 0, parseFloat(furnitureY.value) || 0] }));
furnitureY.addEventListener("change", () => updateSelectedFurniture({ position: [parseFloat(furnitureX.value) || 0, parseFloat(furnitureY.value) || 0] }));
furnitureRotation.addEventListener("change", () => updateSelectedFurniture({ rotation: ((parseFloat(furnitureRotation.value) || 0) * Math.PI) / 180 }));
furnitureWidth.addEventListener("change", () => {
  const item = store.getModel().furniture.find((f) => f.id === selectedElement?.id);
  if (item) updateSelectedFurniture({ dimensions: [Math.max(0.05, parseFloat(furnitureWidth.value) || item.dimensions[0]), item.dimensions[1], item.dimensions[2]] });
});
furnitureDepth.addEventListener("change", () => {
  const item = store.getModel().furniture.find((f) => f.id === selectedElement?.id);
  if (item) updateSelectedFurniture({ dimensions: [item.dimensions[0], Math.max(0.05, parseFloat(furnitureDepth.value) || item.dimensions[1]), item.dimensions[2]] });
});
furnitureHeight.addEventListener("change", () => {
  const item = store.getModel().furniture.find((f) => f.id === selectedElement?.id);
  if (item) updateSelectedFurniture({ dimensions: [item.dimensions[0], item.dimensions[1], Math.max(0.02, parseFloat(furnitureHeight.value) || item.dimensions[2])] });
});
furnitureColor.addEventListener("input", () => updateSelectedFurniture({ color: furnitureColor.value }));
furniturePrice.addEventListener("change", () => updateSelectedFurniture({ price: Math.max(0, parseFloat(furniturePrice.value) || 0) }));

const furniturePhotoUploadBtn = document.getElementById("furniture-photo-upload-btn");
const furniturePhotoFileInput = document.getElementById("furniture-photo-file-input");
const furniturePhotoPreview = document.getElementById("furniture-photo-preview");
const furniturePhotoThumb = document.getElementById("furniture-photo-thumb");
const furniturePhotoRemoveBtn = document.getElementById("furniture-photo-remove-btn");

furniturePhotoUploadBtn.addEventListener("click", () => furniturePhotoFileInput.click());
furniturePhotoFileInput.addEventListener("change", async () => {
  const file = furniturePhotoFileInput.files[0];
  furniturePhotoFileInput.value = "";
  const item = store.getModel().furniture.find((f) => f.id === selectedElement?.id);
  if (!file || !item) return;
  try {
    const img = await readImageFile(file);
    const aspect = item.dimensions[0] / item.dimensions[2];
    const photoSrc = coverCropDataURL(img, aspect, 640);
    const color = averageColorHex(img);
    updateSelectedFurniture({ photoSrc, color });
  } catch (err) {
    window.alert(err.message);
  }
});
furniturePhotoRemoveBtn.addEventListener("click", () => {
  const item = store.getModel().furniture.find((f) => f.id === selectedElement?.id);
  if (!item) return;
  updateSelectedFurniture({ photoSrc: "", color: toHexColor(defaultColorFor(item.type)) });
});

function renderInspector(model) {
  const wall = selectedElement?.kind === "wall" ? model.walls.find((w) => w.id === selectedElement.id) : null;
  const opening = selectedElement?.kind === "opening" ? model.openings.find((o) => o.id === selectedElement.id) : null;
  const furniture = selectedElement?.kind === "furniture" ? model.furniture.find((f) => f.id === selectedElement.id) : null;

  inspectorEmpty.hidden = !!wall || !!opening || !!furniture;
  inspectorWall.hidden = !wall;
  inspectorOpening.hidden = !opening;
  inspectorFurniture.hidden = !furniture;

  if (wall) {
    const active = document.activeElement;
    const fields = { "wall-start-x": wall.start[0], "wall-start-y": wall.start[1], "wall-end-x": wall.end[0], "wall-end-y": wall.end[1], "wall-thickness": wall.thickness, "wall-height": wall.height };
    for (const [id, value] of Object.entries(fields)) {
      const el = document.getElementById(id);
      if (el !== active) el.value = value.toFixed(2);
    }
    const length = Math.hypot(wall.end[0] - wall.start[0], wall.end[1] - wall.start[1]);
    const units = model.project.units;
    wallLengthReadout.textContent = units === "metric" ? `${length.toFixed(2)} m` : `${(length / METERS_PER_FOOT).toFixed(2)} ft`;
  }

  if (opening) {
    const wallForOpening = model.walls.find((w) => w.id === opening.wallId);
    const wallLength = wallForOpening ? Math.hypot(wallForOpening.end[0] - wallForOpening.start[0], wallForOpening.end[1] - wallForOpening.start[1]) : 0;
    openingTypeLabel.textContent = opening.type === "door" ? "Door" : "Window";
    openingSillField.hidden = opening.type === "door";
    const active = document.activeElement;
    const fields = { "opening-offset": opening.position * wallLength, "opening-width": opening.width, "opening-height": opening.height, "opening-sill": opening.sill };
    for (const [id, value] of Object.entries(fields)) {
      const el = document.getElementById(id);
      if (el !== active) el.value = value.toFixed(2);
    }
  }

  if (furniture) {
    const catalogItem = getCatalogItem(furniture.type);
    furnitureTypeLabel.textContent = catalogItem?.label || furniture.type;
    const active = document.activeElement;
    if (furnitureX !== active) furnitureX.value = furniture.position[0].toFixed(2);
    if (furnitureY !== active) furnitureY.value = furniture.position[1].toFixed(2);
    if (furnitureRotation !== active) furnitureRotation.value = Math.round((furniture.rotation * 180) / Math.PI);
    if (furnitureWidth !== active) furnitureWidth.value = furniture.dimensions[0].toFixed(2);
    if (furnitureDepth !== active) furnitureDepth.value = furniture.dimensions[1].toFixed(2);
    if (furnitureHeight !== active) furnitureHeight.value = furniture.dimensions[2].toFixed(2);
    if (furnitureColor !== active) furnitureColor.value = furniture.color || "#a89c86";
    if (furniturePrice !== active) furniturePrice.value = furniture.price || "";
    furniturePhotoPreview.hidden = !furniture.photoSrc;
    if (furniture.photoSrc) furniturePhotoThumb.src = furniture.photoSrc;
  }
}

// --- Materials: wall paint / floor / ceiling swatches ----------------------
function buildSwatchRow(container, presets, currentKeyGetter, onPick, { allowCustomColor = true } = {}) {
  container.innerHTML = "";
  for (const preset of presets) {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "swatch";
    btn.title = preset.label;
    btn.dataset.key = preset.key;
    btn.style.background = preset.swatch || preset.key;
    btn.addEventListener("click", () => onPick(preset.key));
    container.appendChild(btn);
  }
  if (allowCustomColor) {
    const custom = document.createElement("input");
    custom.type = "color";
    custom.className = "swatch";
    custom.title = "Custom color";
    custom.addEventListener("input", () => onPick(custom.value));
    container.appendChild(custom);
  }

  return () => {
    const currentKey = currentKeyGetter();
    for (const btn of container.querySelectorAll("button.swatch")) {
      btn.classList.toggle("active", btn.dataset.key === currentKey);
    }
  };
}

const wallPaintSwatches = document.getElementById("wall-paint-swatches");
const wallPatternSwatches = document.getElementById("wall-pattern-swatches");
const floorSwatches = document.getElementById("floor-swatches");
const ceilingPaintSwatches = document.getElementById("ceiling-paint-swatches");

function setWallPaint(key) {
  store.update((draft) => { draft.materials.walls = key; }, { label: "set wall color" });
}
function setWallPattern(key) {
  store.update((draft) => { draft.materials.wallPattern = key; }, { label: "set wall pattern" });
}
function setFloorMaterial(key) {
  store.update((draft) => { draft.materials.floor = key; }, { label: "set floor material" });
}
function setCeilingPaint(key) {
  store.update((draft) => { draft.materials.ceiling = key; }, { label: "set ceiling color" });
}

const refreshWallSwatches = buildSwatchRow(wallPaintSwatches, WALL_PAINT_PRESETS, () => store.getModel().materials.walls, setWallPaint);
const refreshWallPatternSwatches = buildSwatchRow(
  wallPatternSwatches,
  WALL_PATTERN_PRESETS,
  () => store.getModel().materials.wallPattern,
  setWallPattern,
  { allowCustomColor: false }
);
const refreshFloorSwatches = buildSwatchRow(floorSwatches, FLOOR_PRESETS, () => store.getModel().materials.floor, setFloorMaterial);
const refreshCeilingSwatches = buildSwatchRow(ceilingPaintSwatches, CEILING_PAINT_PRESETS, () => store.getModel().materials.ceiling, setCeilingPaint);

// --- Materials: custom wallpaper photo --------------------------------------
const wallPatternUploadBtn = document.getElementById("wall-pattern-upload-btn");
const wallPatternFileInput = document.getElementById("wall-pattern-file-input");
const wallPatternCustomPreview = document.getElementById("wall-pattern-custom-preview");
const wallPatternCustomThumb = document.getElementById("wall-pattern-custom-thumb");
const wallPatternScaleField = document.getElementById("wall-pattern-scale-field");
const wallPatternScaleInput = document.getElementById("wall-pattern-scale");

wallPatternUploadBtn.addEventListener("click", () => wallPatternFileInput.click());
wallPatternFileInput.addEventListener("change", async () => {
  const file = wallPatternFileInput.files[0];
  wallPatternFileInput.value = "";
  if (!file) return;
  try {
    const img = await readImageFile(file);
    const src = toDataURL(img, 700);
    store.update((draft) => {
      draft.materials.wallCustomImage = src;
      draft.materials.wallPattern = "custom";
    }, { label: "upload wallpaper photo" });
  } catch (err) {
    window.alert(err.message);
  }
});
wallPatternCustomPreview.addEventListener("click", () => setWallPattern("custom"));
wallPatternScaleInput.addEventListener("change", () => {
  store.update((draft) => {
    draft.materials.wallPatternScale = parseFloat(wallPatternScaleInput.value) || 1;
  }, { label: "set wallpaper scale" });
});

function refreshWallPatternCustom() {
  const materials = store.getModel().materials;
  wallPatternCustomPreview.hidden = !materials.wallCustomImage;
  if (materials.wallCustomImage) wallPatternCustomThumb.src = materials.wallCustomImage;
  wallPatternScaleField.hidden = materials.wallPattern !== "custom";
  if (document.activeElement !== wallPatternScaleInput) wallPatternScaleInput.value = materials.wallPatternScale || 1;
}

// --- Lighting: sun (azimuth/elevation/intensity) + lamps -------------------
const sunAzimuth = document.getElementById("sun-azimuth");
const sunElevation = document.getElementById("sun-elevation");
const sunIntensity = document.getElementById("sun-intensity");
const addLampBtn = document.getElementById("add-lamp-btn");
const lampListEl = document.getElementById("lamp-list");

function azElToDirection(azDeg, elDeg) {
  const az = (azDeg * Math.PI) / 180;
  const el = (elDeg * Math.PI) / 180;
  return [Math.cos(el) * Math.cos(az), Math.sin(el), Math.cos(el) * Math.sin(az)];
}
function directionToAzEl([x, y, z]) {
  const len = Math.hypot(x, y, z) || 1;
  const el = (Math.asin(Math.max(-1, Math.min(1, y / len))) * 180) / Math.PI;
  let az = (Math.atan2(z / len, x / len) * 180) / Math.PI;
  if (az < 0) az += 360;
  return { az, el };
}

function previewSun() {
  const direction = azElToDirection(parseFloat(sunAzimuth.value), parseFloat(sunElevation.value));
  viewport3d.setSun(direction, parseFloat(sunIntensity.value));
}
function commitSun() {
  const direction = azElToDirection(parseFloat(sunAzimuth.value), parseFloat(sunElevation.value));
  store.update((draft) => {
    draft.lighting.sunDirection = direction;
    draft.lighting.sunIntensity = parseFloat(sunIntensity.value);
  }, { label: "adjust sun" });
}
for (const el of [sunAzimuth, sunElevation, sunIntensity]) {
  el.addEventListener("input", previewSun);
  el.addEventListener("change", commitSun);
}

addLampBtn.addEventListener("click", () => {
  const model = store.getModel();
  const xs = model.walls.flatMap((w) => [w.start[0], w.end[0]]);
  const ys = model.walls.flatMap((w) => [w.start[1], w.end[1]]);
  const cx = xs.length ? (Math.min(...xs) + Math.max(...xs)) / 2 : 0;
  const cy = ys.length ? (Math.min(...ys) + Math.max(...ys)) / 2 : 0;
  store.update((draft) => {
    draft.lighting.lamps.push({ id: generateId("lamp"), position: [cx, 2.0, cy], intensity: 0.5 });
  }, { label: "add lamp" });
});

function updateLampField(lampId, patch) {
  store.update((draft) => {
    const lamp = draft.lighting.lamps.find((l) => l.id === lampId);
    if (lamp) Object.assign(lamp, patch);
  }, { label: "edit lamp" });
}

let lampRowIds = "";
function renderLamps(model) {
  const lamps = model.lighting.lamps;
  const idsKey = lamps.map((l) => l.id).join(",");
  if (idsKey !== lampRowIds) {
    lampRowIds = idsKey;
    lampListEl.innerHTML = "";
    for (const lamp of lamps) {
      const row = document.createElement("div");
      row.className = "lamp-row";
      row.dataset.lampId = lamp.id;
      row.innerHTML = `
        <input type="number" step="0.1" title="X" class="lamp-x" />
        <input type="number" step="0.1" title="Y (height)" class="lamp-y" />
        <input type="number" step="0.1" title="Z" class="lamp-z" />
        <input type="number" step="0.1" min="0" title="Intensity" class="lamp-intensity" />
        <button type="button" title="Delete lamp">×</button>
      `;
      const [xEl, yEl, zEl, iEl] = row.querySelectorAll("input");
      xEl.addEventListener("change", () => updateLampField(lamp.id, { position: [parseFloat(xEl.value) || 0, parseFloat(yEl.value) || 0, parseFloat(zEl.value) || 0] }));
      yEl.addEventListener("change", () => updateLampField(lamp.id, { position: [parseFloat(xEl.value) || 0, parseFloat(yEl.value) || 0, parseFloat(zEl.value) || 0] }));
      zEl.addEventListener("change", () => updateLampField(lamp.id, { position: [parseFloat(xEl.value) || 0, parseFloat(yEl.value) || 0, parseFloat(zEl.value) || 0] }));
      iEl.addEventListener("change", () => updateLampField(lamp.id, { intensity: Math.max(0, parseFloat(iEl.value) || 0) }));
      row.querySelector("button").addEventListener("click", () => {
        store.update((draft) => {
          draft.lighting.lamps = draft.lighting.lamps.filter((l) => l.id !== lamp.id);
        }, { label: "delete lamp" });
      });
      lampListEl.appendChild(row);
    }
  }
  for (const lamp of lamps) {
    const row = lampListEl.querySelector(`[data-lamp-id="${lamp.id}"]`);
    if (!row) continue;
    const active = document.activeElement;
    const [xEl, yEl, zEl, iEl] = row.querySelectorAll("input");
    if (xEl !== active) xEl.value = lamp.position[0].toFixed(2);
    if (yEl !== active) yEl.value = lamp.position[1].toFixed(2);
    if (zEl !== active) zEl.value = lamp.position[2].toFixed(2);
    if (iEl !== active) iEl.value = lamp.intensity.toFixed(2);
  }
}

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
  roomBuilder.update(model);
  furnitureManager.update(model);
  moodboard.setModel(model);
  moodboardEmptyMsg.hidden = model.moodboard.images.length > 0 || model.moodboard.strokes.length > 0;
  renderInspector(model);
  editor2dEmptyMsg.hidden = !!model.floorplanImage;
  calibrateBtn.disabled = !model.floorplanImage;
  floorplanStatus.textContent = model.floorplanImage
    ? model.scale.pixelsPerMeter
      ? `Calibrated: ${model.scale.pixelsPerMeter.toFixed(1)} px/m`
      : "Floor plan loaded — set the scale to continue."
    : "No floor plan uploaded yet.";

  refreshWallSwatches();
  refreshWallPatternSwatches();
  refreshWallPatternCustom();
  refreshFloorSwatches();
  refreshCeilingSwatches();

  viewport3d.setSun(model.lighting.sunDirection, model.lighting.sunIntensity);
  const sunActive = document.activeElement;
  if (sunActive !== sunAzimuth && sunActive !== sunElevation && sunActive !== sunIntensity) {
    const { az, el } = directionToAzEl(model.lighting.sunDirection);
    sunAzimuth.value = az;
    sunElevation.value = el;
    sunIntensity.value = model.lighting.sunIntensity;
  }
  viewport3d.updateLamps(model.lighting.lamps);
  renderLamps(model);
}

store.subscribe(render);
render(store.getModel());

// Expose for debugging / next phases.
window.__app = { store, viewport3d, editor2d, roomBuilder, furnitureManager, moodboard };
