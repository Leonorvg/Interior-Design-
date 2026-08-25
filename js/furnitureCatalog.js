// Furniture catalog: categorized items with default real-world dimensions,
// plus parametric builders that turn (width, depth, height) into a
// recognizable Three.js group of primitives. No model files - everything
// is boxes/cylinders/cones arranged to read as the right piece of furniture.

import * as THREE from "three";

export const FURNITURE_CATALOG = [
  {
    category: "Bedroom",
    items: [
      { type: "bed", label: "Bed", dimensions: [1.5, 2.0, 0.6] },
      { type: "nightstand", label: "Nightstand", dimensions: [0.45, 0.4, 0.55] },
      { type: "wardrobe", label: "Wardrobe", dimensions: [1.0, 0.6, 2.0] },
    ],
  },
  {
    category: "Living",
    items: [
      { type: "sofa", label: "Sofa", dimensions: [1.6, 0.85, 0.8] },
      { type: "armchair", label: "Armchair", dimensions: [0.8, 0.85, 0.8] },
      { type: "coffeeTable", label: "Coffee Table", dimensions: [1.0, 0.5, 0.4] },
    ],
  },
  {
    category: "Work",
    items: [
      { type: "desk", label: "Desk", dimensions: [1.2, 0.6, 0.75] },
      { type: "chair", label: "Chair", dimensions: [0.45, 0.5, 0.9] },
    ],
  },
  {
    category: "Decor",
    items: [
      { type: "rug", label: "Rug", dimensions: [2.0, 1.4, 0.02] },
      { type: "lamp", label: "Floor Lamp", dimensions: [0.35, 0.35, 1.5] },
      { type: "plant", label: "Plant", dimensions: [0.4, 0.4, 1.0] },
    ],
  },
];

export function getCatalogItem(type) {
  for (const cat of FURNITURE_CATALOG) {
    const found = cat.items.find((i) => i.type === type);
    if (found) return found;
  }
  return null;
}

export function defaultColorFor(type) {
  const palette = {
    bed: 0xcbb59a,
    nightstand: 0x8a6b4f,
    wardrobe: 0x8a6b4f,
    sofa: 0x7d8c7a,
    armchair: 0x7d8c7a,
    coffeeTable: 0x6b5847,
    desk: 0x6b5847,
    chair: 0x46423c,
    rug: 0xb2593f,
    lamp: 0xd8cdb8,
    plant: 0x4f6b4a,
  };
  return palette[type] ?? 0xa89c86;
}

// --- parametric builders --------------------------------------------------

function box(group, mat, w, h, d, x, y, z) {
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
  mesh.position.set(x, y, z);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  group.add(mesh);
  return mesh;
}

function cylinder(group, mat, radiusTop, radiusBottom, h, x, y, z) {
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(radiusTop, radiusBottom, h, 16), mat);
  mesh.position.set(x, y, z);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  group.add(mesh);
  return mesh;
}

const BUILDERS = {
  bed(group, mat, w, d, h) {
    box(group, mat, w, h * 0.5, d, 0, h * 0.25, 0);
    box(group, mat, w * 0.96, h * 0.35, d * 0.9, 0, h * 0.5 + (h * 0.35) / 2, -d * 0.02);
    box(group, mat, w, h * 1.4, d * 0.08, 0, (h * 1.4) / 2, -d / 2 + 0.02);
  },
  nightstand(group, mat, w, d, h) {
    box(group, mat, w, h, d, 0, h / 2, 0);
    box(group, mat, w * 1.05, h * 0.06, d * 1.05, 0, h - 0.02, 0);
  },
  wardrobe(group, mat, w, d, h) {
    box(group, mat, w, h, d, 0, h / 2, 0);
    const lineMat = new THREE.LineBasicMaterial({ color: 0x2b2620 });
    const points = [new THREE.Vector3(0, 0.05, d / 2 + 0.001), new THREE.Vector3(0, h - 0.05, d / 2 + 0.001)];
    group.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(points), lineMat));
  },
  sofa(group, mat, w, d, h) {
    box(group, mat, w, h * 0.45, d, 0, h * 0.225, 0);
    box(group, mat, w, h, d * 0.18, 0, h / 2, -d / 2 + d * 0.09);
    box(group, mat, w * 0.12, h * 0.7, d, -w / 2 + w * 0.06, h * 0.35, 0);
    box(group, mat, w * 0.12, h * 0.7, d, w / 2 - w * 0.06, h * 0.35, 0);
  },
  armchair(group, mat, w, d, h) {
    BUILDERS.sofa(group, mat, w, d, h);
  },
  coffeeTable(group, mat, w, d, h) {
    box(group, mat, w, h * 0.08, d, 0, h - h * 0.04, 0);
    const legInset = 0.06;
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        cylinder(group, mat, 0.025, 0.025, h * 0.9, (sx * (w / 2 - legInset)), (h * 0.9) / 2, (sz * (d / 2 - legInset)));
      }
    }
  },
  desk(group, mat, w, d, h) {
    box(group, mat, w, h * 0.06, d, 0, h - h * 0.03, 0);
    const legInset = 0.05;
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        box(group, mat, 0.05, h * 0.94, 0.05, sx * (w / 2 - legInset), (h * 0.94) / 2, sz * (d / 2 - legInset));
      }
    }
  },
  chair(group, mat, w, d, h) {
    const seatH = h * 0.5;
    box(group, mat, w, h * 0.08, d, 0, seatH, 0);
    box(group, mat, w, h * 0.5, d * 0.1, 0, seatH + (h * 0.5) / 2, -d / 2 + d * 0.05);
    const legInset = 0.03;
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        cylinder(group, mat, 0.02, 0.02, seatH, sx * (w / 2 - legInset), seatH / 2, sz * (d / 2 - legInset));
      }
    }
  },
  rug(group, mat, w, d, h) {
    box(group, mat, w, Math.max(h, 0.02), d, 0, Math.max(h, 0.02) / 2, 0);
  },
  lamp(group, mat, w, d, h) {
    const baseR = Math.min(w, d) * 0.45;
    cylinder(group, mat, baseR, baseR, h * 0.03, 0, (h * 0.03) / 2, 0);
    cylinder(group, mat, 0.02, 0.02, h * 0.82, 0, h * 0.03 + (h * 0.82) / 2, 0);
    const shade = new THREE.Mesh(new THREE.ConeGeometry(Math.min(w, d) * 0.5, h * 0.15, 20, 1, true), mat);
    shade.position.y = h * 0.85 + (h * 0.15) / 2;
    shade.castShadow = true;
    group.add(shade);
  },
  plant(group, mat, w, d, h) {
    const potMat = mat;
    const potR = Math.min(w, d) * 0.4;
    cylinder(group, potMat, potR * 0.8, potR, h * 0.3, 0, (h * 0.3) / 2, 0);
    const foliageMat = new THREE.MeshStandardMaterial({ color: 0x3f6b3a, roughness: 0.85 });
    const foliage = new THREE.Mesh(new THREE.IcosahedronGeometry(Math.max(w, d) * 0.5, 1), foliageMat);
    foliage.position.y = h * 0.3 + Math.max(w, d) * 0.45;
    foliage.castShadow = true;
    group.add(foliage);
  },
};

export function buildFurnitureMesh(type, dimensions, color) {
  const group = new THREE.Group();
  const [w, d, h] = dimensions;
  const mat = new THREE.MeshStandardMaterial({ color: color ?? defaultColorFor(type), roughness: 0.8 });
  const builder = BUILDERS[type];
  if (builder) builder(group, mat, w, d, h);
  else box(group, mat, w, h, d, 0, h / 2, 0);
  return group;
}

// A photo of a specific piece isn't a real 3D scan, so rather than trying
// to texture one face of the parametric multi-part builders above (which
// don't have one obvious "front" panel - a sofa is four boxes), a photo
// replaces the whole item with a single plain box: the photo on the front
// face (the same +Z-local face the 2D editor's orientation tick points
// to), and the photo's average color on the other five so it doesn't read
// as blank from the side/back.
const _photoTextureCache = new Map(); // src -> THREE.Texture

function _photoTexture(src) {
  let texture = _photoTextureCache.get(src);
  if (!texture) {
    texture = new THREE.TextureLoader().load(src);
    texture.colorSpace = THREE.SRGBColorSpace;
    _photoTextureCache.set(src, texture);
  }
  return texture;
}

export function buildPhotoFurnitureMesh(dimensions, photoSrc, avgColor) {
  const group = new THREE.Group();
  const [w, d, h] = dimensions;
  const sideMat = new THREE.MeshStandardMaterial({ color: avgColor || 0xa89c86, roughness: 0.85 });
  const frontMat = new THREE.MeshStandardMaterial({ map: _photoTexture(photoSrc), roughness: 0.85 });
  // BoxGeometry material group order: +X, -X, +Y, -Y, +Z, -Z. Depth (d) is
  // along Z, and +Z-local is "front" - see comment above.
  const materials = [sideMat, sideMat, sideMat, sideMat, frontMat, sideMat];
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), materials);
  mesh.position.set(0, h / 2, 0);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  group.add(mesh);
  return group;
}
