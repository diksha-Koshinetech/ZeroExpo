const VERSION_DROPDOWN_BASE_CLASS =
  "px-4 py-2 hover:bg-gray-50 cursor-pointer flex flex-col gap-1 border-l-4";
const VERSION_DROPDOWN_SELECTED_CLASS =
  `${VERSION_DROPDOWN_BASE_CLASS} border-blue-500 bg-blue-50`;
const VERSION_DROPDOWN_ACTIVE_CLASS =
  `${VERSION_DROPDOWN_BASE_CLASS} border-gray-300`;
const VERSION_DROPDOWN_DEFAULT_CLASS =
  `${VERSION_DROPDOWN_BASE_CLASS} border-transparent`;

function getSelectedVersionLabel(templateVersions, selectedVersionId) {
  if (!selectedVersionId || !Array.isArray(templateVersions) || !templateVersions.length) {
    return "Select Version";
  }

  const selectedVersion = templateVersions.find(
    (version) => version.versionId === selectedVersionId,
  );
  return selectedVersion?.name || "Select Version";
}

function isSelectedVersionActive(
  templateVersions,
  selectedVersionId,
  fallbackTemplateVersionId,
) {
  if (!selectedVersionId) {
    return false;
  }

  const selectedVersion = (templateVersions || []).find(
    (version) => version.versionId === selectedVersionId,
  );
  if (selectedVersion) {
    return !!selectedVersion.isActive;
  }

  return fallbackTemplateVersionId === selectedVersionId;
}

function withVersionDropdownClasses(templateVersions, selectedVersionId = null) {
  const source = Array.isArray(templateVersions) ? templateVersions : [];

  return source.map((version) => ({
    ...version,
    dropdownItemClass:
      version.versionId === selectedVersionId
        ? VERSION_DROPDOWN_SELECTED_CLASS
        : version.isActive
          ? VERSION_DROPDOWN_ACTIVE_CLASS
          : VERSION_DROPDOWN_DEFAULT_CLASS,
  }));
}

function getRecordLabel(selectedRecord) {
  return selectedRecord ? selectedRecord.label : "Select Record...";
}

function isTabActive(activeTab, tabName) {
  return activeTab === tabName;
}

function getTabButtonVariant(activeTab, tabName) {
  return isTabActive(activeTab, tabName) ? "default" : "ghost";
}

export {
  getRecordLabel,
  getTabButtonVariant,
  getSelectedVersionLabel,
  isSelectedVersionActive,
  isTabActive,
  withVersionDropdownClasses,
};