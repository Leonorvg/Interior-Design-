// Builds/updates the 3D furniture group from model.furniture. Each item's
// mesh is rebuilt from its (type, dimensions, color) via furnitureCatalog's
// parametric builders, then positioned/rotated - simple and correct at the
// furniture-catalog scale of this app rather than trying to diff meshes.

import * as THREE from "three";
import { buildFurnitureMesh, buildPhotoFurnitureMesh } from "./furnitureCatalog.js";

const SELECTED_OUTLINE_COLOR = 0x3c6e5e;

export class FurnitureManager {
  constructor(scene) {
    this.scene = scene;
    this.group = new THREE.Group();
    this.group.name = "furniture";
    scene.add(this.group);
    this.selectedId = null;
  }

  setSelected(id) {
    this.selectedId = id;
    for (const child of this.group.children) {
      this._setOutline(child, child.userData.furnitureId === id);
    }
  }

  update(model) {
    this._clear();
    for (const item of model.furniture) {
      const mesh = item.photoSrc
        ? buildPhotoFurnitureMesh(item.dimensions, item.photoSrc, item.color || undefined)
        : buildFurnitureMesh(item.type, item.dimensions, item.color || undefined);
      mesh.position.set(item.position[0], 0, item.position[1]);
      mesh.rotation.y = -item.rotation;
      mesh.userData.furnitureId = item.id;
      this._setOutline(mesh, item.id === this.selectedId);
      this.group.add(mesh);
    }
  }

  _setOutline(group, selected) {
    const existing = group.children.find((c) => c.userData.isSelectionHelper);
    if (existing) group.remove(existing);
    if (!selected) return;
    const helper = new THREE.BoxHelper(group, SELECTED_OUTLINE_COLOR);
    helper.userData.isSelectionHelper = true;
    group.add(helper);
  }

  _clear() {
    for (const child of [...this.group.children]) {
      child.traverse((obj) => obj.geometry?.dispose());
      this.group.remove(child);
    }
  }
}
