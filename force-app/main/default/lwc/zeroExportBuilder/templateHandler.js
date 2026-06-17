import { templateService, templateVersionService } from "c/dataService";
import { withVersionDropdownClasses } from "c/builderUiStateUtils";
/**
 * Template Handler
 *
 * Manages all template CRUD operations:
 * - saveTemplate           – create / update / clone a version
 * - deleteVersion          – delete a single version
 * - deleteTemplate         – delete an entire template
 * - duplicateTemplate      – clone content from one template to a new key
 * - loadVersionsForModal   – fetch versions to populate the versions modal
 *
 * Design rules (separation-of-concerns):
 *  • All Apex calls go through c/dataService (templateService / templateVersionService).
 *  • No DOM access — callers pass callbacks for side-effects (refreshTemplatesFromServer,
 *    hydrateBuilderNodes, serializeNode, normalizeDataSource).
 *  • Returns plain result objects so the caller (docIntentBuilder) can apply
 *    reactive-property mutations in its own scope.
 */

export const templateHandler = {
  /**
   * Save a template version.
   *
   * @param {Object} params
   * @param {string}   params.name
   * @param {string}   params.templateKey
   * @param {string}   params.description
   * @param {string}   params.versionOption        "clone" | "update"
   * @param {boolean}  params.activateAfterSave
   * @param {string}   params.selectedPrimaryObject
   * @param {Object}   params.schema                { nodes: [] }
   * @param {Object}   params.dataSource
   * @param {string}   params.selectedVersionId
   * @param {Object}   params.currentTemplate       current template meta (optional)
   * @param {Function} params.refreshTemplatesFromServer  async (patch?) => templates[]
   *
   * @returns {Promise<Object>}  result object; throws on validation or Apex failure
   */
  async saveTemplate({
    name,
    templateKey,
    category,
    description,
    recordScope = "Single",
    versionOption = "update",
    activateAfterSave = false,
    selectedPrimaryObject = "",
    schema,
    dataSource,
    selectedVersionId = null,
    currentTemplate = null,
    refreshTemplatesFromServer,
  }) {
    if (!templateKey) {
      throw new Error("Template key is required");
    }

    const resolvedTemplateType =
      dataSource?.primaryObject ||
      currentTemplate?.templateType ||
      selectedPrimaryObject ||
      "";

    const conditions =
      Array.isArray(schema?.conditions) && schema.conditions.length > 0
        ? schema.conditions
        : [];

    const bodyToSave = {
      nodes: schema?.nodes || [],
      dataSource,
      ...(schema?.pageSetup ? { pageSetup: schema.pageSetup } : {}),
    };
    if (conditions.length > 0) {
      bodyToSave.conditions = conditions;
    }

    const htmlContent = JSON.stringify(bodyToSave);

    const savePayload = {
      templateKey,
      label: name || templateKey,
      templateType: resolvedTemplateType,
      category: category || currentTemplate?.category || "Others",
      description: description || "",
      recordScope: recordScope || "Single",
      htmlContent,
    };

    let savedVersionId = null;

    try {
      if (versionOption === "clone") {
        savedVersionId = await templateService.cloneTemplateVersion({
          ...savePayload,
          activateAfterClone: activateAfterSave,
        });
      } else if (selectedVersionId) {
        savedVersionId = await templateService.updateTemplateVersion({
          ...savePayload,
          targetVersionId: selectedVersionId,
          activateAfterUpdate: activateAfterSave,
        });
      } else {
        savedVersionId = await templateService.createTemplateVersion({
          ...savePayload,
          activateAfterCreate: activateAfterSave,
        });
      }
    } catch (error) {
      console.error("Error saving template:", error);
      throw error;
    }

    const savedTemplateData = {
      name: name || templateKey,
      category: savePayload.category,
      description: description || "",
      recordScope: savePayload.recordScope || "Single",
      templateType: resolvedTemplateType,
      dataSource,
      nodes: schema?.nodes || [],
      _loaded: true,
    };

    // Optimistic patch so UI list updates instantly
    const refreshedTemplates = await refreshTemplatesFromServer(
      currentTemplate?.id
        ? {
            id: currentTemplate.id,
            data: savedTemplateData,
          }
        : null,
    );

    let selectedTemplateMeta = null;
    if (currentTemplate?.templateRecordId) {
      selectedTemplateMeta = (refreshedTemplates || []).find(
        (t) => t.templateRecordId === currentTemplate.templateRecordId,
      );
    }
    if (!selectedTemplateMeta) {
      selectedTemplateMeta = (refreshedTemplates || []).find(
        (t) =>
          t.templateKey === templateKey && t.category === savePayload.category,
      );
    }

    const requestedSelectedVersionId = savedVersionId || selectedVersionId;

    let refreshedVersionState = null;
    if (selectedTemplateMeta?.templateRecordId) {
      refreshedVersionState =
        await templateVersionService.fetchTemplateVersionsStateSafe({
          templateRecordId: selectedTemplateMeta.templateRecordId,
          selectedVersionId: requestedSelectedVersionId,
        });
    }

    const activeVersionId = (
      refreshedVersionState?.templateVersions || []
    ).find((v) => v.isActive)?.versionId;

    const versionIdToSelect = activateAfterSave
      ? activeVersionId || savedVersionId || selectedVersionId
      : savedVersionId || selectedVersionId;

    return {
      savedVersionId,
      savedTemplateData,
      refreshedTemplates,
      selectedTemplateMeta,
      refreshedVersionState,
      activeVersionId,
      versionIdToSelect,
    };
  },

  /**
   * Delete a single template version.
   *
   * @param {Object} params
   * @param {string}   params.versionId
   * @param {string}   params.currentTemplateRecordId   record ID of the affected template
   * @param {string}   params.selectedVersionId          currently loaded version
   * @param {Function} params.refreshTemplatesFromServer
   *
   * @returns {Promise<{success: boolean, refreshedVersionState: Object|null}>}
   */
  async deleteVersion({
    versionId,
    currentTemplateRecordId,
    selectedVersionId,
    refreshTemplatesFromServer,
  }) {
    await templateVersionService.deleteTemplateVersion({ versionId });

    let refreshedVersionState = null;
    if (currentTemplateRecordId) {
      refreshedVersionState =
        await templateVersionService.fetchTemplateVersionsStateSafe({
          templateRecordId: currentTemplateRecordId,
          selectedVersionId,
        });
    }

    await refreshTemplatesFromServer();

    return { success: true, refreshedVersionState };
  },

  // Delete template

  /**
   * Delete an entire template.
   *
   * @param {Object} params
   * @param {string}   params.templateKey
   * @param {Function} params.refreshTemplatesFromServer
   *
   * @returns {Promise<boolean>} true = deleted, false = error
   */
  async deleteTemplate({ templateId, refreshTemplatesFromServer }) {
    await templateService.deleteTemplateById({ templateId });

    await refreshTemplatesFromServer();
    return true;
  },

  /**
   * Duplicate a template version into a new template key.
   *
   * @param {Object} params
   * @param {string}   params.templateId              source template id
   * @param {string}   params.versionId               specific version to copy (optional)
   * @param {string}   params.newKey                  target template key
   * @param {Array}    params.allTemplates             current templates array
   * @param {Function} params.normalizeDataSource      (raw) => normalizedDataSource
   * @param {Function} params.hydrateBuilderNodes      (nodes) => hydratedNodes
   * @param {Function} params.serializeNode            (node) => serializedNode
   * @param {Function} params.refreshTemplatesFromServer
   *
   * @returns {Promise<{duplicateKey: string, duplicatedTemplateName: string}|null>}
   */
  async duplicateTemplate({
    templateId,
    versionId,
    newKey,
    allTemplates,
    normalizeDataSource,
    hydrateBuilderNodes,
    serializeNode,
    refreshTemplatesFromServer,
  }) {
    const template = (allTemplates || []).find((t) => t.id === templateId);

    if (!template || !newKey) {
      return null;
    }

    let nodes = [];
    let dataSource = normalizeDataSource(template.dataSource);
    let clonedPageSetup = null;

    try {
      let body;
      if (versionId) {
        body = await templateVersionService.fetchTemplateVersionBody({
          versionId,
        });
      } else if (template.hasActiveContent) {
        body = await templateService.getActiveTemplateBodyById({
          templateId: template.templateRecordId,
        });
      }
      if (body) {
        const parsed = JSON.parse(body);
        nodes = hydrateBuilderNodes(parsed.nodes || []);
        dataSource = normalizeDataSource(parsed.dataSource);
        if (parsed.pageSetup) {
          clonedPageSetup = parsed.pageSetup;
        }
      }
    } catch (loadError) {
      // Fallback: duplicate an empty scaffold if content cannot be loaded
      console.warn("Could not load template body for duplication:", loadError);
    }

    const htmlContent = JSON.stringify({
      nodes: nodes.map((node) => serializeNode(node)),
      dataSource,
      ...(clonedPageSetup ? { pageSetup: clonedPageSetup } : {}),
    });

    try {
      await templateService.cloneTemplateVersion({
        templateKey: newKey,
        label: `${template.name} (Copy)`,
        templateType: template.templateType || template.primaryObject || "",
        category: template.category || "Others",
        description: `${template.description || ""} (Copy)`,
        htmlContent,
        activateAfterClone: true,
      });
    } catch (error) {
      console.error("Error duplicating template:", error);
      throw error;
    }

    await refreshTemplatesFromServer();

    return {
      duplicateKey: newKey,
      duplicatedTemplateName: `${template.name} (Copy)`,
    };
  },

  /**
   * Fetch the versions list for a template record.
   *
   * @param {string} templateRecordId
   * @returns {Promise<Array>} version rows
   */
  async loadVersions(templateRecordId) {
    if (!templateRecordId) return [];
    try {
      const versions = await templateVersionService.getTemplateVersions({
        templateId: templateRecordId,
      });
      return versions || [];
    } catch (err) {
      console.error("Error loading versions:", err);
      return [];
    }
  },

  /**
   * Build a new versionState after a successful save.
   *
   * @param {Object} currentVersionState
   * @param {Object} refreshedVersionState   from fetchTemplateVersionsStateSafe
   * @returns {Object} updated versionState
   */
  applyRefreshedVersionState(currentVersionState, refreshedVersionState) {
    if (!refreshedVersionState) return currentVersionState;

    const { templateVersions, selectedVersionId } = refreshedVersionState;
    return {
      ...currentVersionState,
      selectedVersionId,
      templateVersions: withVersionDropdownClasses(
        templateVersions,
        selectedVersionId,
      ),
    };
  },
};