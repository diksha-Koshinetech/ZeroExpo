const FORMAT_TYPE_DEFAULT_ALIGN = {
  text: "left",
  "number-currency": "right",
  number: "right",
  currency: "right",
  date: "center",
};

const DEFAULT_HEADER_CONFIG = {
  showHeader: true,
  repeatHeader: true,
  hAlign: "center",
  vAlign: "middle",
  fontWeight: "bold",
  bgColor: "",
  textColor: "",
};

const DEFAULT_CELL_CONFIG = {
  formatType: "text",
  hAlign: "auto",
  vAlign: "middle",
  fontWeight: "normal",
  truncation: false,
};

function buildDefaultColumnConfig() {
  return {};
}

function buildDefaultCellConfig() {
  return { ...DEFAULT_CELL_CONFIG };
}

function buildNewRow(nodeId, rowNum, cellCount) {
  return {
    id: `${nodeId}_row_${rowNum}`,
    type: "row",
    children: Array.from({ length: cellCount }, (_, i) => ({
      id: `${nodeId}_cell_${rowNum}_${i + 1}`,
      type: "cell",
      value: `Cell ${rowNum}-${i + 1}`,
      config: buildDefaultCellConfig(),
      style: {},
    })),
  };
}

function createInitialTableNode(baseNode) {
  const { id } = baseNode;
  return {
    ...baseNode,
    headerConfig: { ...DEFAULT_HEADER_CONFIG },
    columns: [buildDefaultColumnConfig(), buildDefaultColumnConfig()],
    children: [
      {
        id: `${id}_row_1`,
        type: "row",
        children: [
          { id: `${id}_cell_1_1`, type: "cell", value: "Header 1", style: {} },
          { id: `${id}_cell_1_2`, type: "cell", value: "Header 2", style: {} },
        ],
      },
    ],
  };
}

function updateTableNodeInSection(section, sectionId, nodeId, updater) {
  if (section.id !== sectionId) {
    return section;
  }

  return {
    ...section,
    children: section.children.map((node) => {
      if (node.id === nodeId && node.type === "table") {
        return updater(node);
      }
      return node;
    }),
  };
}

function addRow(documentNodes, { nodeId, sectionId }) {
  return documentNodes.map((section) =>
    updateTableNodeInSection(section, sectionId, nodeId, (node) => {
      const rowNum = node.children.length + 1;
      const cellCount = node.children[0]?.children?.length || 2;
      const newRow = buildNewRow(nodeId, rowNum, cellCount);

      return {
        ...node,
        children: [...node.children, newRow],
      };
    }),
  );
}

function deleteRow(documentNodes, { nodeId, rowId, sectionId }) {
  return documentNodes.map((section) =>
    updateTableNodeInSection(section, sectionId, nodeId, (node) => ({
      ...node,
      children: node.children.filter((row) => row.id !== rowId),
    })),
  );
}

function addColumn(documentNodes, { nodeId, sectionId }) {
  return documentNodes.map((section) =>
    updateTableNodeInSection(section, sectionId, nodeId, (node) => ({
      ...node,
      columns: [...(node.columns || []), buildDefaultColumnConfig()],
      children: node.children.map((row, rowIdx) => ({
        ...row,
        children: [
          ...row.children,
          {
            id: `${nodeId}_cell_${rowIdx + 1}_${row.children.length + 1}`,
            type: "cell",
            value:
              rowIdx === 0
                ? `Header ${row.children.length + 1}`
                : `Cell ${rowIdx + 1}-${row.children.length + 1}`,
            config: rowIdx === 0 ? undefined : buildDefaultCellConfig(),
            style: {},
          },
        ],
      })),
    })),
  );
}

function deleteColumn(documentNodes, { nodeId, colIndex, sectionId }) {
  return documentNodes.map((section) =>
    updateTableNodeInSection(section, sectionId, nodeId, (node) => ({
      ...node,
      columns: (node.columns || []).filter((_, idx) => idx !== colIndex),
      children: node.children.map((row) => ({
        ...row,
        children: row.children.filter((_, idx) => idx !== colIndex),
      })),
    })),
  );
}

function updateTableHeaderConfig(documentNodes, { nodeId, sectionId, headerConfig }) {
  const nodes = JSON.parse(JSON.stringify(documentNodes));
  for (const section of nodes) {
    if (section.id !== sectionId) continue;
    const tableNode = (section.children || []).find(
      (n) => n.id === nodeId && n.type === "table",
    );
    if (!tableNode) break;
    tableNode.headerConfig = { ...DEFAULT_HEADER_CONFIG, ...headerConfig };
    break;
  }
  return nodes;
}

function updateCellConfig(documentNodes, { nodeId, sectionId, cellId, config }) {
  const nodes = JSON.parse(JSON.stringify(documentNodes));
  for (const section of nodes) {
    if (section.id !== sectionId) continue;
    const tableNode = (section.children || []).find(
      (n) => n.id === nodeId && n.type === "table",
    );
    if (!tableNode) break;
    // Skip row 0 (header row) — headers are styled globally
    for (let rowIdx = 1; rowIdx < tableNode.children.length; rowIdx++) {
      const row = tableNode.children[rowIdx];
      const cell = (row.children || []).find((c) => c.id === cellId);
      if (cell) {
        cell.config = { ...DEFAULT_CELL_CONFIG, ...config };
        break;
      }
    }
    break;
  }
  return nodes;
}

function updateColumnConfig(documentNodes, { nodeId, sectionId, colIndex, cellConfig, width }) {
  const nodes = JSON.parse(JSON.stringify(documentNodes));

  for (const section of nodes) {
    if (section.id !== sectionId) continue;
    const tableNode = (section.children || []).find(
      (n) => n.id === nodeId && n.type === "table",
    );
    if (!tableNode) break;

    const columns = tableNode.columns || [];
    while (columns.length <= colIndex) {
      columns.push(buildDefaultColumnConfig());
    }
    const colObj = { ...(columns[colIndex] || {}), cellConfig };
    if (width) colObj.width = width;
    columns[colIndex] = colObj;
    tableNode.columns = columns;
    break;
  }

  return nodes;
}

export { FORMAT_TYPE_DEFAULT_ALIGN, DEFAULT_HEADER_CONFIG, DEFAULT_CELL_CONFIG };

export const tableHandler = {
  createInitialTableNode,
  addRow,
  deleteRow,
  addColumn,
  deleteColumn,
  updateColumnConfig,
  updateCellConfig,
  updateTableHeaderConfig,
  buildDefaultColumnConfig,
  buildDefaultCellConfig,
};