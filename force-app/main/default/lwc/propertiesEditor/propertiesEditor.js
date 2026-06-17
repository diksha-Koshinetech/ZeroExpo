import { LightningElement, api, track } from "lwc";
import getStyleByKey from "@salesforce/apex/DocIntentDefaultBaseStyles.getStyleByKey";

export default class PropertiesEditor extends LightningElement {
  @track _node;
  @api activeTab = "properties";
  @track mergeFieldSearchTerm = "";
  @track selectedMergeObject = "all";
  @track _mergeTokens = [];
  documentBaseDefaults = {};
  @track listBaseDefaults = {};
  @track imageBaseDefaults = {};
  @track linkBaseDefaults = {};

  @api
  get mergeTokens() {
    return this._mergeTokens;
  }

  set mergeTokens(value) {
    this._mergeTokens = Array.isArray(value) ? value : [];

    if (
      this.selectedMergeObject !== "all" &&
      !this.mergeObjectNames.includes(this.selectedMergeObject)
    ) {
      this.selectedMergeObject = "all";
      this.mergeFieldSearchTerm = "";
    }
  }

  @api
  get node() {
    return this._node;
  }

  set node(value) {
    this._node = value;
  }

  connectedCallback() {
    this.loadDocumentBaseDefaults();
  }

  renderedCallback() {
    // <input type="color"> doesn't update its swatch reactively in LWC;
    // imperatively sync the value after every render.
    // Skip the focused picker — overwriting .value mid-interaction would snap
    // the swatch back to the last-committed value while the user is still picking.
    const active = this.template.activeElement;
    const colorMap = {
      bgColor:   this.tableHeaderBgColorDisplay,
      textColor: this.tableHeaderTextColorDisplay,
    };
    this.template.querySelectorAll("input[data-colorpicker]").forEach((el) => {
      if (el === active) return;
      const val = colorMap[el.dataset.colorpicker];
      if (val !== undefined) el.value = val;
    });
  }

  async loadDocumentBaseDefaults() {
    try {
      const [documentBase, listUl, image, link] = await Promise.all([
        getStyleByKey({ key: "document.base" }),
        getStyleByKey({ key: "list.ul" }),
        getStyleByKey({ key: "image.base" }),
        getStyleByKey({ key: "link.base" }),
      ]);

      this.documentBaseDefaults = {
        fontFamily: documentBase?.["font-family"] || "",
        fontSize: documentBase?.["font-size"] || "",
        color: documentBase?.color || "",
      };

      this.listBaseDefaults = listUl || {};
      this.imageBaseDefaults = image || {};
      this.linkBaseDefaults = link || {};
    } catch (error) {
      console.error("Error loading base defaults:", error);
      this.documentBaseDefaults = {};
    }
  }

  get isHeading() {
    return this._node?.type === "heading";
  }

  get isParagraph() {
    return this._node?.type === "paragraph";
  }

  get isText() {
    return this._node?.type === "text";
  }

  get supportsInlineLinkPlaceholders() {
    return this.isHeading || this.isParagraph || this.isText;
  }

  get inlineLinkPlaceholders() {
    if (!this.supportsInlineLinkPlaceholders) {
      return [];
    }

    const links = Array.isArray(this._node?.inlineLinks)
      ? this._node.inlineLinks
      : [];

    return links
      .map((entry, index) => {
        const key = String(entry?.key || "").trim();
        if (!key) {
          return null;
        }

        const label = String(entry?.label || "").trim() || key;
        const url = String(entry?.url || "").trim();

        return {
          id: `${key}_${index}`,
          index,
          key,
          label,
          url,
          token: `[${key}]`,
        };
      })
      .filter(Boolean);
  }

  get hasInlineLinkPlaceholders() {
    return this.inlineLinkPlaceholders.length > 0;
  }

  get focusedInlineLinkPlaceholder() {
    if (!this.supportsInlineLinkPlaceholders) {
      return null;
    }

    const activeKey = String(this._node?.activeInlineLinkKey || "").trim();
    if (!activeKey) {
      return null;
    }

    return (
      this.inlineLinkPlaceholders.find((entry) => entry.key === activeKey) ||
      null
    );
  }

  get hasFocusedInlineLinkPlaceholder() {
    return !!this.focusedInlineLinkPlaceholder;
  }

  get isTable() {
    return this._node?.type === "table";
  }

  get isList() {
    return this._node?.type === "list";
  }

  get isImage() {
    return this._node?.type === "image";
  }

  get isLink() {
    return this._node?.type === "link";
  }

  get isSection() {
    return this._node?.type === "section";
  }

  get isGridColumn() {
    return this._node?.type === "gridColumn";
  }


  get isGrid() {
    return this._node?.type === "grid";
  }

  get isPropertiesTab() {
    return this.activeTab === "properties";
  }

  get isMergeFieldsTab() {
    return this.activeTab === "merge-fields";
  }

  get selectedNodeDisplayName() {
    const nodeType = String(this._node?.type || "").toLowerCase();
    if (nodeType === "heading") {
      return `Heading (${this._node?.level || "H1"})`;
    }
    if (nodeType === "tablecolumn") {
      return `Column ${(this._node.colIndex ?? 0) + 1}`;
    }
    if (!nodeType) {
      return "Selection";
    }
    return nodeType.charAt(0).toUpperCase() + nodeType.slice(1);
  }

  get normalizedMergeGroups() {
    const groupedObjects = new Map();

    (this._mergeTokens || []).forEach((tokenGroup) => {
      const objectName = String(tokenGroup?.objectName || "").trim();
      if (!objectName) {
        return;
      }

      if (!groupedObjects.has(objectName)) {
        groupedObjects.set(objectName, new Set());
      }

      const objectFields = groupedObjects.get(objectName);
      (Array.isArray(tokenGroup?.fields) ? tokenGroup.fields : []).forEach(
        (fieldName) => {
          const normalizedFieldName = String(fieldName || "").trim();
          if (normalizedFieldName) {
            objectFields.add(normalizedFieldName);
          }
        },
      );
    });

    return Array.from(groupedObjects.entries()).map(
      ([objectName, fieldSet]) => ({
        objectName,
        fields: Array.from(fieldSet).map((fieldName) => ({
          key: `${objectName}.${fieldName}`,
          label: fieldName,
          token: `{{${objectName}.${fieldName}}}`,
        })),
      }),
    );
  }

  get mergeObjectNames() {
    return this.normalizedMergeGroups.map((group) => group.objectName);
  }

  get mergeObjectOptions() {
    return [
      { label: "All", value: "all" },
      ...this.mergeObjectNames.map((objectName) => ({
        label: objectName,
        value: objectName,
      })),
    ];
  }

  get mergeFieldGroupsForDisplay() {
    const filteredByObject =
      this.selectedMergeObject === "all"
        ? this.normalizedMergeGroups
        : this.normalizedMergeGroups.filter(
            (group) => group.objectName === this.selectedMergeObject,
          );

    const searchTerm = this.mergeFieldSearchTerm.trim().toLowerCase();
    if (!searchTerm) {
      return filteredByObject;
    }

    return filteredByObject
      .map((group) => ({
        ...group,
        fields: group.fields.filter((field) => {
          const tokenText = String(field.token || "").toLowerCase();
          const fieldLabel = String(field.label || "").toLowerCase();
          return (
            fieldLabel.includes(searchTerm) || tokenText.includes(searchTerm)
          );
        }),
      }))
      .filter((group) => group.fields.length > 0);
  }

  get hasMergeObjects() {
    return this.mergeObjectNames.length > 0;
  }

  get hasMergeFieldsForDisplay() {
    return this.mergeFieldGroupsForDisplay.length > 0;
  }

  get mergeFieldsHintText() {
    if (!this.hasMergeObjects) {
      return "No data source objects found. Configure Data Sources for this template.";
    }

    if (this.mergeFieldSearchTerm.trim()) {
      return `Showing search results for "${this.mergeFieldSearchTerm.trim()}".`;
    }

    if (this.selectedMergeObject === "all") {
      return "Showing all objects from selected template data sources.";
    }

    return `Showing merge fields for ${this.selectedMergeObject}.`;
  }

  handleMergeFieldSearchInput(event) {
    this.mergeFieldSearchTerm =
      event?.detail?.value ?? event?.target?.value ?? "";
  }

  handleMergeObjectSelectChange(event) {
    const nextObject =
      event?.detail?.value || event?.target?.value || "all";
    this.selectedMergeObject = nextObject;
  }

  handleMergeFieldDragStart(event) {
    const token = event.currentTarget.dataset.token;
    if (!token) {
      return;
    }

    event.dataTransfer.effectAllowed = "copy";
    event.dataTransfer.setData("text/plain", token);

    this.dispatchEvent(
      new CustomEvent("mergefielddragstart", {
        detail: { token },
      }),
    );
  }

  handleMergeFieldDragEnd() {
    this.dispatchEvent(
      new CustomEvent("mergefielddragend", {
      }),
    );
  }

  handleInlineLinkLabelChange(event) {
    const index = parseInt(event.target.dataset.index, 10);
    if (!Number.isFinite(index)) {
      return;
    }

    const nextLabel = String(event.detail?.value ?? event.target.value ?? "").trim();
    this.emitInlineLinkUpdate(index, { label: nextLabel });
  }

  handleInlineLinkUrlChange(event) {
    const index = parseInt(event.target.dataset.index, 10);
    if (!Number.isFinite(index)) {
      return;
    }

    this.emitInlineLinkUpdate(index, {
      url: String(event.detail?.value ?? event.target.value ?? "").trim(),
    });
  }

  emitInlineLinkUpdate(index, patch) {
    if (!this.supportsInlineLinkPlaceholders) {
      return;
    }

    const inlineLinks = Array.isArray(this._node?.inlineLinks)
      ? this._node.inlineLinks
      : [];

    if (index < 0 || index >= inlineLinks.length) {
      return;
    }

    const updatedInlineLinks = inlineLinks.map((entry, currentIndex) => {
      const key = String(entry?.key || "").trim();
      const label = String(entry?.label || "").trim() || key;
      const url = String(entry?.url || "").trim();
      const normalized = { key, label, url };

      if (currentIndex !== index) {
        return normalized;
      }

      const nextLabel =
        Object.prototype.hasOwnProperty.call(patch, "label")
          ? String(patch.label || "").trim() || key
          : label;
      const nextUrl = Object.prototype.hasOwnProperty.call(patch, "url")
        ? String(patch.url || "").trim()
        : url;

      return {
        key,
        label: nextLabel,
        url: nextUrl,
      };
    });

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      inlineLinks: updatedInlineLinks,
    };

    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  emitInlineLinkRename(index, nextKeyRaw) {
    if (!this.supportsInlineLinkPlaceholders) {
      return;
    }

    const inlineLinks = Array.isArray(this._node?.inlineLinks)
      ? this._node.inlineLinks
      : [];

    if (index < 0 || index >= inlineLinks.length) {
      return;
    }

    const oldKey = String(inlineLinks[index]?.key || "").trim();
    const nextKey = String(nextKeyRaw || "").trim() || oldKey;
    if (!oldKey || !nextKey) {
      return;
    }

    const sourceValue = String(this._node?.value || "");
    const updatedValue = sourceValue.split(`[${oldKey}]`).join(`[${nextKey}]`);

    const updatedInlineLinks = inlineLinks.map((entry, currentIndex) => {
      if (currentIndex !== index) {
        return {
          key: String(entry?.key || "").trim(),
          label: String(entry?.label || entry?.key || "").trim(),
          url: String(entry?.url || "").trim(),
        };
      }

      return {
        key: nextKey,
        label: nextKey,
        url: String(entry?.url || "").trim(),
      };
    });

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      value: updatedValue,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      inlineLinks: updatedInlineLinks,
      activeInlineLinkKey: nextKey,
    };

    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  get nodeId() {
    return this._node?.id || "";
  }

  get label() {
    return this._node?.label || "";
  }

  // Style getters - read directly from node.style
  get fontFamily() {
    return this._node?.style?.["font-family"] || this.documentBaseDefaults?.fontFamily || "";
  }

  get fontSize() {
    if (this._node?.style?.["font-size"]) {
      return this._node.style["font-size"];
    }
    if (this.isHeading) {
      const levelSizes = {
        H1: "21px",
        H2: "17px",
        H3: "16px",
        H4: "16px",
        H5: "15px",
        H6: "13px",
      };
      return levelSizes[this._node?.level || "H1"] || "21px";
    }
    return this.documentBaseDefaults?.fontSize || "";
  }

  get lineHeight() {
    return this._node?.style?.["line-height"] || "";
  }

  get fontWeight() {
    if (this._node?.style?.["font-weight"]) {
      return this._node.style["font-weight"];
    }
    if (this.isHeading) {
      return "bold";
    }
    return "";
  }

  get color() {
    if (this._node?.style?.color) return this._node.style.color;
    if (this.isLink) return this.linkBaseDefaults?.color || "";
    return this.documentBaseDefaults?.color || "";
  }

  get backgroundColor() {
    return this._node?.style?.["background-color"] || "";
  }

  get textAlign() {
    return this._node?.style?.["text-align"] || "";
  }

  get padding() {
    if (this._node?.style?.padding) return this._node.style.padding;
    if (this.isList) {
      return this._node?.style?.["padding-left"]
        || this.listBaseDefaults?.["padding-left"]
        || "";
    }
    return "";
  }

  get margin() {
    if (this._node?.style?.margin) return this._node.style.margin;
    return "";
  }

  get border() {
    if (this._node?.style?.border) return this._node.style.border;
    if (this.isImage) return this.imageBaseDefaults?.border || "";
    return "";
  }

  get width() {
    if (this._node?.style?.width) return this._node.style.width;
    if (this.isImage) return this.imageBaseDefaults?.width || "";
    return "";
  }

  get height() {
    return this._node?.style?.height || "";
  }

  get gap() {
    return this._node?.style?.gap || "";
  }

  // Table header config getters (apply to all header cells)
  get tableHeaderShowHeader()   { return this._node?.headerConfig?.showHeader   !== false; }
  get tableHeaderRepeatHeader() { return this._node?.headerConfig?.repeatHeader !== false; }
  get tableHeaderHAlign()       { return this._node?.headerConfig?.hAlign       || "center"; }
  get tableHeaderVAlign()       { return this._node?.headerConfig?.vAlign       || "middle"; }
  get tableHeaderFontWeight()   { return this._node?.headerConfig?.fontWeight   || "bold"; }
  get tableHeaderBgColor()      { return this._node?.headerConfig?.bgColor      ?? ""; }
  get tableHeaderTextColor()    { return this._node?.headerConfig?.textColor    ?? ""; }
  // color input requires a valid #RRGGBB value — fall back to sensible defaults when not set
  get tableHeaderBgColorDisplay()   { return this.tableHeaderBgColor   || "#ffffff"; }
  get tableHeaderTextColorDisplay() { return this.tableHeaderTextColor || "#000000"; }

  get tableHAlignOptions() {
    return [
      { label: "Left",   value: "left"   },
      { label: "Center", value: "center" },
      { label: "Right",  value: "right"  },
    ];
  }

  get tableVAlignOptions() {
    return [
      { label: "Top",    value: "top"    },
      { label: "Middle", value: "middle" },
      { label: "Bottom", value: "bottom" },
    ];
  }

  get tableHeaderFontWeightOptions() {
    return [
      { label: "Normal", value: "normal" },
      { label: "Bold",   value: "bold"   },
    ];
  }

  get isBold() {
    return this._node?.style?.bold || false;
  }

  get isItalic() {
    if (this._node?.style?.italic !== undefined) {
      return this._node.style.italic || false;
    }
    if (this.isHeading && this._node?.level === "H3") {
      return true;
    }
    return false;
  }

  get isUnderline() {
    return this._node?.style?.underline || false;
  }

  get isStrike() {
    return this._node?.style?.strike || false;
  }

  get hasActiveInlineTextSelection() {
    return this.getActiveInlineTextSelection() !== null;
  }

  // Options for dropdowns
  get headingLevelOptions() {
    return [
      { label: "H1", value: "H1" },
      { label: "H2", value: "H2" },
      { label: "H3", value: "H3" },
      { label: "H4", value: "H4" },
      { label: "H5", value: "H5" },
      { label: "H6", value: "H6" },
    ];
  }

  get columnWidthOptions() {
    const options = [{ label: "Auto (equal share)", value: "auto" }];
    for (let n = 1; n <= 12; n++) {
      options.push({
        label: `${n}/12`,
        value: `${n}/12`,
      });
    }
    return options;
  }

  get columnWidth() {
    return this._node?.style?.["width-preset"] || "auto";
  }

  get fontFamilyOptions() {
    return [
      { label: "Default", value: "" },
      { label: "Arial Unicode MS", value: "Arial Unicode MS" },
      { label: "Helvetica (sans-serif)", value: "sans-serif" },
      { label: "Times (serif)", value: "serif" },
      { label: "Courier (monospace)", value: "monospace" },
    ];
  }

  get fontWeightOptions() {
    return [
      { label: "Normal", value: "" },
      { label: "Bold", value: "bold" },
      { label: "100", value: "100" },
      { label: "200", value: "200" },
      { label: "300", value: "300" },
      { label: "400", value: "400" },
      { label: "500", value: "500" },
      { label: "600", value: "600" },
      { label: "700", value: "700" },
      { label: "800", value: "800" },
      { label: "900", value: "900" },
    ];
  }

  get textAlignOptions() {
    return [
      { label: "Default", value: "" },
      { label: "Left", value: "left" },
      { label: "Center", value: "center" },
      { label: "Right", value: "right" },
      { label: "Justify", value: "justify" },
    ];
  }

  get boldButtonVariant() {
    return this.isBold ? "default" : "secondary";
  }

  get italicButtonVariant() {
    return this.isItalic ? "default" : "secondary";
  }

  get underlineButtonVariant() {
    return this.isUnderline ? "default" : "secondary";
  }

  get strikeButtonVariant() {
    return this.isStrike ? "default" : "secondary";
  }

  handleLabelChange(event) {
    const value = event.detail?.value ?? event.target?.value ?? '';
    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      label: value,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
    };
    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  handleTableHeaderShowHeaderToggle() {
    const current = { showHeader: true, repeatHeader: true, hAlign: "center", vAlign: "middle", fontWeight: "bold", bgColor: "", textColor: "", ...(this._node?.headerConfig || {}) };
    const next = { ...current, showHeader: !current.showHeader };
    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      headerConfig: next,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      columns: this._node.columns ? [...this._node.columns] : [],
    };
    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  handleTableHeaderRepeatHeaderToggle() {
    const current = { showHeader: true, repeatHeader: true, hAlign: "center", vAlign: "middle", fontWeight: "bold", bgColor: "", textColor: "", ...(this._node?.headerConfig || {}) };
    const next = { ...current, repeatHeader: !current.repeatHeader };
    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      headerConfig: next,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      columns: this._node.columns ? [...this._node.columns] : [],
    };
    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  handleTableHeaderConfigChange(event) {
    const key   = event.target.dataset.key;
    const value = event.detail?.value ?? event.target.value;
    const current = { showHeader: true, repeatHeader: true, hAlign: "center", vAlign: "middle", fontWeight: "bold", bgColor: "", textColor: "", ...(this._node?.headerConfig || {}) };
    const next = { ...current, [key]: value };
    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      headerConfig: next,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      columns: this._node.columns ? [...this._node.columns] : [],
    };
    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  handleClearTableHeaderBgColor() {
    const current = { showHeader: true, repeatHeader: true, hAlign: "center", vAlign: "middle", fontWeight: "bold", bgColor: "", textColor: "", ...(this._node?.headerConfig || {}) };
    const next = { ...current, bgColor: "" };
    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      headerConfig: next,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      columns: this._node.columns ? [...this._node.columns] : [],
    };
    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  handleClearTableHeaderTextColor() {
    const current = { showHeader: true, repeatHeader: true, hAlign: "center", vAlign: "middle", fontWeight: "bold", bgColor: "", textColor: "", ...(this._node?.headerConfig || {}) };
    const next = { ...current, textColor: "" };
    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      headerConfig: next,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      columns: this._node.columns ? [...this._node.columns] : [],
    };
    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  handleColumnWidthChange(event) {
    const preset = event.detail?.value || event.target.value || "auto";
    const updatedStyle = { ...(this._node.style || {}) };

    if (preset === "auto") {
      delete updatedStyle.width;
      delete updatedStyle["width-preset"];
    } else {
      const parts = preset.split("/");
      const numerator = parseInt(parts[0], 10);
      const denominator = parseInt(parts[1], 10);
      if (
        Number.isFinite(numerator) &&
        Number.isFinite(denominator) &&
        denominator > 0
      ) {
        const pct = (numerator / denominator) * 100;
        const rounded = Math.round(pct * 1000) / 1000;
        const pctStr = `${rounded
          .toFixed(3)
          .replace(/\.0+$/, "")
          .replace(/(\.d*?)0+$/, "$1")}%`;
        updatedStyle.width = pctStr;
        updatedStyle["width-preset"] = preset;
      }
    }

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      label: this._node.label,
      style: updatedStyle,
      children: this._node.children ? [...this._node.children] : [],
    };

    this.applyOptionalNodeProps(updatedNode);

    this.emitUpdate(updatedNode);
  }

  handleLevelChange(event) {
    const value = event.detail?.value || event.target.value;

    const levelSizes = {
      H1: "21px",
      H2: "17px",
      H3: "16px",
      H4: "16px",
      H5: "15px",
      H6: "13px",
    };

    const updatedStyle = { ...(this._node.style || {}) };
    const currentSize = updatedStyle["font-size"];
    const oldLevelDefault = levelSizes[this._node?.level || "H1"];

    // Auto-update font-size only if the user hasn't manually overridden it
    // (i.e. the current size still matches the old level's default, or is unset)
    if (!currentSize || currentSize === oldLevelDefault) {
      updatedStyle["font-size"] = levelSizes[value] || "21px";
    }

    // Auto-update italic only if the user hasn't manually overridden it
    const oldLevel = this._node?.level || "H1";
    const oldItalicDefault = oldLevel === "H3";
    const newItalicDefault = value === "H3";
    const hasExplicitItalic = updatedStyle.italic !== undefined;
    if (!hasExplicitItalic || updatedStyle.italic === oldItalicDefault) {
      if (newItalicDefault) {
        updatedStyle.italic = true;
      } else {
        delete updatedStyle.italic;
      }
    }

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      level: value,
      style: updatedStyle,
      children: this._node.children ? [...this._node.children] : [],
    };

    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
  }

  handleStyleChange(event) {
    const key = event.detail?.name || event.detail?.dataKey || event.target?.dataset?.key;
    const rawValue = event.detail?.value ?? event.target?.value ?? '';
    const value = this.normalizeStyleValue(key, rawValue);

    const updatedStyle = {
      ...this._node.style,
    };

    if (value) {
      updatedStyle[key] = value;
    } else {
      delete updatedStyle[key];
    }

    // Create completely new node object without spread operator
    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      style: updatedStyle,
      children: this._node.children ? [...this._node.children] : [],
    };

    this.applyOptionalNodeProps(updatedNode);

    this.emitUpdate(updatedNode);
  }

  normalizeStyleValue(key, value) {
    const normalizedKey = String(key || "").trim().toLowerCase();
    const textValue = String(value || "").trim();

    if (!textValue) {
      return "";
    }

    const dimensionKeys = new Set([
      "width",
      "height",
      "max-width",
      "max-height",
      "min-width",
      "min-height",
      "gap",
    ]);

    if (dimensionKeys.has(normalizedKey) && /^\d+(\.\d+)?$/.test(textValue)) {
      return `${textValue}px`;
    }

    return textValue;
  }

  handleToggleBold() {
    if (this.applyInlineFormattingToSelection("**")) {
      return;
    }

    const updatedStyle = {
      ...this._node.style,
      bold: !this.isBold,
    };

    if (!updatedStyle.bold) {
      delete updatedStyle.bold;
    }

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      style: updatedStyle,
      children: this._node.children ? [...this._node.children] : [],
    };

    this.applyOptionalNodeProps(updatedNode);

    this.emitUpdate(updatedNode);
  }

  handleToggleItalic() {
    if (this.applyInlineFormattingToSelection("*")) {
      return;
    }

    const turningOff = this.isItalic;
    const updatedStyle = {
      ...this._node.style,
      italic: !this.isItalic,
    };

    // For nodes with a default italic (H3), keep italic: false explicitly so the
    // user's intent to turn it off isn't erased by the default getter.
    const hasDefaultItalic = this.isHeading && this._node?.level === "H3";
    if (!updatedStyle.italic && !hasDefaultItalic) {
      delete updatedStyle.italic;
      // H3 defaults to italic in headingComputedStyle. Without an explicit
      // font-style override, deleting the italic flag causes the renderer to
      // reapply italic and the user can never turn it off.
      if (turningOff && this.isHeading && this._node?.level === "H3") {
        updatedStyle["font-style"] = "normal";
      }
    }

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      style: updatedStyle,
      children: this._node.children ? [...this._node.children] : [],
    };

    this.applyOptionalNodeProps(updatedNode);

    this.emitUpdate(updatedNode);
  }

  handleToggleUnderline() {
    if (this.applyInlineFormattingToSelection("++")) {
      return;
    }

    const updatedStyle = {
      ...this._node.style,
      underline: !this.isUnderline,
    };

    if (!updatedStyle.underline) {
      delete updatedStyle.underline;
    }

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      style: updatedStyle,
      children: this._node.children ? [...this._node.children] : [],
    };

    this.applyOptionalNodeProps(updatedNode);

    this.emitUpdate(updatedNode);
  }

  handleToggleStrike() {
    if (this.applyInlineFormattingToSelection("~~")) {
      return;
    }

    const updatedStyle = {
      ...this._node.style,
      strike: !this.isStrike,
    };

    if (!updatedStyle.strike) {
      delete updatedStyle.strike;
    }

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      style: updatedStyle,
      children: this._node.children ? [...this._node.children] : [],
    };

    this.applyOptionalNodeProps(updatedNode);

    this.emitUpdate(updatedNode);
  }

  getActiveInlineTextSelection() {
    if (!this.supportsInlineLinkPlaceholders) {
      return null;
    }

    const source = String(this._node?.value || "");
    const startIndex = this._node?.activeTextSelectionStartIndex;
    const endIndex = this._node?.activeTextSelectionEndIndex;

    if (
      !Number.isInteger(startIndex) ||
      !Number.isInteger(endIndex) ||
      endIndex <= startIndex ||
      startIndex < 0 ||
      endIndex > source.length
    ) {
      return null;
    }

    return { source, startIndex, endIndex };
  }

  applyInlineFormattingToSelection(marker) {
    const selection = this.getActiveInlineTextSelection();
    if (!selection) {
      return false;
    }

    const { source, startIndex, endIndex } = selection;
    const markerLength = marker.length;
    const selectedText = source.slice(startIndex, endIndex);
    const hasLeading =
      startIndex >= markerLength &&
      source.slice(startIndex - markerLength, startIndex) === marker;
    const hasTrailing =
      endIndex + markerLength <= source.length &&
      source.slice(endIndex, endIndex + markerLength) === marker;

    let nextValue;
    let nextStartIndex;
    let nextEndIndex;

    if (hasLeading && hasTrailing) {
      nextValue =
        source.slice(0, startIndex - markerLength) +
        selectedText +
        source.slice(endIndex + markerLength);
      nextStartIndex = startIndex - markerLength;
      nextEndIndex = endIndex - markerLength;
    } else {
      nextValue =
        source.slice(0, startIndex) +
        marker +
        selectedText +
        marker +
        source.slice(endIndex);
      nextStartIndex = startIndex + markerLength;
      nextEndIndex = endIndex + markerLength;
    }

    const updatedNode = {
      id: this._node.id,
      type: this._node.type,
      value: nextValue,
      style: this._node.style ? { ...this._node.style } : {},
      children: this._node.children ? [...this._node.children] : [],
      activeTextSelectionStartIndex: nextStartIndex,
      activeTextSelectionEndIndex: nextEndIndex,
    };

    this.applyOptionalNodeProps(updatedNode);
    this.emitUpdate(updatedNode);
    return true;
  }

  emitUpdate(updatedNode) {
    this.dispatchEvent(
      new CustomEvent("update", {
        detail: updatedNode,
      }),
    );
  }

  applyOptionalNodeProps(updatedNode) {
    if (
      updatedNode.headerConfig === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "headerConfig")
    ) {
      updatedNode.headerConfig = this._node.headerConfig
        ? { ...this._node.headerConfig }
        : null;
    }
    if (
      updatedNode.columns === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "columns")
    ) {
      updatedNode.columns = Array.isArray(this._node.columns)
        ? [...this._node.columns]
        : [];
    }
    if (
      updatedNode.value === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "value")
    ) {
      updatedNode.value = this._node.value;
    }
    if (
      updatedNode.level === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "level")
    ) {
      updatedNode.level = this._node.level;
    }
    if (
      updatedNode.label === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "label")
    ) {
      updatedNode.label = this._node.label;
    }
    if (
      updatedNode.href === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "href")
    ) {
      updatedNode.href = this._node.href;
    }
    if (
      updatedNode.listType === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "listType")
    ) {
      updatedNode.listType = this._node.listType;
    }
    if (
      updatedNode.defaultChildListType === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "defaultChildListType")
    ) {
      updatedNode.defaultChildListType = this._node.defaultChildListType;
    }
    if (
      updatedNode.items === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "items")
    ) {
      updatedNode.items = Array.isArray(this._node.items)
        ? this._node.items.map((item) => ({ ...item }))
        : [];
    }
    if (
      updatedNode.inlineLinks === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "inlineLinks")
    ) {
      updatedNode.inlineLinks = Array.isArray(this._node.inlineLinks)
        ? this._node.inlineLinks.map((entry) => ({ ...entry }))
        : [];
    }
    if (
      updatedNode.activeInlineLinkKey === undefined &&
      Object.prototype.hasOwnProperty.call(this._node, "activeInlineLinkKey")
    ) {
      updatedNode.activeInlineLinkKey = this._node.activeInlineLinkKey;
    }
    if (
      updatedNode.activeTextSelectionStartIndex === undefined &&
      Object.prototype.hasOwnProperty.call(
        this._node,
        "activeTextSelectionStartIndex",
      )
    ) {
      updatedNode.activeTextSelectionStartIndex =
        this._node.activeTextSelectionStartIndex;
    }
    if (
      updatedNode.activeTextSelectionEndIndex === undefined &&
      Object.prototype.hasOwnProperty.call(
        this._node,
        "activeTextSelectionEndIndex",
      )
    ) {
      updatedNode.activeTextSelectionEndIndex =
        this._node.activeTextSelectionEndIndex;
    }
  }
}