export const dnd = {
  setMergeTokenDragFlag(isDragging) {
    if (!(document?.documentElement instanceof HTMLElement)) {
      return;
    }

    document.documentElement.dataset.mergeTokenDragging = isDragging
      ? "true"
      : "false";
  },

  handleDragStart(ctx, event) {
    ctx.draggedType = event.target.dataset.type;
    ctx.draggedMergeFieldToken = null;
    event.dataTransfer.effectAllowed = "copy";
    event.dataTransfer.setData("text/plain", ctx.draggedType || "");
  },

  handleMergeFieldDragStart(ctx, event) {
    const token = event.detail?.token;
    if (!token) {
      return;
    }

    ctx.draggedType = "merge-field-token";
    ctx.draggedMergeFieldToken = token;
    dnd.setMergeTokenDragFlag(true);
  },

  handleMergeFieldDragEnd(ctx) {
    ctx.draggedType = null;
    ctx.draggedMergeFieldToken = null;
    dnd.setMergeTokenDragFlag(false);
  },

  buildDraggedNode(ctx) {
    if (!ctx.draggedType || ctx.draggedType === "section") {
      return null;
    }

    if (ctx.draggedType === "merge-field-token") {
      if (!ctx.draggedMergeFieldToken) {
        return null;
      }

      const mergeTextNode = ctx.createNode("text");
      mergeTextNode.value = ctx.draggedMergeFieldToken;
      return mergeTextNode;
    }

    return ctx.createNode(ctx.draggedType);
  },

  resetDraggedPayload(ctx) {
    ctx.draggedType = null;
    ctx.draggedMergeFieldToken = null;
    dnd.setMergeTokenDragFlag(false);
  },

  handleDragEnter(_ctx, event) {
    if (event.target.classList.contains("drop-zone")) {
      event.target.classList.add("drag-over");
    }
  },

  handleDragLeave(_ctx, event) {
    if (event.target.classList.contains("drop-zone")) {
      event.target.classList.remove("drag-over");
    }
  },

  handleDragOver(_ctx, event) {
    event.preventDefault();
    event.dataTransfer.dropEffect = "copy";
  },

  handleDropBetween(ctx, event) {
    event.preventDefault();
    event.stopPropagation();

    if (event.target.classList.contains("drop-zone")) {
      event.target.classList.remove("drag-over");
    }

    const sectionId = event.currentTarget.dataset.sectionId;
    const dropIndex = parseInt(event.currentTarget.dataset.dropIndex, 10);

    if (ctx.draggedType && ctx.draggedType !== "section") {
      const newNode = dnd.buildDraggedNode(ctx);
      if (!newNode) {
        return;
      }

      ctx.documentNodes = ctx.documentNodes.map((section) => {
        if (section.id === sectionId) {
          const newChildren = [...(section.children || [])];
          newChildren.splice(dropIndex, 0, newNode);
          return { ...section, children: newChildren };
        }
        return section;
      });

      dnd.resetDraggedPayload(ctx);
      ctx.saveToStorage();
    }
  },

  handleSectionDrop(ctx, event) {
    event.preventDefault();
    event.stopPropagation();

    if (!ctx.draggedType || ctx.draggedType === "section") {
      return;
    }

    const sectionId = event.currentTarget.dataset.sectionId;
    const newNode = dnd.buildDraggedNode(ctx);
    if (!newNode) {
      return;
    }

    ctx.documentNodes = ctx.documentNodes.map((section) => {
      if (section.id === sectionId) {
        return {
          ...section,
          children: [...(section.children || []), newNode],
        };
      }
      return section;
    });

    dnd.resetDraggedPayload(ctx);
    ctx.saveToStorage();
  },

  handleDrop(ctx, event) {
    event.preventDefault();

    if (!ctx.draggedType) {
      return;
    }

    const sectionId =
      event.target.closest("[data-section-id]")?.dataset.sectionId;

    if (ctx.draggedType === "section") {
      const newSection = ctx.createNode("section");
      newSection.label = `Section ${ctx.documentNodes.length + 1}`;
      ctx.documentNodes = [...ctx.documentNodes, newSection];
      ctx.selectedSection = newSection;
      ctx.saveToStorage();
    } else if (sectionId) {
      const newNode = dnd.buildDraggedNode(ctx);
      if (!newNode) {
        return;
      }
      ctx.documentNodes = ctx.documentNodes.map((section) => {
        if (section.id === sectionId) {
          return {
            ...section,
            children: [...(section.children || []), newNode],
          };
        }
        return section;
      });
      ctx.saveToStorage();
    }

    dnd.resetDraggedPayload(ctx);
  },
};