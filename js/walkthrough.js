// First-person walkthrough: WASD + pointer-lock mouse look at human eye
// height. PointerLockControls handles the look direction and gives us
// moveForward/moveRight helpers that stay parallel to the ground regardless
// of pitch, so looking up/down while walking never lifts the camera.

import { PointerLockControls } from "three/addons/controls/PointerLockControls.js";

export const EYE_HEIGHT = 1.6;
const MOVE_SPEED = 2.4; // meters/second

const KEY_MAP = {
  KeyW: "forward",
  ArrowUp: "forward",
  KeyS: "back",
  ArrowDown: "back",
  KeyA: "left",
  ArrowLeft: "left",
  KeyD: "right",
  ArrowRight: "right",
};

export class Walkthrough {
  constructor(camera, domElement, callbacks = {}) {
    this.camera = camera;
    this.domElement = domElement;
    this.callbacks = { onLockChange: () => {}, ...callbacks };
    this.controls = new PointerLockControls(camera, domElement);
    this.active = false;
    this.keys = { forward: false, back: false, left: false, right: false };

    this._onKeyDown = this._onKeyDown.bind(this);
    this._onKeyUp = this._onKeyUp.bind(this);
    this._onLock = () => this.callbacks.onLockChange(true);
    this._onUnlock = () => {
      this.callbacks.onLockChange(false);
      this.exit();
    };
    this.controls.addEventListener("lock", this._onLock);
    this.controls.addEventListener("unlock", this._onUnlock);
  }

  // Assumes the caller has already positioned/oriented the camera - this
  // just starts the key-driven movement loop and requests pointer lock.
  enter() {
    this.active = true;
    this.camera.position.y = EYE_HEIGHT;
    window.addEventListener("keydown", this._onKeyDown);
    window.addEventListener("keyup", this._onKeyUp);
    this.controls.lock();
  }

  exit() {
    if (!this.active) return;
    this.active = false;
    this.keys = { forward: false, back: false, left: false, right: false };
    window.removeEventListener("keydown", this._onKeyDown);
    window.removeEventListener("keyup", this._onKeyUp);
    if (this.controls.isLocked) this.controls.unlock();
  }

  _onKeyDown(e) {
    const key = KEY_MAP[e.code];
    if (key) this.keys[key] = true;
  }

  _onKeyUp(e) {
    const key = KEY_MAP[e.code];
    if (key) this.keys[key] = false;
  }

  update(deltaSeconds) {
    if (!this.active) return;
    const dist = MOVE_SPEED * deltaSeconds;
    if (this.keys.forward) this.controls.moveForward(dist);
    if (this.keys.back) this.controls.moveForward(-dist);
    if (this.keys.right) this.controls.moveRight(dist);
    if (this.keys.left) this.controls.moveRight(-dist);
    this.camera.position.y = EYE_HEIGHT;
  }
}
