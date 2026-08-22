// Empty 3D viewport: scene, camera, lights, ground grid, orbit controls.
// Phase 4 will add wall/floor/ceiling extrusion driven by the model; for
// now this just gives us a live, resizable Three.js canvas to build on.

import * as THREE from "three";
import { OrbitControls } from "three/addons/controls/OrbitControls.js";

export class Viewport3D {
  constructor(container) {
    this.container = container;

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

    this._onResize = this._onResize.bind(this);
    window.addEventListener("resize", this._onResize);

    this._tick = this._tick.bind(this);
    this._raf = requestAnimationFrame(this._tick);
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

  _tick() {
    this._raf = requestAnimationFrame(this._tick);
    this.controls.update();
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
