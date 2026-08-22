// Store: holds the current model, notifies subscribers on change, and
// keeps an undo/redo history. History is snapshot-based (structuredClone
// of the whole model) which is simple and fast enough for a model this
// small; if it ever grows large we can switch to command objects instead.

import { createEmptyModel } from "./model.js";

const HISTORY_LIMIT = 100;

export class Store {
  constructor(initialModel = createEmptyModel()) {
    this._model = initialModel;
    this._undoStack = [];
    this._redoStack = [];
    this._listeners = new Set();
  }

  getModel() {
    return this._model;
  }

  subscribe(listener) {
    this._listeners.add(listener);
    return () => this._listeners.delete(listener);
  }

  _notify(reason) {
    for (const listener of this._listeners) listener(this._model, reason);
  }

  // Apply a mutation. `mutator(draftClone)` should mutate the clone in place
  // (or return a replacement model). The previous state is pushed onto the
  // undo stack. Pass { silent: true } to skip history (e.g. transient drag
  // previews) - callers should commit a final non-silent update afterwards.
  update(mutator, { silent = false, label = "" } = {}) {
    const draft = structuredClone(this._model);
    const result = mutator(draft);
    const nextModel = result !== undefined ? result : draft;

    if (!silent) {
      this._undoStack.push(this._model);
      if (this._undoStack.length > HISTORY_LIMIT) this._undoStack.shift();
      this._redoStack.length = 0;
    }

    this._model = nextModel;
    this._notify(label || "update");
  }

  canUndo() {
    return this._undoStack.length > 0;
  }

  canRedo() {
    return this._redoStack.length > 0;
  }

  undo() {
    if (!this.canUndo()) return;
    this._redoStack.push(this._model);
    this._model = this._undoStack.pop();
    this._notify("undo");
  }

  redo() {
    if (!this.canRedo()) return;
    this._undoStack.push(this._model);
    this._model = this._redoStack.pop();
    this._notify("redo");
  }

  // Replace the whole model (e.g. loading a project file). Clears history.
  load(model) {
    this._model = model;
    this._undoStack.length = 0;
    this._redoStack.length = 0;
    this._notify("load");
  }
}
