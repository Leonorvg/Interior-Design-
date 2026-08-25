// Single-source-of-truth JSON data model for the room design.
// Every edit in the app produces a new model object via Store.update();
// both the 2D and 3D views render from whatever the Store currently holds.

let idCounter = 0;
export function generateId(prefix = "id") {
  idCounter += 1;
  return `${prefix}_${Date.now().toString(36)}_${idCounter}`;
}

export function createEmptyModel() {
  return {
    project: { name: "Untitled Project", units: "metric" },
    scale: { pixelsPerMeter: 0 },
    floorplanImage: null,
    walls: [],
    openings: [],
    furniture: [],
    materials: { floor: "", walls: "", wallPattern: "", wallCustomImage: "", wallPatternScale: 1, ceiling: "" },
    moodboard: { images: [], strokes: [] },
    lighting: {
      sunDirection: [0.5, 1, 0.3],
      sunIntensity: 1.0,
      lamps: [],
    },
  };
}
