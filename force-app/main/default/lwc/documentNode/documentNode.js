import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

export default class DocumentNode extends LightningElement {
  @api node;
  @api sectionId;
  @api selectedNodeId;
  @api mergeTokens = [];
  @api fieldTypeMap = {};
  @api templateId;
  @api versionId;
  @api imageUploadCount = 0;
  @api isOverrideMode = false;

  connectedCallback() {
    loadStyle(this, docIntentStyles);
  }

  get isSection() {
    return this.node.type === "section";
  }

  get isHeading() {
    return this.node.type === "heading";
  }

  get isParagraph() {
    return this.node.type === "paragraph";
  }

  get isText() {
    return this.node.type === "text";
  }

  get isLink() {
    return this.node.type === "link";
  }

  get isPrimitiveRendererNode() {
    return this.isLink || this.isLineBreak || this.isPageBreak;
  }

  get isList() {
    return this.node.type === "list";
  }

  get isLineBreak() {
    return this.node.type === "lineBreak";
  }

  get isPageBreak() {
    return this.node.type === "pageBreak";
  }

  get isImage() {
    return this.node.type === "image";
  }

  get isGrid() {
    return this.node.type === "grid";
  }

  get isTable() {
    return this.node.type === "table";
  }

  get nodeTypeLabel() {
    if (this.node.type === "heading") {
      return `Heading ${this.node.level || "H1"}`;
    }
    const labels = {
      paragraph: "Paragraph",
      text: "Text",
      list: "List",
      table: "Table",
      image: "Image",
      grid: "Grid",
      link: "Link",
      lineBreak: "Line Break",
      pageBreak: "Page Break",
    };
    return labels[this.node.type] || this.node.type;
  }

  get isSelected() {
    return this.selectedNodeId === this.node.id;
  }

  get isEdited() {
    return this.isOverrideMode && this.node._overrideEdited === true;
  }

  get containerClass() {
    const classes = ["doc-node"];
    if (this.isSelected) classes.push("doc-node--selected");
    if (this.isEdited) classes.push("doc-node--edited");
    return classes.join(" ");
  }

  handleSelect(event) {
    event.stopPropagation();
    // Any click from inside c-grid-renderer must not trigger grid-level selection.
    // Child nodes inside grid columns dispatch their own nodeselect chain; the grid
    // wrapper selecting itself would overwrite the child selection in the builder.
    // Two sources of grid-internal clicks must be guarded:
    //   1. LWC retargets event.target to c-grid-renderer for clicks inside its shadow.
    //   2. Column slot header clicks carry data-column-id in the composed path
    //      (visible because the slot div lives in c-grid-renderer's own shadow layer).
    if (this.isGrid) {
      // Guard 1: composedPath exposes internal shadow elements in native shadow —
      // any column slot div carries data-column-id.
      const path = event.composedPath ? event.composedPath() : [];
      const clickedInsideColumn = path.some(
        (el) => el instanceof Element && el.dataset?.columnId,
      );
      if (clickedInsideColumn) {
        return;
      }
      // Guard 2: in synthetic shadow / LWC retargeting, composedPath stops at the
      // c-grid-renderer host. event.target is retargeted to c-grid-renderer, so we
      // check if the click target IS the grid renderer element.
      const gridRenderer = this.template.querySelector("c-grid-renderer");
      if (gridRenderer && event.target === gridRenderer) {
        return;
      }
    }
    // Apply selected class immediately without waiting for parent re-render
    const el = this.template.querySelector(".doc-node");
    if (el) {
      el.classList.add("doc-node--selected");
    }
    // Use "nodeselect" to avoid colliding with the native select event
    // that fires from <input> elements inside child renderers
    this.dispatchEvent(new CustomEvent("nodeselect", { detail: this.node }));
  }

  handleDelete(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("childdelete", {
        detail: { childId: this.node.id, sectionId: this.sectionId },
      }),
    );
  }

  handleMoveUp(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("moveup", {
        detail: { childId: this.node.id, sectionId: this.sectionId },
      }),
    );
  }

  handleMoveDown(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("movedown", {
        detail: { childId: this.node.id, sectionId: this.sectionId },
      }),
    );
  }

  handleDuplicate(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("duplicatechild", {
        detail: { childId: this.node.id, sectionId: this.sectionId },
      }),
    );
  }

  handleNodeSelectFromChild(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("nodeselect", { detail: event.detail }));
  }

  handleGridSelfSelect() {
    const el = this.template.querySelector(".doc-node");
    if (el) {
      el.classList.add("doc-node--selected");
    }
    this.dispatchEvent(new CustomEvent("nodeselect", { detail: this.node }));
  }

  handleChildUpdate(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("childupdate", { detail: event.detail }),
    );
  }

  handleChildDelete(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("childdelete", { detail: event.detail }),
    );
  }

  handleAddRow(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("addrow", { detail: event.detail }));
  }

  handleDeleteRow(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("deleterow", { detail: event.detail }));
  }

  handleRequestImageUpload(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("requestimageupload", { detail: event.detail }));
  }

  handleAddColumn(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("addcolumn", { detail: event.detail }));
  }

  handleDeleteColumn(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("deletecolumn", { detail: event.detail }),
    );
  }

  handleColumnSelect(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("columnselect", { detail: event.detail }));
  }

  handleBodyCellSelect(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("bodycellselect", { detail: event.detail }));
  }
}