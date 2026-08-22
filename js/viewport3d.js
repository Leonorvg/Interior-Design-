// Empty 3D viewport: scene, camera, lights, ground grid, orbit controls.
// Phase 4 will add wall/floor/ceiling extrusion driven by the model; for
// now this just gives us a live, resizable Three.js canvas to build on.

import * as THREE from "three";
import { OrbitControls } from "three/addons/controls/OrbitControls.js";
import { Walkthrough, EYE_HEIGHT } from "./walkthrough.js";

export class Viewport3D {
  constructor(container, callbacks = {}) {
    this.container = container;
    this.callbacks = { onWalkthroughLockChange: () => {}, ...callbacks };

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0xe9e5df);
    this.scene.fog = new THREE.Fog(0xe9e5df, 20, 60);

    this.camera = new THREE.PerspectiveCamera(
      50,
      this._aspect(),
      0.05,
      500
    );
    this.camera.position.set(6, 5, 8);

    this.renderer = new THREE.WebGLRenderer({ antialias: true });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this._resizeRenderer();
    container.appendChild(this.renderer.domElement);

    this.controls = new OrbitControls(this.camera, this.renderer.domElement);
    this.controls.target.set(0, 1, 0);
    this.controls.enableDamping = true;
    this.controls.dampingFactor = 0.08;
    this.controls.maxPolarAngle = Math.PI * 0.495;
    this.controls.minDistance = 1;
    this.controls.maxDistance = 40;
    this.controls.update();

    this._buildLights();
    this._buildGround();

    this.lampGroup = new THREE.Group();
    this.lampGroup.name = "lamps";
    this.scene.add(this.lampGroup);

    this.walkthrough = new Walkthrough(this.camera, this.renderer.domElement, {
      onLockChange: (locked) => this.callbacks.onWalkthroughLockChange(locked),
    });
    this._preWalkthroughState = null;
    this._clock = new THREE.Clock();

    this._onResize = this._onResize.bind(this);
    window.addEventListener("resize", this._onResize);

    this._tick = this._tick.bind(this);
    this._raf = requestAnimationFrame(this._tick);
  }

  // Enters first-person walkthrough mode at eye height, roughly where the
  // orbit camera currently is (so the transition doesn't teleport you
  // somewhere unexpected). Call exitWalkthrough() (or press Escape, which
  // the browser's own pointer-unlock triggers) to go back to orbit mode.
  enterWalkthrough(startXZ) {
    if (this.walkthrough.active) return;
    this._preWalkthroughState = {
      position: this.camera.position.clone(),
      target: this.controls.target.clone(),
    };
    this.controls.enabled = false;
    const start = startXZ || { x: this.camera.position.x, z: this.camera.position.z };
    this.camera.position.set(start.x, EYE_HEIGHT, start.z);
    this.camera.lookAt(this.controls.target.x, EYE_HEIGHT, this.controls.target.z);
    this.walkthrough.enter();
  }

  exitWalkthrough() {
    this.walkthrough.exit();
    this.controls.enabled = true;
    if (this._preWalkthroughState) {
      this.controls.target.copy(this._preWalkthroughState.target);
    }
    this.controls.update();
  }

  _aspect() {
    const { clientWidth, clientHeight } = this.container;
    return clientWidth / Math.max(clientHeight, 1);
  }

  _resizeRenderer() {
    const { clientWidth, clientHeight } = this.container;
    this.renderer.setSize(clientWidth, clientHeight, false);
    if (this.camera) {
      this.camera.aspect = clientWidth / Math.max(clientHeight, 1);
      this.camera.updateProjectionMatrix();
    }
  }

  _onResize() {
    this._resizeRenderer();
  }

  _buildLights() {
    const hemi = new THREE.HemisphereLight(0xffffff, 0xb0a89c, 0.55);
    this.scene.add(hemi);

    const sun = new THREE.DirectionalLight(0xfff3e0, 1.0);
    sun.position.set(6, 10, 4);
    sun.castShadow = true;
    sun.shadow.mapSize.set(2048, 2048);
    sun.shadow.camera.left = -10;
    sun.shadow.camera.right = 10;
    sun.shadow.camera.top = 10;
    sun.shadow.camera.bottom = -10;
    sun.shadow.camera.near = 1;
    sun.shadow.camera.far = 40;
    sun.shadow.bias = -0.0008;
    this.scene.add(sun);
    this.sunLight = sun;
  }

  _buildGround() {
    const grid = new THREE.GridHelper(40, 80, 0xb8afa2, 0xd6cfc4);
    grid.position.y = 0;
    this.scene.add(grid);

    const ground = new THREE.Mesh(
      new THREE.PlaneGeometry(200, 200),
      new THREE.MeshStandardMaterial({ color: 0xf3f0ea, roughness: 1 })
    );
    ground.rotation.x = -Math.PI / 2;
    ground.position.y = -0.01;
    ground.receiveShadow = true;
    this.scene.add(ground);
  }

  // Points the orbit camera at a room's bounding box (world meters, XZ
  // plane) so newly-traced rooms aren't left off in a corner of the view.
  // This is a bird's-eye "dollhouse" angle looking down into the open
  // top of the room - the ceiling is hidden in orbit mode for exactly
  // this reason (see RoomBuilder.setCeilingVisible).
  frameRoom({ minX, maxX, minZ, maxZ, maxHeight = 2.6 }) {
    const centerX = (minX + maxX) / 2;
    const centerZ = (minZ + maxZ) / 2;
    const radius = Math.max(Math.hypot(maxX - minX, maxZ - minZ) / 2, 1.5);
    const halfFovRad = ((this.camera.fov / 2) * Math.PI) / 180;
    const distance = (radius / Math.sin(halfFovRad)) * 1.15;
    const elevationRad = (52 * Math.PI) / 180;
    const horizontal = (distance * Math.cos(elevationRad)) / Math.SQRT2;
    const height = distance * Math.sin(elevationRad);
    this.controls.target.set(centerX, Math.min(maxHeight * 0.2, 0.6), centerZ);
    this.camera.position.set(centerX + horizontal, height, centerZ + horizontal);
    this.controls.update();
  }

  // Direction is a plain [x,y,z] array (need not be normalized); the sun is
  // positioned along that direction from the origin and always points back
  // at it, so this is really "which way is the light coming from."
  setSun(direction, intensity) {
    const dir = new THREE.Vector3(direction[0], direction[1], direction[2]);
    if (dir.lengthSq() < 1e-6) dir.set(0.5, 1, 0.3);
    dir.normalize().multiplyScalar(15);
    this.sunLight.position.copy(dir);
    this.sunLight.intensity = intensity;
  }

  updateLamps(lamps) {
    for (const child of [...this.lampGroup.children]) {
      child.geometry?.dispose();
      this.lampGroup.remove(child);
    }
    for (const lamp of lamps) {
      const light = new THREE.PointLight(0xfff2d9, (lamp.intensity ?? 0.5) * 8, 9, 2);
      light.position.set(lamp.position[0], lamp.position[1], lamp.position[2]);
      light.castShadow = true;
      light.shadow.mapSize.set(512, 512);
      this.lampGroup.add(light);

      const marker = new THREE.Mesh(
        new THREE.SphereGeometry(0.06, 12, 12),
        new THREE.MeshStandardMaterial({ color: 0xfff2d9, emissive: 0xfff2d9, emissiveIntensity: 1.2 })
      );
      marker.position.copy(light.position);
      marker.userData.lampId = lamp.id;
      this.lampGroup.add(marker);
    }
  }

  // Forces a fresh render then reads the canvas immediately, so the PNG
  // always reflects the current frame regardless of preserveDrawingBuffer
  // (which we don't otherwise want on, for performance).
  captureImage() {
    this.renderer.render(this.scene, this.camera);
    return this.renderer.domElement.toDataURL("image/png");
  }

  _tick() {
    this._raf = requestAnimationFrame(this._tick);
    const delta = this._clock.getDelta();
    if (this.walkthrough.active) {
      this.walkthrough.update(delta);
    } else {
      this.controls.update();
    }
    this.renderer.render(this.scene, this.camera);
  }

  dispose() {
    cancelAnimationFrame(this._raf);
    window.removeEventListener("resize", this._onResize);
    this.controls.dispose();
    this.renderer.dispose();
    this.container.removeChild(this.renderer.domElement);
  }
}
