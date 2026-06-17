import { LightningElement, api, track } from "lwc";
import getObjectFields from "@salesforce/apex/DocIntentMetadataService.getObjectFields";
import getParentRelationships from "@salesforce/apex/DocIntentMetadataService.getParentRelationships";
import { debounce } from "c/editorUtils";

const MAX_DEPTH = 5;

export default class NestedFieldSelector extends LightningElement {
  /**
   * Currently selected field paths (dot-notation strings).
   * Used to mark fields as already selected.
   */
  @api selectedFields = [];

  // Each entry: { objectApiName, relationshipName, label }
  // relationshipName is the key used to build the dot-notation path prefix.
  @track _stack = [];

  @track _directFields = []; // non-reference fields of current object
  @track _lookupFields = []; // reference fields (parent relationships)
  @track _loading = false;
  @track _error = null;

  @track _searchTerm = "";
  @track _searchInputValue = "";

  @track _highlightedPath = null;
  @track _highlightedPaths = [];
  _shiftAnchorPath = null; // anchor for Shift+click range selection

  // Lifecycle
  connectedCallback() {
    if (this._objectApiName) {
      this._loadLevel(this._objectApiName);
    }
  }

  renderedCallback() {
    // Defensive guard: if duplicate search rows are introduced by merge/caching,
    // keep only the first one visible.
    const searchWrappers = this.template.querySelectorAll(".nfs-search-wrapper");
    searchWrappers.forEach((el, index) => {
      // eslint-disable-next-line no-param-reassign
      el.style.display = index === 0 ? "" : "none";
    });
  }

  // Re-initialize when objectApiName changes.
  @api
  get objectApiName() {
    return this._objectApiName;
  }
  set objectApiName(value) {
    this._objectApiName = value;
    this._searchRunId += 1;
    this._modelCache.clear();
    this._stack = [];
    this._searchTerm = "";
    this._searchInputValue = "";
    this._highlightedPath = null;
    this._highlightedPaths = [];
    if (value) {
      this._loadLevel(value);
    } else {
      this._directFields = [];
      this._lookupFields = [];
    }
  }

  _objectApiName = null;
  _searchRunId = 0;
  _modelCache = new Map();

  _debouncedSimpleSearch = debounce((value) => {
    this._searchTerm = value;
  }, 300);

  _debouncedDotSearch = debounce(async (value) => {
    const navigated = await this._applyDotNotationSearch(value);
    if (!navigated) {
      this._searchTerm = value;
      this._highlightedPath = null;
      this._highlightedPaths = [];
      this.dispatchEvent(
        new CustomEvent("fieldhighlighted", {
          detail: { path: null, paths: [] },
        }),
      );
    }
  }, 500);


  // Data loading
  async _loadLevel(objectApiName) {
    this._loading = true;
    this._error = null;
    this._directFields = [];
    this._lookupFields = [];

    try {
      const model = await this._getLevelModel(objectApiName);
      this._directFields = model.directFields;
      this._lookupFields = model.lookupFields;
    } catch (err) {
      this._error = err?.body?.message || err?.message || "Error loading fields";
      this._directFields = [];
      this._lookupFields = [];
    } finally {
      this._loading = false;
    }
  }

  // Computed: current path prefix for dot-notation (e.g. "Account.Owner.")
  get _pathPrefix() {
    if (!this._stack.length) return "";
    return this._stack.map((s) => s.relationshipName).join(".") + ".";
  }

  // Computed: breadcrumb items
  get breadcrumbItems() {
    const items = [{ label: "Record", index: -1, isLast: false }];
    this._stack.forEach((s, i) => {
      items.push({
        label: s.label,
        index: i,
        isLast: i === this._stack.length - 1,
      });
    });
    // Mark last as active (no link)
    items[items.length - 1].isLast = true;
    return items;
  }

  get hasBreadcrumb() {
    return this._stack.length > 0;
  }

  // Computed: filtered direct fields (respecting search term)
  get filteredDirectFields() {
    const term = (this._searchTerm || "").trim().toLowerCase();
    const selectedSet = new Set(this.selectedFields || []);

    return this._directFields
      .filter((f) => {
        const path = this._pathPrefix + f.apiName;
        // Hide fields already in the Selected panel (mirrors dual-listbox behavior)
        if (selectedSet.has(path)) return false;
        if (!term) return true;
        return (
          f.label.toLowerCase().includes(term) ||
          f.apiName.toLowerCase().includes(term)
        );
      })
      .map((f) => {
        const path = this._pathPrefix + f.apiName;
        const isHighlighted = this._highlightedPaths.includes(path);
        return {
          ...f,
          path,
          isHighlighted,
          rowClass: isHighlighted
            ? "nfs-field-row nfs-field-row--highlighted"
            : "nfs-field-row",
        };
      });
  }

  // Computed: filtered lookup fields
  get filteredLookupFields() {
    const term = (this._searchTerm || "").trim().toLowerCase();
    return this._lookupFields.filter((f) => {
      if (!term) return true;
      return (
        f.label.toLowerCase().includes(term) ||
        f.relationshipName.toLowerCase().includes(term)
      );
    });
  }

  get hasDirectFields() {
    return this.filteredDirectFields.length > 0;
  }

  get hasLookupFields() {
    return this.filteredLookupFields.length > 0;
  }

  get atMaxDepth() {
    return this._stack.length >= MAX_DEPTH;
  }

  get showLookupSection() {
    return this.hasLookupFields && !this.atMaxDepth;
  }

  get isLoading() {
    return this._loading;
  }

  get hasError() {
    return !!this._error;
  }

  get errorMessage() {
    return this._error;
  }

  // Helpers
  _isSelected(path) {
    const selected = this.selectedFields || [];
    return selected.includes(path);
  }

  _stackPathPrefix(stack = this._stack) {
    if (!stack.length) return "";
    return stack.map((s) => s.relationshipName).join(".") + ".";
  }

  _composePath(stack, fieldApiName) {
    return `${this._stackPathPrefix(stack)}${fieldApiName}`;
  }

  _normalizeLabel(label) {
    const text = String(label || "").toLowerCase().trim();
    const parenIndex = text.indexOf(" (");
    if (parenIndex <= 0) {
      return text;
    }
    return text.slice(0, parenIndex).trim();
  }

  async _getLevelModel(objectApiName) {
    const key = String(objectApiName || "").trim();
    if (!key) {
      return { directFields: [], lookupFields: [] };
    }

    if (this._modelCache.has(key)) {
      return this._modelCache.get(key);
    }

    const [fields, parentRels] = await Promise.all([
      getObjectFields({ objectApiName: key }),
      getParentRelationships({ objectApiName: key }),
    ]);

    const model = {
      directFields: (fields || [])
        .filter((f) => !String(f.apiName || "").includes("."))
        .map((f) => ({
          apiName: f.apiName,
          label: f.label,
          type: f.type,
          isReference: !!f.isReference,
        })),
      lookupFields: (parentRels || []).map((rel) => ({
        relationshipName: rel.relationshipName,
        referencedObject: rel.childObject,
        label: rel.label,
        fieldApiName: rel.field,
      })),
    };

    this._modelCache.set(key, model);
    return model;
  }

  _matchRelationship(lookups, token) {
    const t = String(token || "").toLowerCase().trim();
    if (!t) return null;

    const exact = lookups.find((lookup) => {
      const relName = String(lookup.relationshipName || "").toLowerCase();
      const objName = String(lookup.referencedObject || "").toLowerCase();
      const labelName = this._normalizeLabel(lookup.label);
      const fieldApiName = String(lookup.fieldApiName || "").toLowerCase();
      const fieldApiNameSansId = fieldApiName.endsWith("id")
        ? fieldApiName.slice(0, -2)
        : fieldApiName;

      return (
        relName === t ||
        objName === t ||
        labelName === t ||
        fieldApiName === t ||
        fieldApiNameSansId === t
      );
    });
    if (exact) return exact;

    return lookups.find((lookup) => {
      const relName = String(lookup.relationshipName || "").toLowerCase();
      const objName = String(lookup.referencedObject || "").toLowerCase();
      const labelName = this._normalizeLabel(lookup.label);
      const fieldApiName = String(lookup.fieldApiName || "").toLowerCase();
      const fieldApiNameSansId = fieldApiName.endsWith("id")
        ? fieldApiName.slice(0, -2)
        : fieldApiName;

      return (
        relName.includes(t) ||
        objName.includes(t) ||
        labelName.includes(t) ||
        fieldApiName.includes(t) ||
        fieldApiNameSansId.includes(t)
      );
    }) || null;
  }

  _displayLabel(rawLabel, fallback = "") {
    const raw = String(rawLabel || "").trim();
    if (!raw) {
      return fallback;
    }

    const parenIndex = raw.indexOf(" (");
    if (parenIndex <= 0) {
      return raw;
    }

    return raw.slice(0, parenIndex).trim() || fallback;
  }

  _findFieldToHighlight(directFields, stack, fieldToken) {
    const token = String(fieldToken || "").toLowerCase().trim();
    if (!token) return null;

    const exact = directFields.find((field) => {
      const apiName = String(field.apiName || "").toLowerCase();
      const label = String(field.label || "").toLowerCase();
      return apiName === token || label === token;
    });
    if (exact) {
      return this._composePath(stack, exact.apiName);
    }

    const partial = directFields.find((field) => {
      const apiName = String(field.apiName || "").toLowerCase();
      const label = String(field.label || "").toLowerCase();
      return apiName.includes(token) || label.includes(token);
    });

    return partial ? this._composePath(stack, partial.apiName) : null;
  }

  async _applyDotNotationSearch(rawValue) {
    const requestId = ++this._searchRunId;
    const normalizedInput = String(rawValue || "").trim();
    const tokens = normalizedInput
      .split(".")
      .map((part) => part.trim())
      .filter(Boolean);
    const endsWithDot = normalizedInput.endsWith(".");

    if (!this._objectApiName || !tokens.length) {
      return false;
    }

    let navigationTokens = [];
    let finalToken = "";

    if (endsWithDot) {
      navigationTokens = tokens;
      finalToken = "";
    } else {
      if (tokens.length < 2) {
        return false;
      }
      navigationTokens = tokens.slice(0, -1);
      finalToken = tokens[tokens.length - 1];
    }

    this._loading = true;
    this._error = null;

    try {
      let currentObject = this._objectApiName;
      const nextStack = [];

      for (const relationshipToken of navigationTokens) {
        if (nextStack.length >= MAX_DEPTH) {
          return false;
        }

        // eslint-disable-next-line no-await-in-loop
        const levelModel = await this._getLevelModel(currentObject);
        const matchedLookup = this._matchRelationship(
          levelModel.lookupFields,
          relationshipToken,
        );

        if (!matchedLookup || !matchedLookup.referencedObject) {
          return false;
        }

        nextStack.push({
          relationshipName: matchedLookup.relationshipName,
          objectApiName: matchedLookup.referencedObject,
          label: this._displayLabel(
            matchedLookup.label,
            matchedLookup.relationshipName,
          ),
        });
        currentObject = matchedLookup.referencedObject;
      }

      const targetModel = await this._getLevelModel(currentObject);
      if (requestId !== this._searchRunId) {
        return true;
      }

      this._stack = nextStack;
      this._directFields = targetModel.directFields;
      this._lookupFields = targetModel.lookupFields;

      this._searchTerm = finalToken;

      const matchedPath = this._findFieldToHighlight(
        targetModel.directFields,
        nextStack,
        finalToken,
      );
      this._highlightedPath = matchedPath;
      this._highlightedPaths = matchedPath ? [matchedPath] : [];

      this.dispatchEvent(
        new CustomEvent("fieldhighlighted", {
          detail: {
            path: matchedPath,
            paths: [...this._highlightedPaths],
          },
        }),
      );

      return true;
    } catch (err) {
      this._error = err?.body?.message || err?.message || "Error loading fields";
      return false;
    } finally {
      if (requestId === this._searchRunId) {
        this._loading = false;
      }
    }
  }

  // Handlers: Field selection

  /**
   * Clicking a field highlights it.
   * Ctrl/Cmd click toggles multi-select, plain click keeps single-select behavior.
   * Does NOT immediately move it to selectedFields — the → button does that.
   * Fires `fieldhighlighted` so the parent can track pending path(s).
   */
  handleFieldClick(event) {
    const path = event.currentTarget.dataset.path;
    if (!path) return;

    const isCtrl = event.ctrlKey || event.metaKey;
    const isShift = event.shiftKey;
    const allPaths = this.filteredDirectFields.map((f) => f.path);

    if (isShift && this._shiftAnchorPath && allPaths.includes(this._shiftAnchorPath)) {
      // Range select from anchor to current
      const anchorIdx = allPaths.indexOf(this._shiftAnchorPath);
      const targetIdx = allPaths.indexOf(path);
      const [from, to] = anchorIdx < targetIdx
        ? [anchorIdx, targetIdx]
        : [targetIdx, anchorIdx];
      const rangeSet = new Set(isCtrl ? this._highlightedPaths : []);
      for (let i = from; i <= to; i++) rangeSet.add(allPaths[i]);
      this._highlightedPaths = [...rangeSet];
      this._highlightedPath = path;
    } else if (isCtrl) {
      const next = new Set(this._highlightedPaths || []);
      if (next.has(path)) {
        next.delete(path);
      } else {
        next.add(path);
      }
      this._highlightedPaths = [...next];
      this._highlightedPath = this._highlightedPaths.length
        ? this._highlightedPaths[this._highlightedPaths.length - 1]
        : null;
      this._shiftAnchorPath = path;
    } else {
      // Toggle off if clicking the already-highlighted sole item.
      if (this._highlightedPath === path && this._highlightedPaths.length === 1) {
        this._highlightedPath = null;
        this._highlightedPaths = [];
        this._shiftAnchorPath = null;
      } else {
        this._highlightedPath = path;
        this._highlightedPaths = [path];
        this._shiftAnchorPath = path;
      }
    }

    this.dispatchEvent(
      new CustomEvent("fieldhighlighted", {
        detail: {
          path: this._highlightedPath,
          paths: [...this._highlightedPaths],
        },
      })
    );
  }

  /**
   * Called by the parent after the → button adds the highlighted field.
   * Resets the local highlight so the left panel resets.
   */
  @api
  clearHighlight() {
    this._highlightedPath = null;
    this._highlightedPaths = [];
  }

  // Handlers: Navigation
  handleLookupClick(event) {
    if (this.atMaxDepth) return;
    const relName = event.currentTarget.dataset.relname;
    const refObject = event.currentTarget.dataset.refobject;
    const label = event.currentTarget.dataset.label;
    if (!relName || !refObject) return;

    this._highlightedPath = null; // clear highlight on drill-down
    this._highlightedPaths = [];
    this._stack = [
      ...this._stack,
      { relationshipName: relName, objectApiName: refObject, label },
    ];
    this._searchTerm = "";
    this._searchInputValue = "";
    this._loadLevel(refObject);

    // Notify parent highlight is gone
    this.dispatchEvent(
      new CustomEvent("fieldhighlighted", {
        detail: { path: null, paths: [] },
      })
    );
  }

  handleBreadcrumbClick(event) {
    const idx = parseInt(event.currentTarget.dataset.idx, 10);
    this._highlightedPath = null;
    this._highlightedPaths = [];
    this.dispatchEvent(new CustomEvent("fieldhighlighted", { detail: { path: null, paths: [] } }));
    if (idx === -1) {
      // Navigate back to root
      this._stack = [];
      this._searchTerm = "";
      this._searchInputValue = "";
      this._loadLevel(this._objectApiName);
    } else {
      // Navigate back to that level
      this._stack = this._stack.slice(0, idx + 1);
      this._searchTerm = "";
      this._searchInputValue = "";
      const target = this._stack[this._stack.length - 1];
      this._loadLevel(target.objectApiName);
    }
  }

  handleBackClick() {
    if (!this._stack.length) return;
    this._highlightedPath = null;
    this._highlightedPaths = [];
    this.dispatchEvent(new CustomEvent("fieldhighlighted", { detail: { path: null, paths: [] } }));
    if (this._stack.length === 1) {
      this._stack = [];
      this._searchTerm = "";
      this._searchInputValue = "";
      this._loadLevel(this._objectApiName);
    } else {
      this._stack = this._stack.slice(0, -1);
      this._searchTerm = "";
      this._searchInputValue = "";
      const target = this._stack[this._stack.length - 1];
      this._loadLevel(target.objectApiName);
    }
  }

  // Handlers: Search
  handleSearchChange(event) {
    const value = event.target.value || "";
    // Update the raw input value immediately for responsive UI
    this._searchInputValue = value;

    const hasDotNotation = value.includes(".");
    if (!hasDotNotation) {
      // Simple filter — debounced 300ms (no Apex callout, just DOM re-render)
      this._debouncedDotSearch.cancel();
      this._debouncedSimpleSearch(value);
    } else {
      // Dot-notation — debounced 500ms (triggers Apex navigation callouts)
      this._debouncedSimpleSearch.cancel();
      this._debouncedDotSearch(value);
    }
  }
}