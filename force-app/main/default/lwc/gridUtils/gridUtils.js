const GRID_MIN_WIDTH_PERCENT = 5;
const GRID_DEFAULT_GAP = "12px";
const GRID_ROW_TOTAL_WIDTH = 100;
const GRID_DEFAULT_COLUMNS_PER_ROW = 12;
const GRID_ROW_WIDTH_EPSILON = 0.05;

function cloneGridNode(node) {
  if (!node || typeof node !== "object") {
    return node;
  }

  const cloned = {
    id: node.id,
    type: node.type,
    style: node.style ? { ...node.style } : {},
    children: [],
  };

  if (Object.prototype.hasOwnProperty.call(node, "value")) {
    cloned.value = node.value;
  }
  if (Object.prototype.hasOwnProperty.call(node, "href")) {
    cloned.href = node.href;
  }
  if (Object.prototype.hasOwnProperty.call(node, "inlineLinks")) {
    cloned.inlineLinks = Array.isArray(node.inlineLinks)
      ? node.inlineLinks.map((entry) => ({ ...entry }))
      : [];
  }
  if (Object.prototype.hasOwnProperty.call(node, "activeInlineLinkKey")) {
    cloned.activeInlineLinkKey = node.activeInlineLinkKey;
  }
  if (Object.prototype.hasOwnProperty.call(node, "activeInlineLinkStartIndex")) {
    cloned.activeInlineLinkStartIndex = node.activeInlineLinkStartIndex;
  }
  if (Object.prototype.hasOwnProperty.call(node, "activeInlineLinkEndIndex")) {
    cloned.activeInlineLinkEndIndex = node.activeInlineLinkEndIndex;
  }
  if (Object.prototype.hasOwnProperty.call(node, "listType")) {
    cloned.listType = node.listType;
  }
  if (Object.prototype.hasOwnProperty.call(node, "defaultChildListType")) {
    cloned.defaultChildListType = node.defaultChildListType;
  }
  if (Object.prototype.hasOwnProperty.call(node, "items")) {
    cloned.items = Array.isArray(node.items)
      ? node.items.map((item) => ({
          text: String(item?.text ?? item?.value ?? ""),
          children: Array.isArray(item?.children)
            ? item.children.map((child) => cloneGridNode(child))
            : [],
        }))
      : [];
  }
  if (Object.prototype.hasOwnProperty.call(node, "level")) {
    cloned.level = node.level;
  }
  if (Object.prototype.hasOwnProperty.call(node, "label")) {
    cloned.label = node.label;
  }
  if (Object.prototype.hasOwnProperty.call(node, "visibility")) {
    const v = node.visibility;
    if (v && typeof v === "object" && !Array.isArray(v) && v.conditionId) {
      cloned.visibility = v.inverse === true
        ? { conditionId: v.conditionId, inverse: true }
        : { conditionId: v.conditionId };
    } else {
      cloned.visibility = null;
    }
  }

  if (Array.isArray(node.children) && node.children.length > 0) {
    cloned.children = node.children.map((child) => cloneGridNode(child));
  }

  return cloned;
}

function formatGridPercent(value) {
  const numeric = Number(value);
  const rounded = Number.isFinite(numeric)
    ? Math.round(Math.max(0, numeric) * 1000) / 1000
    : 0;

  return `${rounded
    .toFixed(3)
    .replace(/\.0+$/, "")
    .replace(/(\.\d*?)0+$/, "$1")}%`;
}

function parseGridWidthValue(value) {
  if (value === null || value === undefined) {
    return null;
  }

  const rawValue = String(value).trim();
  if (!rawValue) {
    return null;
  }

  const numeric = parseFloat(rawValue.replace("%", ""));
  return Number.isFinite(numeric) ? numeric : null;
}

function sanitizeGridStyle(style = {}) {
  const sanitized = { ...(style || {}) };
  delete sanitized.display;
  delete sanitized["grid-template-columns"];

  if (!sanitized.gap) {
    sanitized.gap = GRID_DEFAULT_GAP;
  }

  return sanitized;
}

function getDefaultGridWidthValue(columnCount = 1) {
  const normalizedColumnCount = Math.max(
    1,
    Math.min(columnCount, GRID_DEFAULT_COLUMNS_PER_ROW),
  );
  return GRID_ROW_TOTAL_WIDTH / normalizedColumnCount;
}

function buildDefaultGridColumns(gridId) {
  const initialWidth = getDefaultGridWidthValue(2);

  return [1, 2].map((columnNumber) => ({
    id: `${gridId}_col_${columnNumber}`,
    type: "gridColumn",
    label: `Column ${columnNumber}`,
    style: {
      width: formatGridPercent(initialWidth),
    },
    children: [],
  }));
}

function getSlotsForColumn(column) {
  const preset = column?.style?.["width-preset"];
  if (preset && preset !== "auto") {
    const parts = String(preset).split("/");
    const num = parseInt(parts[0], 10);
    if (Number.isFinite(num) && num > 0) {
      return num;
    }
  }
  return 1;
}

function pctToTwelfths(pctStr) {
  const pct = parseFloat(String(pctStr || "").replace("%", ""));
  if (!Number.isFinite(pct) || pct <= 0) {
    return "?/12";
  }

  const x = Math.min(12, Math.max(1, Math.round((pct * 12) / 100)));
  return `${x}/12`;
}

function computeGridFallbackWidth(columns) {
  const perRowCount = Math.max(
    1,
    Math.min((Array.isArray(columns) ? columns.length : 0) || 1, GRID_DEFAULT_COLUMNS_PER_ROW),
  );
  return formatGridPercent(GRID_ROW_TOTAL_WIDTH / perRowCount);
}

function parseGridWidthWeight(value) {
  const numeric = parseFloat(String(value || "").replace("%", ""));
  return Number.isFinite(numeric) && numeric > 0 ? numeric : null;
}

function buildGridRowLayouts(columns) {
  const rawColumns = Array.isArray(columns) ? columns : [];
  const rows = [];
  const fallbackWidth = getDefaultGridWidthValue(
    Math.min(rawColumns.length || 1, GRID_DEFAULT_COLUMNS_PER_ROW),
  );
  let currentRowColumns = [];
  let currentRowWidth = 0;

  const pushRow = () => {
    if (!currentRowColumns.length) {
      return;
    }

    rows.push({
      columns: currentRowColumns,
      width: currentRowWidth,
      remainingWidth: Math.max(0, GRID_ROW_TOTAL_WIDTH - currentRowWidth),
    });
    currentRowColumns = [];
    currentRowWidth = 0;
  };

  rawColumns.forEach((column, index) => {
    let width = parseGridWidthValue(column?.style?.width);
    if (!Number.isFinite(width) || width <= 0) {
      width = fallbackWidth;
    }

    width = Math.min(
      GRID_ROW_TOTAL_WIDTH,
      Math.max(GRID_MIN_WIDTH_PERCENT, width),
    );

    const shouldWrap =
      currentRowColumns.length > 0 &&
      currentRowWidth + width > GRID_ROW_TOTAL_WIDTH + GRID_ROW_WIDTH_EPSILON;

    if (shouldWrap) {
      pushRow();
    }

    currentRowColumns.push({ index, column, width });
    currentRowWidth += width;
  });

  pushRow();

  return rows;
}

function normalizeGridColumns(columns) {
  const rawColumns = Array.isArray(columns) ? columns : [];
  if (!rawColumns.length) {
    return [];
  }

  const TOTAL_SLOTS = 12;

  const preparedColumns = rawColumns.map((column) => ({
    ...column,
    type: "gridColumn",
    style: { ...(column.style || {}) },
    children:
      Array.isArray(column.children) && column.children.length > 0
        ? column.children.map((child) => cloneGridNode(child))
        : [],
  }));

  const rowGroups = [];
  let currentGroup = [];
  let currentSlots = 0;

  preparedColumns.forEach((col) => {
    const slots = getSlotsForColumn(col);
    const shouldWrap =
      currentGroup.length > 0 && currentSlots + slots > TOTAL_SLOTS;
    if (shouldWrap) {
      rowGroups.push(currentGroup);
      currentGroup = [];
      currentSlots = 0;
    }
    currentGroup.push({ col, slots });
    currentSlots += slots;
  });
  if (currentGroup.length) {
    rowGroups.push(currentGroup);
  }

  const result = [];
  let globalIndex = 0;

  rowGroups.forEach((group) => {
    let pinnedSlots = 0;
    let autoCount = 0;
    group.forEach(({ col, slots }) => {
      if (col.style["width-preset"] && col.style["width-preset"] !== "auto") {
        pinnedSlots += slots;
      } else {
        autoCount++;
      }
    });

    const remainingSlots = TOTAL_SLOTS - pinnedSlots;
    const autoSlotSize =
      autoCount > 0 ? Math.floor(remainingSlots / autoCount) : 0;
    const autoWidth =
      autoSlotSize > 0
        ? formatGridPercent((autoSlotSize / TOTAL_SLOTS) * GRID_ROW_TOTAL_WIDTH)
        : formatGridPercent(0);

    group.forEach(({ col }) => {
      const isPinned =
        col.style["width-preset"] && col.style["width-preset"] !== "auto";
      const normalized = {
        ...col,
        label: col.label || `Column ${globalIndex + 1}`,
        style: isPinned
          ? { ...col.style }
          : { ...col.style, width: autoWidth },
      };
      result.push(normalized);
      globalIndex++;
    });
  });

  return result;
}

function normalizeGridNode(node) {
  if (!node || node.type !== "grid") {
    return node;
  }

  const children =
    Array.isArray(node.children) && node.children.length > 0
      ? node.children
      : buildDefaultGridColumns(node.id);

  return {
    ...node,
    style: sanitizeGridStyle(node.style || {}),
    children: normalizeGridColumns(children),
  };
}

export {
  GRID_DEFAULT_COLUMNS_PER_ROW,
  GRID_DEFAULT_GAP,
  GRID_MIN_WIDTH_PERCENT,
  GRID_ROW_TOTAL_WIDTH,
  GRID_ROW_WIDTH_EPSILON,
  buildDefaultGridColumns,
  buildGridRowLayouts,
  computeGridFallbackWidth,
  formatGridPercent,
  getDefaultGridWidthValue,
  getSlotsForColumn,
  normalizeGridColumns,
  normalizeGridNode,
  parseGridWidthValue,
  parseGridWidthWeight,
  pctToTwelfths,
  sanitizeGridStyle,
};