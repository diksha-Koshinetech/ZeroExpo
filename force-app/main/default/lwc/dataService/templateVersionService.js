import getTemplateVersionsApex from "@salesforce/apex/ZeroExportTemplateService.getTemplateVersions";
import getMergedTemplateBodyForVersionApex from "@salesforce/apex/ZeroExportTemplateService.getMergedTemplateBodyForVersion";
import activateVersionApex from "@salesforce/apex/ZeroExportTemplateService.activateVersion";
import deleteVersionApex from "@salesforce/apex/ZeroExportTemplateService.deleteVersion";

export function listTemplateVersions({ templateId }) {
  return getTemplateVersionsApex({ templateId });
}

export function fetchTemplateVersionBody({ versionId }) {
  return getMergedTemplateBodyForVersionApex({ versionId });
}

export function activateTemplateVersion({ versionId }) {
  return activateVersionApex({ versionId });
}

export function deleteTemplateVersion({ versionId }) {
  return deleteVersionApex({ versionId });
}

export async function fetchTemplateVersionsState({
  templateRecordId,
  selectedVersionId,
}) {
  if (!templateRecordId) {
    return {
      templateVersions: [],
      selectedVersionId: null,
    };
  }

  const versions = await listTemplateVersions({
    templateId: templateRecordId,
  });
  const versionRows = versions || [];

  const selectedStillExists = versionRows.some(
    (version) => version.versionId === selectedVersionId,
  );

  const resolvedSelectedVersionId = selectedStillExists
    ? selectedVersionId
    : versionRows.find((version) => version.isActive)?.versionId ||
      versionRows[0]?.versionId ||
      null;

  return {
    templateVersions: versionRows,
    selectedVersionId: resolvedSelectedVersionId,
  };
}

export async function fetchTemplateVersionsStateSafe({
  templateRecordId,
  selectedVersionId,
}) {
  try {
    return await fetchTemplateVersionsState({
      templateRecordId,
      selectedVersionId,
    });
  } catch (err) {
    console.error("Error fetching template versions:", err);
    return {
      templateVersions: [],
      selectedVersionId: null,
    };
  }
}

export function getTemplateVersions(params) {
  return listTemplateVersions(params);
}

export function getMergedTemplateBodyForVersion(params) {
  return fetchTemplateVersionBody(params);
}

export function activateVersion(params) {
  return activateTemplateVersion(params);
}

export function deleteVersion(params) {
  return deleteTemplateVersion(params);
}