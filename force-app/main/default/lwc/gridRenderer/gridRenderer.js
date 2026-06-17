import { LightningElement, api, track } from "lwc";
import {
  GRID_ROW_TOTAL_WIDTH,
  buildDefaultGridColumns,
  computeGridFallbackWidth,
  formatGridPercent,
  getDefaultGridWidthValue,
  getSlotsForColumn,
  pctToTwelfths,
} from "c/gridUtils";
import getStyleByKey from "@salesforce/apex/DocIntentDefaultBaseStyles.getStyleByKey";
import { styleObjectToString } from "c/editorUtils";

const GRID_TEMP_EXPAND_THRESHOLD_PX = 140;
const GRID_TEMP_EXPAND_WIDTH_PX = 170;
const GRID_DEFAULT_IMAGE_URL = "https://placehold.co/640x360/png?text=Image";

const BLOCK_PICKER_OPTIONS = [
  { type: "heading", label: "Heading" },
  { type: "paragraph", label: "Paragraph" },
  { type: "text", label: "Text" },
  { type: "list", label: "List" },
  { type: "image", label: "Image" },
  { type: "link", label: "Link" },
  { type: "lineBreak", label: "Line Break" },
  { type: "pageBreak", label: "Page Break" },
];

const DOCUMENT_BASE_STYLE_ORDER = [
  "font-family",
  "font-size",
  "color",
  "margin",
  "padding",
];

function redistributeColumnWidths(columns) {
  const equalWidth = formatGridPercent(getDefaultGridWidthValue(columns.length));
  return columns.map((col) => {
    const nextStyle = { ...col.style, width: equalWidth };
    delete nextStyle["width-preset"];
    return { ...col, style: nextStyle };
  });
}

function styleMapToCss(styleMap, orderedKeys = []) {
  if (!styleMap || typeof styleMap !== "object") {
    return "";
  }

  const keysInOrder = [];
  const seen = new Set();

  orderedKeys.forEach((key) => {
    if (Object.prototype.hasOwnProperty.call(styleMap, key)) {
      keysInOrder.push(key);
      seen.add(key);
    }
  });

  Object.keys(styleMap).forEach((key) => {
    if (!seen.has(key)) {
      keysInOrder.push(key);
    }
  });

  return keysInOrder
    .map((key) => {
      const value = styleMap[key];
      if (value === null || value === undefined || value === "") {
        return "";
      }
      return `${key}: ${value}`;
    })
    .filter(Boolean)
    .join("; ");
}

export default class GridRenderer extends LightningElement {
  @api node;
  @api sectionId;
  @api selectedNodeId;
  @api mergeTokens = [];
  // Pass-through props: not used in this component's JS; forwarded to nested c-document-node children via template binding
  @api templateId;
  @api versionId;

  labels = {
    dropHere: "⊕  Drop here",
  };

  _activeGridDropSlot = null;
  _expandedGridDropSlot = null;
  @track _clickExpandedColumnId = null;
  @track _dropZoneColumnId = null;
  @track _dropZoneIndex = -1;
  @track _blockPickerColumnId = null;
  @track _blockPickerOpenUpward = false;
  @track _hoveredBlockId = null;
  _hoverLeaveTimer = null;
  _isDragging = false;
  _boundHandleOutsidePointerDown = null;
  _boundHandleOutsideClick = null;
  _boundHandleDragStart = null;
  _boundHandleDragEnd = null;
  _dragOverTarget = null;
  _elementBaseStyles = {};
  documentBasePreviewStyle = "";

  nextGridNodeId() {
    return `node_${Date.now()}${Math.floor(Math.random() * 1000)}`;
  }

  createGridChildNode(type) {
    const id = this.nextGridNodeId();
    const baseNode = {
      id,
      type,
      children: [],
    };

    switch (type) {
      case "heading":
        return {
          ...baseNode,
          value: "New Heading",
          level: "H1",
          inlineLinks: [],
          style: {},
        };
      case "paragraph":
        return {
          ...baseNode,
          value: "New paragraph text",
          inlineLinks: [],
          style: {},
        };
      case "text":
        return {
          ...baseNode,
          value: "New text",
          inlineLinks: [],
          style: {},
        };
      case "link":
        return {
          ...baseNode,
          value: "Link text",
          href: "https://example.com",
          style: { ...(this._elementBaseStyles["link.base"] || {}) },
        };
      case "list":
        return {
          ...baseNode,
          listType: "ul",
          items: [
            { text: "List item 1", children: [] },
            { text: "List item 2", children: [] },
          ],
          style: { ...(this._elementBaseStyles["list.ul"] || {}) },
        };
      case "lineBreak":
        return {
          ...baseNode,
          style: {},
        };
      case "pageBreak":
        return {
          ...baseNode,
          style: {},
        };
      case "image":
        return {
          ...baseNode,
          value: GRID_DEFAULT_IMAGE_URL,
          style: { ...(this._elementBaseStyles["image.base"] || {}) },
        };
      default:
        return null;
    }
  }

  get gridComputedStyle() {
    if (!this.isGrid) return "";

    const containerStyle = { ...(this.node?.style || {}) };
    delete containerStyle.display;
    delete containerStyle["grid-template-columns"];
    delete containerStyle.gap;

    const defaultGridStyle = `display: flex !important; flex-direction: column !important; gap: ${this.gridGap} !important${this.documentBasePreviewStyle ? "; " + this.documentBasePreviewStyle : ""}`;
    const styleStr = styleObjectToString(containerStyle);

    return styleStr ? `${defaultGridStyle}; ${styleStr}` : defaultGridStyle;
  }

  get isGrid() {
    return this.node?.type === "grid";
  }

  get canDeleteGridColumns() {
    return this.gridColumns.length > 1;
  }

  get gridGap() {
    if (!this.isGrid) {
      return "12px";
    }

    const gap = this.node?.style?.gap;
    if (typeof gap === "string" && gap.trim()) {
      return gap;
    }

    return "12px";
  }

  get gridColumns() {
    if (!this.isGrid) {
      return [];
    }

    const fallbackColumns = [
      {
        id: `${this.node.id}_col_1`,
        type: "gridColumn",
        label: "Column 1",
        style: { width: formatGridPercent(50) },
        children: [],
      },
      {
        id: `${this.node.id}_col_2`,
        type: "gridColumn",
        label: "Column 2",
        style: { width: formatGridPercent(50) },
        children: [],
      },
    ];

    const columns =
      Array.isArray(this.node?.children) && this.node.children.length > 0
        ? this.node.children
        : fallbackColumns;

    const fallbackWidth = computeGridFallbackWidth(columns);

    return columns.map((column, index) => {
      const allChildren = Array.isArray(column.children) ? column.children : [];

      const isClickExpanded = this._clickExpandedColumnId === column.id;

      let slotClass =
        "grid-layout-slot min-h-[92px] rounded-lg bg-white flex flex-col items-stretch justify-start p-[10px] overflow-visible min-w-0";
      if (this.selectedNodeId === column.id) {
        slotClass += " grid-layout-slot-selected";
      }
      if (isClickExpanded) {
        slotClass += " grid-layout-slot-click-expanded";
      }

      const preset = column?.style?.["width-preset"];
      const effectiveWidth = column?.style?.width || fallbackWidth;

      // Determine which block is currently "active" in the whole grid.
      // Hovered block takes priority; if nothing is hovered, fall back to the selected node.
      const activeBlockId = this._hoveredBlockId || this.selectedNodeId || null;

      // Each block gets a host class so documentNode can force-hide its toolbar
      // when it is not the active block. Only applied when there is a clear active block;
      // if nothing is active (activeBlockId null) we leave all blocks without the class
      // so they remain individually hoverable via CSS.
      const processedChildren = allChildren.map((child) => {
        const isInactive = activeBlockId && activeBlockId !== child.id;
        // grid-block — always present; signals grid context to documentNode.css.
        // grid-block-expanded — added when the column is click-expanded; unlocks
        //   the interactive toolbar and restores normal text display.
        // grid-block-inactive — non-active sibling; toolbar suppressed.
        // grid-block-hovered — JS-tracked hover; keeps toolbar pointer-events: auto
        //   while cursor travels the 32px gap from block content to the toolbar.
        let blockHostClass = isClickExpanded
          ? "grid-block grid-block-expanded"
          : "grid-block";
        if (isInactive) {
          blockHostClass += " grid-block-inactive";
        } else if (isClickExpanded && this._hoveredBlockId === child.id) {
          blockHostClass += " grid-block-hovered";
        }
        return { node: child, id: child.id, blockHostClass };
      });

      // Interleaved list: drop-zone, block, drop-zone, block, …, drop-zone.
      // Rendered as a single for:each so LWC can key each item correctly.
      // Tailwind scanner anchors — do not remove:
      //   h-10 bg-[#eef3ff] border-[#1664f5] text-[#1664f5] text-[11px] tracking-[0.3px]
      //   whitespace-nowrap whitespace-normal overflow-visible
      const interleavedItems = [];
      for (let i = 0; i <= allChildren.length; i++) {
        const isActive =
          this._dropZoneColumnId === column.id && this._dropZoneIndex === i;
        const dropZoneClass = isActive
          ? "relative h-10 rounded-md bg-[#eef3ff] border-2 border-dashed border-[#1664f5] transition-all duration-150 ease-out overflow-visible"
          : "relative h-1.5 rounded-md bg-transparent border-2 border-dashed border-transparent transition-all duration-150 ease-out overflow-visible";
        interleavedItems.push({
          id: `${column.id}_dz_${i}`,
          isDropZone: true,
          isBlock: false,
          dropIndex: i,
          columnId: column.id,
          dropZoneClass,
          isActive,
        });
        if (i < allChildren.length) {
          const child = processedChildren[i];
          interleavedItems.push({
            id: child.id,
            isDropZone: false,
            isBlock: true,
            node: child.node,
            blockHostClass: child.blockHostClass,
          });
        }
      }

      return {
        ...column,
        label: column.label || `Column ${index + 1}`,
        children: allChildren,
        processedChildren,
        interleavedItems,
        hasChildren: allChildren.length > 0,
        isPickerOpen: this._blockPickerColumnId === column.id,
        width: effectiveWidth,
        widthLabel: preset ? preset : pctToTwelfths(effectiveWidth),
        slotClass,
        isClickExpanded,
        nestedClass: isClickExpanded
          ? "flex flex-col min-w-0 w-full overflow-visible mt-2 grid-layout-nested"
          : "flex flex-col min-w-0 w-full overflow-hidden mt-2 grid-layout-nested",
        nestedStyle: isClickExpanded ? "" : "--di-text-ws: nowrap",
      };
    });
  }

  get gridRows() {
    const columns = this.gridColumns;
    if (!columns.length) {
      return [];
    }

    const TOTAL_SLOTS = 12;

    const rows = [];
    let currentRowColumns = [];
    let currentRowSlots = 0;

    const pushRow = () => {
      if (!currentRowColumns.length) {
        return;
      }

      const rowIndex = rows.length + 1;

      let pinnedSlots = 0;
      let autoCount = 0;
      currentRowColumns.forEach(({ column, slots }) => {
        const preset = column?.style?.["width-preset"];
        if (preset && preset !== "auto") {
          pinnedSlots += slots;
        } else {
          autoCount++;
        }
      });

      const remainingSlots = TOTAL_SLOTS - pinnedSlots;
      const autoSlotSize =
        autoCount > 0 ? Math.floor(remainingSlots / autoCount) : 0;
      const leftoverSlots = remainingSlots - autoSlotSize * autoCount;

      const rowColumns = currentRowColumns.map(({ column, slots: colSlots }) => {
        const preset = column?.style?.["width-preset"];
        const isPinned = preset && preset !== "auto";
        const slotCount = isPinned ? colSlots : autoSlotSize;
        const flexWeight = (slotCount / TOTAL_SLOTS) * GRID_ROW_TOTAL_WIDTH;

        const isClickExpanded = this._clickExpandedColumnId === column.id;
        const minWidthPart = isClickExpanded ? `${GRID_TEMP_EXPAND_WIDTH_PX}px` : "0";

        const flexStyle = `flex: ${flexWeight} ${flexWeight} 0 !important; min-width: ${minWidthPart} !important`;

        // Build user-defined column styles, excluding layout keys managed by the grid system.
        const userStyle = { ...(column?.style || {}) };
        delete userStyle.width;
        delete userStyle["width-preset"];
        const userStyleStr = styleMapToCss(userStyle);
        const slotCombinedStyle = userStyleStr ? `${flexStyle}; ${userStyleStr}` : flexStyle;

        return {
          ...column,
          slotFlexStyle: flexStyle,
          slotCombinedStyle,
        };
      });

      const hasAutoSlot = leftoverSlots > 0;
      const autoSlotPct = (leftoverSlots / TOTAL_SLOTS) * GRID_ROW_TOTAL_WIDTH;
      const autoSlotWidth = formatGridPercent(autoSlotPct);

      rows.push({
        id: `${this.node.id}_row_${rowIndex}`,
        rowStyle: `display: flex !important; align-items: stretch !important; gap: ${this.gridGap} !important`,
        columns: rowColumns,
        hasAutoSlot,
        autoSlotStyle: `flex: ${autoSlotPct} ${autoSlotPct} 0 !important; min-width: 0 !important`,
        autoSlotWidth,
        autoWidthLabel: pctToTwelfths(autoSlotWidth),
        insertAfterColumnId: rowColumns[rowColumns.length - 1]?.id || null,
      });

      currentRowColumns = [];
      currentRowSlots = 0;
    };

    for (const column of columns) {
      const slots = getSlotsForColumn(column);
      const shouldWrap = currentRowColumns.length > 0 && currentRowSlots + slots > TOTAL_SLOTS;

      if (shouldWrap) {
        pushRow();
      }

      currentRowColumns.push({ column, slots });
      currentRowSlots += slots;
    }

    pushRow();

    return rows;
  }

  connectedCallback() {
    if (!this._boundHandleOutsidePointerDown) {
      this._boundHandleOutsidePointerDown = this.handleOutsidePointerDown.bind(this);
      document.addEventListener("pointerdown", this._boundHandleOutsidePointerDown, {
        capture: true,
      });
    }

    // Bubble-phase click listener closes the block picker when clicking outside it.
    // Must be bubble (not capture) so that handleBlockPickerSelect's stopPropagation()
    // suppresses this listener for clicks on picker options, preventing a race where
    // the pointerdown re-render removes the picker button before click fires.
    if (!this._boundHandleOutsideClick) {
      this._boundHandleOutsideClick = this.handleOutsideClick.bind(this);
      document.addEventListener("click", this._boundHandleOutsideClick);
    }

    if (!this._boundHandleDragStart) {
      this._boundHandleDragStart = () => {
        this._isDragging = true;
      };
      this._boundHandleDragEnd = () => {
        this._dropZoneColumnId = null;
        this._dropZoneIndex = -1;
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        Promise.resolve().then(() => {
          this._isDragging = false;
        });
      };
      document.addEventListener("dragstart", this._boundHandleDragStart, {
        capture: true,
      });
      document.addEventListener("dragend", this._boundHandleDragEnd, {
        capture: true,
      });
    }

    this.loadBaseStyles();
  }

  async loadBaseStyles() {
    try {
      const [documentBase, linkBase, imageBase, listUl, listOl] =
        await Promise.all([
          getStyleByKey({ key: "document.base" }),
          getStyleByKey({ key: "link.base" }),
          getStyleByKey({ key: "image.base" }),
          getStyleByKey({ key: "list.ul" }),
          getStyleByKey({ key: "list.ol" }),
        ]);

      this.documentBasePreviewStyle = styleMapToCss(
        documentBase,
        DOCUMENT_BASE_STYLE_ORDER,
      );

      this._elementBaseStyles = {
        "link.base": linkBase || {},
        "image.base": imageBase || {},
        "list.ul": listUl || {},
        "list.ol": listOl || {},
      };
    } catch (error) {
      console.error("Error loading base styles:", error);
      this.documentBasePreviewStyle = "";
    }
  }

  disconnectedCallback() {
    if (this._boundHandleOutsidePointerDown) {
      document.removeEventListener(
        "pointerdown",
        this._boundHandleOutsidePointerDown,
        { capture: true },
      );
      this._boundHandleOutsidePointerDown = null;
    }

    if (this._boundHandleOutsideClick) {
      document.removeEventListener("click", this._boundHandleOutsideClick);
      this._boundHandleOutsideClick = null;
    }

    if (this._hoverLeaveTimer) {
      clearTimeout(this._hoverLeaveTimer);
      this._hoverLeaveTimer = null;
    }

    if (this._boundHandleDragStart) {
      document.removeEventListener("dragstart", this._boundHandleDragStart, {
        capture: true,
      });
      document.removeEventListener("dragend", this._boundHandleDragEnd, {
        capture: true,
      });
      this._boundHandleDragStart = null;
      this._boundHandleDragEnd = null;
    }

    this.resetGridDropSlotState();
    this.collapseClickedSlot();
  }

  handleGridDragOver(event) {
    event.preventDefault();
    event.stopPropagation();

    this.expandGridDropSlotIfNeeded(event.currentTarget);
  }

  handleGridDragLeave(event) {
    event.preventDefault();
    event.stopPropagation();

    const leavingElement = event.currentTarget;
    const nextElement = event.relatedTarget;
    if (nextElement && leavingElement?.contains(nextElement)) {
      return;
    }

    if (this._activeGridDropSlot === leavingElement) {
      this.resetGridDropSlotState();
    }
  }

  handleColumnDropZoneDragEnter(event) {
    event.preventDefault();
    event.stopPropagation();
    const columnId = event.currentTarget.dataset.columnId;
    const dropIndex = parseInt(event.currentTarget.dataset.dropIndex, 10);
    if (columnId && Number.isFinite(dropIndex)) {
      this._dropZoneColumnId = columnId;
      this._dropZoneIndex = dropIndex;
    }
  }

  handleColumnDropZoneDragOver(event) {
    event.preventDefault();
    event.stopPropagation();
    event.dataTransfer.dropEffect = "copy";
  }

  handleColumnDropZoneDragLeave(event) {
    event.preventDefault();
    event.stopPropagation();
    const leavingEl = event.currentTarget;
    const next = event.relatedTarget;
    if (next && leavingEl.contains(next)) {
      return;
    }
    const columnId = leavingEl.dataset.columnId;
    const dropIndex = parseInt(leavingEl.dataset.dropIndex, 10);
    if (
      this._dropZoneColumnId === columnId &&
      this._dropZoneIndex === dropIndex
    ) {
      this._dropZoneColumnId = null;
      this._dropZoneIndex = -1;
    }
  }

  handleColumnDropZoneDrop(event) {
    event.preventDefault();
    event.stopPropagation();

    const columnId = event.currentTarget.dataset.columnId;
    const dropIndex = parseInt(event.currentTarget.dataset.dropIndex, 10);

    this._dropZoneColumnId = null;
    this._dropZoneIndex = -1;
    this.resetGridDropSlotState();

    const type = event.dataTransfer?.getData("text/plain");
    const allowedTypes = [
      "heading", "paragraph", "text", "link", "list",
      "image", "lineBreak", "pageBreak",
    ];
    if (!allowedTypes.includes(type) || !columnId) {
      return;
    }

    const newNode = this.createGridChildNode(type);
    if (!newNode) {
      return;
    }

    const insertAt = Number.isFinite(dropIndex) ? dropIndex : undefined;
    const updatedColumns = this.gridColumns.map((column) => {
      if (column.id !== columnId) {
        return column;
      }
      const children = [...(column.children || [])];
      if (insertAt !== undefined && insertAt < children.length) {
        children.splice(insertAt, 0, newNode);
      } else {
        children.push(newNode);
      }
      return { ...column, children };
    });

    this.dispatchGridNodeUpdate(updatedColumns);
  }

  handleGridRowDragOver(event) {
    const expandedSlot = this._expandedGridDropSlot;
    if (!(expandedSlot instanceof HTMLElement)) {
      return;
    }

    const { clientX, clientY } = event;
    const rect = expandedSlot.getBoundingClientRect();
    const pointerInsideExpandedSlot =
      clientX >= rect.left &&
      clientX <= rect.right &&
      clientY >= rect.top &&
      clientY <= rect.bottom;

    if (pointerInsideExpandedSlot) {
      return;
    }

    const nearestSlotAtPointer = this.findNearestGridSlot(event.target);
    if (nearestSlotAtPointer === expandedSlot) {
      return;
    }

    this.resetGridDropSlotState();
  }

  handleGridContainerClick(event) {
    event.stopPropagation();
    this.dispatchEvent(new CustomEvent("selectself", { bubbles: false, composed: false }));
  }

  handleGridColumnSelect(event) {
    event.stopPropagation();
    const slotElement = event.currentTarget;
    const columnId = slotElement.dataset.columnId;
    if (!columnId) {
      return;
    }

    this.expandGridSlotForClick(slotElement);

    this.dispatchEvent(
      new CustomEvent("nodeselect", {
        detail: { id: columnId },
      }),
    );
  }

  handleGridDrop(event) {
    event.preventDefault();
    event.stopPropagation();

    this._dropZoneColumnId = null;
    this._dropZoneIndex = -1;
    this.resetGridDropSlotState();

    const type = event.dataTransfer?.getData("text/plain");
    const allowedTypes = [
      "heading",
      "paragraph",
      "text",
      "link",
      "list",
      "image",
      "lineBreak",
      "pageBreak",
    ];
    if (!allowedTypes.includes(type)) {
      return;
    }

    const columnId = event.currentTarget.dataset.columnId;
    if (!columnId) {
      return;
    }

    const newNode = this.createGridChildNode(type);
    if (!newNode) {
      return;
    }

    const updatedColumns = this.gridColumns.map((column) => {
      if (column.id !== columnId) {
        return column;
      }
      return {
        ...column,
        children: [...(column.children || []), newNode],
      };
    });

    this.dispatchGridNodeUpdate(updatedColumns);
  }

  handleGridAutoDrop(event) {
    event.preventDefault();
    event.stopPropagation();

    this.resetGridDropSlotState();

    const type = event.dataTransfer?.getData("text/plain");
    const allowedTypes = [
      "heading",
      "paragraph",
      "text",
      "link",
      "list",
      "image",
      "lineBreak",
      "pageBreak",
    ];
    if (!allowedTypes.includes(type)) {
      return;
    }

    const insertAfterColumnId = event.currentTarget.dataset.insertAfterColumnId;

    const childNode = this.createGridChildNode(type);
    const nextColumns = [...this.gridColumns];
    let insertIndex = nextColumns.length;

    if (insertAfterColumnId) {
      const afterIndex = nextColumns.findIndex(
        (column) => column.id === insertAfterColumnId,
      );
      if (afterIndex !== -1) {
        insertIndex = afterIndex + 1;
      }
    }

    const newColumn = {
      id: this.nextGridNodeId(),
      type: "gridColumn",
      label: `Column ${nextColumns.length + 1}`,
      style: {},
      children: childNode ? [childNode] : [],
    };

    nextColumns.splice(insertIndex, 0, newColumn);
    this.dispatchGridNodeUpdate(redistributeColumnWidths(nextColumns));
  }

  handleGridAddColumn(event) {
    event.stopPropagation();

    const nextColumns = [...this.gridColumns];
    const newColumn = {
      id: this.nextGridNodeId(),
      type: "gridColumn",
      label: `Column ${nextColumns.length + 1}`,
      style: {},
      children: [],
    };

    nextColumns.push(newColumn);
    this.dispatchGridNodeUpdate(redistributeColumnWidths(nextColumns));
  }

  get blockPickerOptions() {
    return BLOCK_PICKER_OPTIONS;
  }

  handleBlockMouseEnter(event) {
    // Cancel any pending hover-leave timer so moving from block to its toolbar
    // (which overflows the host element bounds) doesn't briefly clear the active state.
    if (this._hoverLeaveTimer) {
      // eslint-disable-next-line @lwc/lwc/no-async-operation
      clearTimeout(this._hoverLeaveTimer);
      this._hoverLeaveTimer = null;
    }
    const blockId = event.currentTarget.dataset.blockId;
    if (blockId) {
      this._hoveredBlockId = blockId;
    }
  }

  handleBlockMouseLeave(event) {
    const blockId = event.currentTarget.dataset.blockId;
    if (this._hoveredBlockId !== blockId) {
      return;
    }
    // Short debounce: the toolbar is position:absolute at top:-32px, which visually
    // sits above the host element's bounding box. Moving the mouse from block content
    // to the toolbar briefly leaves the host hit area, triggering mouseleave.
    // The debounce prevents the toolbar from flickering during that transition.
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this._hoverLeaveTimer = setTimeout(() => {
      this._hoveredBlockId = null;
      this._hoverLeaveTimer = null;
    }, 400);
  }

  // Tailwind scanner anchors — do not remove: bottom-full mb-1
  get blockPickerDropdownClass() {
    const base =
      "absolute z-50 left-0 right-0 bg-white border border-gray-200 rounded-lg shadow-lg overflow-hidden";
    return this._blockPickerOpenUpward
      ? `${base} bottom-full mb-1`
      : `${base} mt-1`;
  }

  handleAddBlock(event) {
    event.stopPropagation();
    const columnId = event.currentTarget.dataset.columnId;
    if (!columnId) {
      return;
    }
    if (this._blockPickerColumnId === columnId) {
      this._blockPickerColumnId = null;
      return;
    }
    // Determine whether to open upward based on available viewport space below the button.
    const btn = event.currentTarget;
    const rect = btn.getBoundingClientRect();
    const spaceBelow = window.innerHeight - rect.bottom;
    this._blockPickerOpenUpward = spaceBelow < 220;
    this._blockPickerColumnId = columnId;
  }

  handleBlockPickerSelect(event) {
    event.stopPropagation();
    const type = event.currentTarget.dataset.blockType;
    const columnId = event.currentTarget.dataset.columnId;
    if (!type || !columnId) {
      return;
    }

    const newNode = this.createGridChildNode(type);
    if (!newNode) {
      return;
    }

    const updatedColumns = this.gridColumns.map((column) => {
      if (column.id !== columnId) {
        return column;
      }
      return {
        ...column,
        children: [...(column.children || []), newNode],
      };
    });

    this._blockPickerColumnId = null;
    this.dispatchGridNodeUpdate(updatedColumns);
  }

  handleDeleteGridColumn(event) {
    event.stopPropagation();
    const columnId = event.currentTarget.dataset.columnId;
    if (!columnId) {
      return;
    }

    const remainingColumns = this.gridColumns.filter(
      (column) => column.id !== columnId,
    );

    const nextColumns = remainingColumns.length
      ? remainingColumns
      : buildDefaultGridColumns(this.node.id);

    this.dispatchGridNodeUpdate(nextColumns);
  }

  dispatchGridNodeUpdate(updatedColumns) {
    const updatedNode = {
      ...this.node,
      children: updatedColumns,
    };

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  handleGridNodeSelect(event) {
    event.stopPropagation();

    const selectedNodeId = event.detail?.id;
    if (selectedNodeId) {
      const parentColumn = this.gridColumns.find(
        (col) => Array.isArray(col.children) && col.children.some((child) => child.id === selectedNodeId),
      );
      if (parentColumn && this._clickExpandedColumnId !== parentColumn.id) {
        this._clickExpandedColumnId = parentColumn.id;
      }
    }

    this.dispatchEvent(new CustomEvent("nodeselect", { detail: event.detail }));
  }

  handleGridChildUpdate(event) {
    event.stopPropagation();
    const updatedChild = event.detail?.child;
    if (!updatedChild?.id) {
      return;
    }

    const updatedColumns = this.gridColumns.map((column) => {
      if (!Array.isArray(column.children)) {
        return column;
      }

      let hasUpdatedChild = false;
      const children = column.children.map((child) => {
        if (child.id !== updatedChild.id) {
          return child;
        }
        hasUpdatedChild = true;
        return updatedChild;
      });

      return hasUpdatedChild ? { ...column, children } : column;
    });

    this.dispatchGridNodeUpdate(updatedColumns);
  }

  handleGridChildDelete(event) {
    event.stopPropagation();
    const childId = event.detail?.childId;
    if (!childId) {
      return;
    }

    const updatedColumns = this.gridColumns.map((column) => ({
      ...column,
      children: (column.children || []).filter((child) => child.id !== childId),
    }));

    this.dispatchGridNodeUpdate(updatedColumns);
  }

  handleGridChildDuplicate(event) {
    event.stopPropagation();
    const childId = event.detail?.childId;
    if (!childId) {
      return;
    }

    const updatedColumns = this.gridColumns.map((column) => {
      const children = column.children || [];
      const idx = children.findIndex((child) => child.id === childId);
      if (idx === -1) {
        return column;
      }
      const cloned = JSON.parse(JSON.stringify(children[idx]));
      cloned.id = this.nextGridNodeId();
      const updatedChildren = [
        ...children.slice(0, idx + 1),
        cloned,
        ...children.slice(idx + 1),
      ];
      return { ...column, children: updatedChildren };
    });

    this.dispatchGridNodeUpdate(updatedColumns);
  }

  handleGridChildRequestImageUpload(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("requestimageupload", { detail: event.detail }),
    );
  }

  handleGridChildMoveUp(event) {
    event.stopPropagation();
    const childId = event.detail?.childId;
    if (!childId) {
      return;
    }

    const updatedColumns = this.gridColumns.map((column) => {
      const children = [...(column.children || [])];
      const idx = children.findIndex((child) => child.id === childId);
      if (idx > 0) {
        [children[idx - 1], children[idx]] = [children[idx], children[idx - 1]];
        return { ...column, children };
      }
      return column;
    });

    this.dispatchGridNodeUpdate(updatedColumns);
  }

  handleGridChildMoveDown(event) {
    event.stopPropagation();
    const childId = event.detail?.childId;
    if (!childId) {
      return;
    }

    const updatedColumns = this.gridColumns.map((column) => {
      const children = [...(column.children || [])];
      const idx = children.findIndex((child) => child.id === childId);
      if (idx !== -1 && idx < children.length - 1) {
        [children[idx], children[idx + 1]] = [children[idx + 1], children[idx]];
        return { ...column, children };
      }
      return column;
    });

    this.dispatchGridNodeUpdate(updatedColumns);
  }

  findNearestGridSlot(sourceElement) {
    if (!(sourceElement instanceof Element)) {
      return null;
    }

    return sourceElement.closest(".grid-layout-slot");
  }

  expandGridDropSlotIfNeeded(slotElement) {
    if (!(slotElement instanceof HTMLElement)) {
      return;
    }

    this.setActiveGridDropSlot(slotElement);

    const slotWidth = slotElement.getBoundingClientRect().width;
    if (slotWidth >= GRID_TEMP_EXPAND_THRESHOLD_PX) {
      if (
        this._expandedGridDropSlot &&
        this._expandedGridDropSlot !== slotElement
      ) {
        this.collapseExpandedDragSlot();
      }
      return;
    }

    if (
      this._expandedGridDropSlot &&
      this._expandedGridDropSlot !== slotElement
    ) {
      this.collapseExpandedDragSlot();
    }

    if (this._expandedGridDropSlot !== slotElement) {
      slotElement.style.setProperty(
        "min-width",
        `${GRID_TEMP_EXPAND_WIDTH_PX}px`,
        "important",
      );
      slotElement.classList.add("grid-layout-slot-temp-expanded");
      this._expandedGridDropSlot = slotElement;
    }
  }

  setActiveGridDropSlot(slotElement) {
    if (this._activeGridDropSlot && this._activeGridDropSlot !== slotElement) {
      this._activeGridDropSlot.classList.remove("grid-layout-slot-drop-active");
    }

    slotElement.classList.add("grid-layout-slot-drop-active");
    this._activeGridDropSlot = slotElement;
  }

  collapseExpandedDragSlot() {
    const slot = this._expandedGridDropSlot;
    if (!(slot instanceof HTMLElement)) {
      this._expandedGridDropSlot = null;
      return;
    }

    slot.classList.remove("grid-layout-slot-temp-expanded");

    if (this._clickExpandedColumnId === slot.dataset.columnId) {
      slot.classList.add("grid-layout-slot-click-expanded");
    } else {
      slot.style.setProperty("min-width", "0", "important");
    }

    this._expandedGridDropSlot = null;
  }

  resetExpandedGridDropSlot() {
    this.collapseExpandedDragSlot();
  }

  resetActiveGridDropSlot() {
    if (!(this._activeGridDropSlot instanceof HTMLElement)) {
      return;
    }

    this._activeGridDropSlot.classList.remove("grid-layout-slot-drop-active");
    this._activeGridDropSlot = null;
  }

  resetGridDropSlotState() {
    this.collapseExpandedDragSlot();
    this.resetActiveGridDropSlot();
  }

  expandGridSlotForClick(slotElement) {
    if (!(slotElement instanceof HTMLElement)) {
      return;
    }

    const columnId = slotElement.dataset.columnId;
    if (!columnId) {
      return;
    }

    if (this._clickExpandedColumnId === columnId) {
      return;
    }

    this._clickExpandedColumnId = columnId;
  }

  collapseClickedSlot() {
    if (this._clickExpandedColumnId !== null) {
      this._clickExpandedColumnId = null;
    }
  }

  resetClickedGridSlot() {
    this.collapseClickedSlot();
  }

  handleOutsideClick(event) {
    if (!this._blockPickerColumnId) {
      return;
    }
    // composedPath() exposes shadow DOM internals at document scope where LWC
    // retargets event.target to the component host.
    const path = event.composedPath ? event.composedPath() : [];
    const pickerEl = this.template.querySelector(
      `[data-picker-column-id="${this._blockPickerColumnId}"]`,
    );
    const isInsidePicker =
      pickerEl instanceof HTMLElement &&
      path.some(
        (el) => el === pickerEl || (el instanceof Element && pickerEl.contains(el)),
      );
    if (!isInsidePicker) {
      this._blockPickerColumnId = null;
    }
  }

  handleOutsidePointerDown(event) {
    if (!this._clickExpandedColumnId) {
      return;
    }

    const target = event.target;
    const isDraggableTarget =
      target instanceof Element && target.closest("[draggable='true']") !== null;
    if (isDraggableTarget || this._isDragging) {
      return;
    }

    // Primary check: walk the composed event path and look for any element
    // carrying data-column-id matching the expanded column. This is the most
    // reliable approach because:
    //   1. It works when the toolbar overflows the slot's bounding rect
    //      horizontally (narrow columns where toolbar > column width).
    //   2. It works across LWC shadow boundaries — no cross-shadow contains()
    //      is needed, and no element identity comparison (which fails under LWS
    //      proxy wrapping) is required.
    //   3. dataset.columnId is a plain string comparison, safe across proxies.
    const composedPath = event.composedPath ? event.composedPath() : [];
    const isClickInExpandedColumn = composedPath.some(
      (el) =>
        el instanceof Element &&
        el.dataset?.columnId === this._clickExpandedColumnId,
    );
    if (isClickInExpandedColumn) {
      return;
    }

    const expandedSlot = this.template.querySelector(
      `[data-column-id="${this._clickExpandedColumnId}"]`,
    );

    if (!(expandedSlot instanceof HTMLElement)) {
      this._clickExpandedColumnId = null;
      return;
    }

    // Bounding-rect fallback: covers elements inside the slot subtree that do
    // not carry data-column-id (e.g. the nested content wrapper div).
    // Extend the rect upward 48px to cover the floating toolbar (top: -32px),
    // and extend right 80px to cover toolbar buttons that overflow narrow columns.
    const rect = expandedSlot.getBoundingClientRect();
    const x = event.clientX;
    const y = event.clientY;

    const isInsideSlotArea =
      x >= rect.left - 4 &&
      x <= rect.right + 80 &&
      y >= rect.top - 48 &&
      y <= rect.bottom + 8;

    if (isInsideSlotArea) {
      return;
    }

    // Block picker dropdown is absolute-positioned and can extend outside the
    // slot bounding rect. If the picker is open, protect clicks inside it.
    if (this._blockPickerColumnId) {
      const pickerContainer = this.template.querySelector(
        `[data-picker-column-id="${this._blockPickerColumnId}"]`,
      );
      if (pickerContainer instanceof HTMLElement) {
        const isInsidePicker = composedPath.some(
          (el) =>
            el === pickerContainer ||
            (el instanceof Element && pickerContainer.contains(el)),
        );
        if (isInsidePicker) {
          return;
        }
      }
    }

    this.collapseClickedSlot();
  }
}