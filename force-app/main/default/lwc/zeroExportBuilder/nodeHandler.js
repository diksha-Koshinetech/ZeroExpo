import { tableHandler } from "./tableHandler";

function normalizeVisibilityCondition(condition, fallbackId) {
  if (!condition || typeof condition !== "object" || Array.isArray(condition)) {
    return null;
  }

  const field = String(condition.field || "").trim();
  const operator = String(condition.operator || "").trim();
  const value = condition.value;
  const id = String(condition.id || fallbackId || "").trim();

  if (!field || !operator || !id) {
    return null;
  }

  return {
    id,
    field,
    operator,
    value: value === undefined ? null : value,
  };
}

function normalizeVisibilityConfig(visibility) {
  if (
    !visibility ||
    typeof visibility !== "object" ||
    Array.isArray(visibility)
  ) {
    return null;
  }

  // Global condition reference — store only the ID (and optional inverse flag)
  if (visibility.conditionId && typeof visibility.conditionId === "string") {
    const id = visibility.conditionId.trim();
    if (!id) return null;
    const normalized = { conditionId: id };
    if (visibility.inverse === true) normalized.inverse = true;
    return normalized;
  }

  const type = String(visibility.type || "AND")
    .trim()
    .toUpperCase();
  const normalizedType = type === "OR" || type === "CUSTOM" ? type : "AND";
  const label = String(visibility.label || "").trim();
  const logic =
    normalizedType === "CUSTOM" ? String(visibility.logic || "").trim() : "";

  const conditions = Array.isArray(visibility.conditions)
    ? visibility.conditions
        .map((condition, index) =>
          normalizeVisibilityCondition(condition, index + 1),
        )
        .filter(Boolean)
    : [];

  if (!conditions.length) {
    return null;
  }

  return {
    label,
    type: normalizedType,
    logic,
    conditions,
  };
}

export function createNodeDefinition(type, options) {
  const {
    nextNodeId,
    normalizeGridNode,
    buildDefaultGridColumns,
    gridDefaultGap,
    defaultImageUrl,
  } = options;

  const id = nextNodeId();
  const baseNode = {
    id,
    type,
    children: [],
    visibility: null,
  };

  switch (type) {
    case "section":
      return {
        ...baseNode,
        style: {},
      };

    case "heading":
      return {
        ...baseNode,
        value: "New Heading",
        level: "H1",
        inlineLinks: [],
        style: { "font-size": "21px", "font-weight": "bold" },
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
        style: {},
      };

    case "list":
      return {
        ...baseNode,
        listType: "ul",
        items: [
          { text: "List item 1", children: [] },
          { text: "List item 2", children: [] },
        ],
        style: {},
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

    case "table":
      return tableHandler.createInitialTableNode(baseNode);

    case "grid":
      return normalizeGridNode({
        ...baseNode,
        style: {
          gap: gridDefaultGap,
        },
        children: buildDefaultGridColumns(id),
      });

    case "image":
      return {
        ...baseNode,
        value: defaultImageUrl,
        style: {},
      };

    default:
      return baseNode;
  }
}

export function deepCloneDocNode(node, options) {
  const { normalizeInlineLinks, cloneListItems, deepCloneNode } = options;

  if (!node) return null;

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
    cloned.inlineLinks = normalizeInlineLinks(node.inlineLinks);
  }
  if (Object.prototype.hasOwnProperty.call(node, "activeInlineLinkKey")) {
    cloned.activeInlineLinkKey = node.activeInlineLinkKey;
  }
  if (
    Object.prototype.hasOwnProperty.call(node, "activeInlineLinkStartIndex")
  ) {
    cloned.activeInlineLinkStartIndex = node.activeInlineLinkStartIndex;
  }
  if (Object.prototype.hasOwnProperty.call(node, "activeInlineLinkEndIndex")) {
    cloned.activeInlineLinkEndIndex = node.activeInlineLinkEndIndex;
  }
  if (
    Object.prototype.hasOwnProperty.call(node, "activeTextSelectionStartIndex")
  ) {
    cloned.activeTextSelectionStartIndex = node.activeTextSelectionStartIndex;
  }
  if (
    Object.prototype.hasOwnProperty.call(node, "activeTextSelectionEndIndex")
  ) {
    cloned.activeTextSelectionEndIndex = node.activeTextSelectionEndIndex;
  }
  if (Object.prototype.hasOwnProperty.call(node, "listType")) {
    cloned.listType = node.listType;
  }
  if (Object.prototype.hasOwnProperty.call(node, "defaultChildListType")) {
    cloned.defaultChildListType = node.defaultChildListType;
  }
  if (Object.prototype.hasOwnProperty.call(node, "items")) {
    cloned.items = cloneListItems(node.items);
  }
  if (Object.prototype.hasOwnProperty.call(node, "level")) {
    cloned.level = node.level;
  }
  if (Object.prototype.hasOwnProperty.call(node, "config") && node.config !== undefined) {
    cloned.config = node.config ? { ...node.config } : undefined;
  }
  if (Object.prototype.hasOwnProperty.call(node, "label")) {
    cloned.label = node.label;
  }
  if (Object.prototype.hasOwnProperty.call(node, "visibility")) {
    cloned.visibility = normalizeVisibilityConfig(node.visibility);
  }

  // Preserve table-level header config (applies to all header cells globally).
  if (Object.prototype.hasOwnProperty.call(node, "headerConfig")) {
    cloned.headerConfig = node.headerConfig ? { ...node.headerConfig } : {};
  }

  // Preserve table column configs — columns is not part of generic doc-node
  // fields but must survive deep-clone or handleChildUpdate wipes all column
  // formatting every time a cell's text or row style changes.
  if (Object.prototype.hasOwnProperty.call(node, "columns") && Array.isArray(node.columns)) {
    cloned.columns = node.columns.map((col) => ({
      cellConfig: col.cellConfig ? { ...col.cellConfig } : {},
      ...(col.width ? { width: col.width } : {}),
    }));
  }

  if (node.children && Array.isArray(node.children) && node.children.length > 0) {
    cloned.children = node.children.map((child) => deepCloneNode(child));
  }

  if (
    node.children &&
    Array.isArray(node.children) &&
    node.children.length > 0
  ) {
    cloned.children = node.children.map((child) => deepCloneNode(child));
  }

  return cloned;
}

export function findNodeInSectionNode(section, nodeId) {
  if (!section) {
    return null;
  }

  if (section.id === nodeId) {
    return section;
  }

  if (!Array.isArray(section.children)) {
    return null;
  }

  for (const child of section.children) {
    if (child.id === nodeId) {
      return child;
    }

    if (child.type === "grid" && Array.isArray(child.children)) {
      for (const column of child.children) {
        if (column.id === nodeId) {
          return column;
        }

        if (Array.isArray(column.children)) {
          const nestedChild = column.children.find((n) => n.id === nodeId);
          if (nestedChild) {
            return nestedChild;
          }
        }
      }
    }
  }

  return null;
}

export function buildSectionNodesForDisplay(
  documentNodes,
  selectedNodeId,
  documentBaseStyle,
  sectionStyleToString,
) {
  return documentNodes.map((section, index) => {
    const isSelected =
      section.id === selectedNodeId && section.type === "section";
    const styleString = sectionStyleToString(section.style);

    // Section's own style (background, padding etc from template) — NO hardcoded overrides
    const computedSectionStyle = `${documentBaseStyle ? documentBaseStyle + "; " : ""}${styleString || ""}`;

    // Selection indicator — kept separate so it doesn't fight section styles
    const computedSectionBorderClass = isSelected
      ? "builder-section-page builder-section-page--selected"
      : "builder-section-page";

    return {
      ...section,
      sectionNumber: index + 1,
      isSelectedSection: isSelected,
      computedSectionStyle,
      computedSectionBorderClass,
      // Keep for backward compat with tests
      computedSectionBorderStyle: computedSectionStyle,
    };
  });
}

export function refreshSelectedNodeState(
  documentNodes,
  nodeId,
  findNodeInSection,
  deepCloneNode,
) {
  if (!nodeId) {
    return null;
  }

  for (const section of documentNodes) {
    const foundNode = findNodeInSection(section, nodeId);
    if (foundNode) {
      return deepCloneNode(foundNode);
    }
  }

  return null;
}

export function handleNodeSelectState(
  documentNodes,
  nodeId,
  findNodeInSection,
  deepCloneNode,
) {
  return refreshSelectedNodeState(
    documentNodes,
    nodeId,
    findNodeInSection,
    deepCloneNode,
  );
}

export function handleNodeDeleteState(documentNodes, nodeId, selectedNode) {
  const nextDocumentNodes = documentNodes.filter((node) => node.id !== nodeId);
  const nextSelectedNode = selectedNode?.id === nodeId ? null : selectedNode;

  return {
    documentNodes: nextDocumentNodes,
    selectedNode: nextSelectedNode,
  };
}

export function handleNodeUpdateState(documentNodes, updatedNode, options) {
  const {
    syncInlineLinksForNode,
    deepCloneNode,
    normalizeGridNode,
    normalizeGridColumns,
  } = options;

  const clonedUpdatedNode = syncInlineLinksForNode(deepCloneNode(updatedNode));

  const nextDocumentNodes = documentNodes.map((section) => {
    if (section.id === updatedNode.id) {
      return updatedNode.type === "grid"
        ? normalizeGridNode(clonedUpdatedNode)
        : clonedUpdatedNode;
    }

    const clonedSection = deepCloneNode(section);
    if (!Array.isArray(clonedSection.children)) {
      return clonedSection;
    }

    let hasUpdated = false;

    for (
      let index = 0;
      index < clonedSection.children.length && !hasUpdated;
      index++
    ) {
      const child = clonedSection.children[index];

      if (child.id === updatedNode.id) {
        clonedSection.children[index] =
          updatedNode.type === "grid"
            ? normalizeGridNode(clonedUpdatedNode)
            : clonedUpdatedNode;
        hasUpdated = true;
        break;
      }

      if (child.type === "grid" && Array.isArray(child.children)) {
        for (
          let columnIndex = 0;
          columnIndex < child.children.length && !hasUpdated;
          columnIndex++
        ) {
          const column = child.children[columnIndex];

          if (column.id === updatedNode.id) {
            child.children = normalizeGridColumns(
              child.children.map((col) => {
                return col.id === updatedNode.id ? clonedUpdatedNode : col;
              }),
            );
            hasUpdated = true;
            break;
          }

          if (Array.isArray(column.children)) {
            const nestedIndex = column.children.findIndex(
              (nested) => nested.id === updatedNode.id,
            );

            if (nestedIndex !== -1) {
              column.children[nestedIndex] = clonedUpdatedNode;
              hasUpdated = true;
              break;
            }
          }
        }
      }
    }

    clonedSection.children = clonedSection.children.map((child) => {
      return child.type === "grid" ? normalizeGridNode(child) : child;
    });

    return clonedSection;
  });

  return {
    documentNodes: nextDocumentNodes,
    updatedNode: clonedUpdatedNode,
  };
}

export function syncInlineLinksForNodeState(node, options) {
  const { extractInlineLinkKeys, normalizeInlineLinks } = options;

  if (
    !node ||
    (node.type !== "heading" &&
      node.type !== "paragraph" &&
      node.type !== "text")
  ) {
    return node;
  }

  const keys = extractInlineLinkKeys(node.value);
  const existingMap = new Map(
    normalizeInlineLinks(node.inlineLinks).map((entry) => [entry.key, entry]),
  );

  const inlineLinks = keys.map((key) => {
    const existing = existingMap.get(key);
    if (existing) {
      return {
        key,
        label: existing.label || key,
        url: existing.url || "",
      };
    }

    return {
      key,
      label: key,
      url: "",
    };
  });

  const activeInlineLinkKey = String(node.activeInlineLinkKey || "").trim();
  const normalizedActiveInlineLinkKey = keys.includes(activeInlineLinkKey)
    ? activeInlineLinkKey
    : null;

  const normalizedStartIndex = normalizedActiveInlineLinkKey
    ? node.activeInlineLinkStartIndex
    : null;
  const normalizedEndIndex = normalizedActiveInlineLinkKey
    ? node.activeInlineLinkEndIndex
    : null;

  return {
    ...node,
    inlineLinks,
    activeInlineLinkKey: normalizedActiveInlineLinkKey,
    activeInlineLinkStartIndex: normalizedStartIndex,
    activeInlineLinkEndIndex: normalizedEndIndex,
  };
}

export function hydrateBuilderNodeState(node, options) {
  const {
    normalizeListItems,
    normalizeInlineLinks,
    syncInlineLinksForNode,
    hydrateBuilderNode,
    normalizeGridNode,
    legacyDefaultImageUrl,
    defaultImageUrl,
  } = options;

  if (!node || typeof node !== "object") {
    return node;
  }

  const hydrated = { ...node };

  if (hydrated.type === "section" && hydrated.builderType === "grid") {
    hydrated.type = "grid";
    delete hydrated.builderType;
  }

  if (hydrated.type === "section" && hydrated.builderType === "grid-column") {
    hydrated.type = "gridColumn";
    delete hydrated.builderType;
  }

  if (hydrated.type === "image") {
    const currentValue = String(hydrated.value || "").trim();
    if (!currentValue || currentValue === legacyDefaultImageUrl) {
      hydrated.value = defaultImageUrl;
    }
  }

  if (hydrated.type === "list") {
    if (hydrated.listType === "ol") {
      hydrated.listType = "ol-decimal";
    }
    hydrated.items = normalizeListItems(hydrated.items);
  }

  hydrated.visibility = normalizeVisibilityConfig(hydrated.visibility);

  if (
    hydrated.type === "heading" ||
    hydrated.type === "paragraph" ||
    hydrated.type === "text"
  ) {
    hydrated.inlineLinks = normalizeInlineLinks(hydrated.inlineLinks);
    return syncInlineLinksForNode(hydrated);
  }

  if (Array.isArray(hydrated.children) && hydrated.children.length > 0) {
    hydrated.children = hydrated.children.map((child) =>
      hydrateBuilderNode(child),
    );
  }

  if (hydrated.type === "grid") {
    return normalizeGridNode(hydrated);
  }

  return hydrated;
}

export function serializeNodeState(node, options) {
  const { serializeInlineLinks, serializeListItems, serializeNode } = options;

  const isGridNode = node.type === "grid";
  const isGridColumnNode = node.type === "gridColumn";
  const serialized = {
    type: isGridNode || isGridColumnNode ? "section" : node.type,
  };

  if (isGridNode) {
    serialized.builderType = "grid";
  }

  if (isGridColumnNode) {
    serialized.builderType = "grid-column";
  }

  if (node.value !== undefined) {
    serialized.value = node.value;
  }
  if (node.config !== undefined && node.config !== null) {
    serialized.config = { ...node.config };
  }

  if (node.href !== undefined) {
    serialized.href = node.href;
  }

  if (node.inlineLinks !== undefined) {
    serialized.inlineLinks = serializeInlineLinks(node.inlineLinks);
  }

  if (node.listType !== undefined) {
    serialized.listType = node.listType;
  }

  if (node.defaultChildListType !== undefined) {
    serialized.defaultChildListType = node.defaultChildListType;
  }

  if (node.items !== undefined) {
    serialized.items = serializeListItems(node.items);
  }

  if (node.level !== undefined) {
    serialized.level = node.level;
  }

  if (isGridColumnNode && node.label !== undefined) {
    serialized.label = node.label;
  }

  const visibility = normalizeVisibilityConfig(node.visibility);
  if (visibility) {
    serialized.visibility = visibility;
  }

  if (node.style && Object.keys(node.style).length > 0) {
    serialized.style = node.style;
  }

  if (node.type === "table") {
    // Table-level header config (applies to all header cells globally).
    if (node.headerConfig) {
      serialized.headerConfig = { ...node.headerConfig };
    }
    // Per-column cell configs for alignment, format type, truncation, etc.
    if (Array.isArray(node.columns) && node.columns.length > 0) {
      serialized.columns = node.columns.map((col) => ({
        cellConfig: col.cellConfig ? { ...col.cellConfig } : {},
        ...(col.width ? { width: col.width } : {}),
      }));
    }
  }

  if (node.children && node.children.length > 0) {
    serialized.children = node.children.map((child) => serializeNode(child));
  }

  return serialized;
}

export function normalizeListItemsState(items, normalizeListItems) {
  if (!Array.isArray(items)) {
    return [];
  }

  return items.map((item) => {
    if (item && typeof item === "object" && !Array.isArray(item)) {
      return {
        text: String(item.text ?? item.value ?? ""),
        children: normalizeListItems(item.children || []),
      };
    }

    return {
      text: String(item ?? ""),
      children: [],
    };
  });
}

export function cloneListItemsState(items, normalizeListItems) {
  return normalizeListItems(items);
}

export function serializeListItemsState(
  items,
  normalizeListItems,
  serializeListItems,
) {
  return normalizeListItems(items).map((item) => ({
    text: item.text,
    children: serializeListItems(item.children || []),
  }));
}

export function extractInlineLinkKeysState(value, placeholderRegex) {
  const source = String(value || "");
  const seen = new Set();
  const keys = [];
  let match;

  placeholderRegex.lastIndex = 0;
  while ((match = placeholderRegex.exec(source)) !== null) {
    const key = String(match[1] || "").trim();
    if (!key || seen.has(key)) {
      continue;
    }
    seen.add(key);
    keys.push(key);
  }

  return keys;
}

export function normalizeInlineLinksState(inlineLinks) {
  if (!Array.isArray(inlineLinks)) {
    return [];
  }

  return inlineLinks
    .map((entry) => {
      const key = String(entry?.key || "").trim();
      if (!key) {
        return null;
      }

      const label = String(entry?.label || "").trim();
      const url = String(entry?.url || "").trim();

      return {
        key,
        label: label || key,
        url,
      };
    })
    .filter(Boolean);
}

export function serializeInlineLinksState(inlineLinks, normalizeInlineLinks) {
  return normalizeInlineLinks(inlineLinks).map((entry) => ({
    key: entry.key,
    label: entry.label,
    url: entry.url,
  }));
}

export const nodeHandler = {
  createNodeDefinition,
  deepCloneDocNode,
  findNodeInSectionNode,
  buildSectionNodesForDisplay,
  refreshSelectedNodeState,
  handleNodeSelectState,
  handleNodeDeleteState,
  handleNodeUpdateState,
  syncInlineLinksForNodeState,
  hydrateBuilderNodeState,
  serializeNodeState,
  normalizeListItemsState,
  cloneListItemsState,
  serializeListItemsState,
  extractInlineLinkKeysState,
  normalizeInlineLinksState,
  serializeInlineLinksState,
};