// Curated material palette: wall paint colors (flat), floor finishes
// (procedurally generated canvas textures - no external image assets), and
// helpers to turn the model's materials.* strings into Three.js materials.

import * as THREE from "three";

export const WALL_PAINT_PRESETS = [
  { key: "#f3efe6", label: "Warm White" },
  { key: "#e4ddcf", label: "Greige" },
  { key: "#d7c9b3", label: "Sand" },
  { key: "#b7c4b0", label: "Sage" },
  { key: "#9fb3c2", label: "Sky Blue" },
  { key: "#c9a98f", label: "Terracotta" },
  { key: "#4a4740", label: "Charcoal" },
];

export const CEILING_PAINT_PRESETS = [
  { key: "#f6f3ec", label: "Ceiling White" },
  { key: "#eeece4", label: "Soft Grey" },
  { key: "#e4ddcf", label: "Greige" },
];

function makeCanvas(size = 256) {
  const canvas = document.createElement("canvas");
  canvas.width = size;
  canvas.height = size;
  return canvas;
}

function mulberry32(seed) {
  let a = seed;
  return function () {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function generateWoodTexture({ base, grain }) {
  const canvas = makeCanvas(256);
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, 256, 256);
  const rand = mulberry32(7);
  const plankHeight = 32;
  for (let y = 0; y < 256; y += plankHeight) {
    ctx.strokeStyle = "rgba(0,0,0,0.15)";
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(0, y);
    ctx.lineTo(256, y);
    ctx.stroke();
    for (let i = 0; i < 40; i++) {
      const gx = rand() * 256;
      const gy = y + rand() * plankHeight;
      const len = 10 + rand() * 30;
      ctx.strokeStyle = grain;
      ctx.globalAlpha = 0.15 + rand() * 0.15;
      ctx.beginPath();
      ctx.moveTo(gx, gy);
      ctx.lineTo(gx + len, gy + (rand() - 0.5) * 3);
      ctx.stroke();
    }
  }
  ctx.globalAlpha = 1;
  const texture = new THREE.CanvasTexture(canvas);
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

function generateTileTexture({ base, grout }) {
  const canvas = makeCanvas(256);
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = grout;
  ctx.fillRect(0, 0, 256, 256);
  const tile = 62;
  const gap = 4;
  ctx.fillStyle = base;
  for (let y = 0; y < 256; y += tile + gap) {
    for (let x = 0; x < 256; x += tile + gap) {
      ctx.fillRect(x, y, tile, tile);
    }
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

function generateCarpetTexture({ base }) {
  const canvas = makeCanvas(128);
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, 128, 128);
  const rand = mulberry32(3);
  const img = ctx.getImageData(0, 0, 128, 128);
  for (let i = 0; i < img.data.length; i += 4) {
    const n = (rand() - 0.5) * 22;
    img.data[i] = Math.min(255, Math.max(0, img.data[i] + n));
    img.data[i + 1] = Math.min(255, Math.max(0, img.data[i + 1] + n));
    img.data[i + 2] = Math.min(255, Math.max(0, img.data[i + 2] + n));
  }
  ctx.putImageData(img, 0, 0);
  const texture = new THREE.CanvasTexture(canvas);
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

function generateConcreteTexture({ base }) {
  const canvas = makeCanvas(256);
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, 256, 256);
  const rand = mulberry32(11);
  for (let i = 0; i < 900; i++) {
    const x = rand() * 256;
    const y = rand() * 256;
    const r = rand() * 1.6;
    ctx.fillStyle = `rgba(0,0,0,${0.03 + rand() * 0.05})`;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

export const FLOOR_PRESETS = [
  { key: "wood-light", label: "Light Oak", swatch: "#d8b98a", generator: () => generateWoodTexture({ base: "#d8b98a", grain: "#a9814f" }) },
  { key: "wood-dark", label: "Walnut", swatch: "#7a5233", generator: () => generateWoodTexture({ base: "#7a5233", grain: "#4d3018" }) },
  { key: "tile", label: "Tile", swatch: "#e4dfd2", generator: () => generateTileTexture({ base: "#e8e4da", grout: "#c2bcac" }) },
  { key: "carpet", label: "Carpet", swatch: "#8a7866", generator: () => generateCarpetTexture({ base: "#8a7866" }) },
  { key: "concrete", label: "Concrete", swatch: "#b7b2a8", generator: () => generateConcreteTexture({ base: "#b7b2a8" }) },
];

export function getFloorPreset(key) {
  return FLOOR_PRESETS.find((p) => p.key === key) || FLOOR_PRESETS[0];
}

// Builds a floor material for the given preset key. ShapeGeometry (used for
// the floor/ceiling meshes) sets UV = the shape's raw (x, y) in meters, not
// a normalized [0,1] range - so repeat=1 already means "one texture tile
// per meter," which is exactly the scale each generator is drawn at.
export function buildFloorMaterial(key) {
  const preset = getFloorPreset(key);
  const texture = preset.generator();
  texture.repeat.set(1, 1);
  return new THREE.MeshStandardMaterial({ map: texture, roughness: 0.9, side: THREE.DoubleSide });
}
