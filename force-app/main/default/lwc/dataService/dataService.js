import {
  buildSaveEnvironmentTag,
  cloneTemplateVersion,
  createTemplateVersion,
  listTemplates,
  loadTemplateSummaries,
  getActiveTemplateBody,
  getActiveTemplateBodyById,
  saveTemplate,
  saveTemplateVersion,
  updateTemplateVersion,
  deleteTemplate,
  deleteTemplateById,
  deactivateTemplate,
} from "./templateService";
import {
  activateTemplateVersion,
  deleteTemplateVersion,
  fetchTemplateVersionBody,
  fetchTemplateVersionsState,
  fetchTemplateVersionsStateSafe,
  getTemplateVersions,
  getMergedTemplateBodyForVersion,
  listTemplateVersions,
  activateVersion,
  deleteVersion,
} from "./templateVersionService";
import { reduceErrors } from "./errorUtils";

export const templateService = {
  buildSaveEnvironmentTag,
  cloneTemplateVersion,
  createTemplateVersion,
  listTemplates,
  loadTemplateSummaries,
  getActiveTemplateBody,
  getActiveTemplateBodyById,
  saveTemplate,
  saveTemplateVersion,
  updateTemplateVersion,
  deleteTemplate,
  deleteTemplateById,
  deactivateTemplate,
};

export const templateVersionService = {
  activateTemplateVersion,
  deleteTemplateVersion,
  fetchTemplateVersionBody,
  fetchTemplateVersionsState,
  fetchTemplateVersionsStateSafe,
  getTemplateVersions,
  getMergedTemplateBodyForVersion,
  listTemplateVersions,
  activateVersion,
  deleteVersion,
};

export const errorUtils = {
  reduceErrors,
};