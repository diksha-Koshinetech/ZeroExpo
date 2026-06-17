import listTemplatesApex from "@salesforce/apex/ZeroExportTemplateService.listTemplates";
import deactivateTemplateApex from "@salesforce/apex/ZeroExportTemplateService.deactivateTemplate";
import getActiveTemplateBodyApex from "@salesforce/apex/ZeroExportTemplateService.getActiveTemplateBody";
import getActiveTemplateBodyByIdApex from "@salesforce/apex/ZeroExportTemplateService.getActiveTemplateBodyById";
import saveTemplateApex from "@salesforce/apex/ZeroExportTemplateService.saveTemplate";
import deleteTemplateApex from "@salesforce/apex/ZeroExportTemplateService.deleteTemplate";
import deleteTemplateByIdApex from "@salesforce/apex/ZeroExportTemplateService.deleteTemplateById";

export async function loadTemplateSummaries() {
  const summaries = await listTemplatesApex();
  return summaries || [];
}

export function buildSaveEnvironmentTag(
  versionOption = "update",
  activateAfterSave = false,
) {
  let environmentTag = "LWC";
  if (versionOption === "clone") {
    environmentTag += "|CLONE_NEW_VERSION";
  } else {
    environmentTag += "|UPDATE_CURRENT";
  }

  if (activateAfterSave) {
    environmentTag += "|ACTIVATE";
  }

  return environmentTag;
}

export function listTemplates() {
  return listTemplatesApex();
}

export function getActiveTemplateBody(params) {
  return getActiveTemplateBodyApex(params);
}

export function getActiveTemplateBodyById(params) {
  return getActiveTemplateBodyByIdApex(params);
}

export function saveTemplate(params) {
  return saveTemplateApex(params);
}

export function createTemplateVersion({
  templateKey,
  label,
  templateType,
  category,
  description,
  recordScope,
  htmlContent,
  activateAfterCreate = false,
}) {
  return saveTemplateApex({
    templateKey,
    label,
    templateType,
    category,
    description,
    recordScope: recordScope || "Single",
    htmlContent,
    environmentTag: buildSaveEnvironmentTag("update", activateAfterCreate),
    targetVersionId: null,
  });
}

export function updateTemplateVersion({
  templateKey,
  label,
  templateType,
  category,
  description,
  recordScope,
  htmlContent,
  targetVersionId,
  activateAfterUpdate = false,
}) {
  return saveTemplateApex({
    templateKey,
    label,
    templateType,
    category,
    description,
    recordScope: recordScope || "Single",
    htmlContent,
    environmentTag: buildSaveEnvironmentTag("update", activateAfterUpdate),
    targetVersionId: targetVersionId || null,
  });
}

export function cloneTemplateVersion({
  templateKey,
  label,
  templateType,
  category,
  description,
  recordScope,
  htmlContent,
  activateAfterClone = false,
}) {
  return saveTemplateApex({
    templateKey,
    label,
    templateType,
    category,
    description,
    recordScope: recordScope || "Single",
    htmlContent,
    environmentTag: buildSaveEnvironmentTag("clone", activateAfterClone),
    targetVersionId: null,
  });
}

export function saveTemplateVersion({
  templateKey,
  label,
  templateType,
  category,
  description,
  recordScope,
  htmlContent,
  versionOption = "update",
  activateAfterSave = false,
  selectedVersionId = null,
}) {
  if (versionOption === "clone") {
    return cloneTemplateVersion({
      templateKey,
      label,
      templateType,
      category,
      description,
      recordScope,
      htmlContent,
      activateAfterClone: activateAfterSave,
    });
  }

  if (selectedVersionId) {
    return updateTemplateVersion({
      templateKey,
      label,
      templateType,
      category,
      description,
      recordScope,
      htmlContent,
      targetVersionId: selectedVersionId,
      activateAfterUpdate: activateAfterSave,
    });
  }

  return createTemplateVersion({
    templateKey,
    label,
    templateType,
    category,
    description,
    recordScope,
    htmlContent,
    activateAfterCreate: activateAfterSave,
  });
}

export function deleteTemplate(params) {
  return deleteTemplateApex(params);
}

export function deleteTemplateById(params) {
  return deleteTemplateByIdApex(params);
}

export function deactivateTemplate(params) {
  return deactivateTemplateApex(params);
}