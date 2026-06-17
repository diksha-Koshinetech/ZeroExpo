import { templateVersionService } from "c/dataService";
import {
  getSelectedVersionLabel,
  isSelectedVersionActive,
  withVersionDropdownClasses,
} from "c/builderUiStateUtils";
/**
 * Version Selector Handler
 *
 * Manages:
 * - Version list state (templateVersions, selectedVersionId)
 * - Dropdown UI state (isVersionDropdownOpen, isActivating)
 * - Version selection workflow
 * - Version activation workflow
 *
 * Note: Version body loading and node hydration is delegated to the caller
 * via the onVersionSelect callback. This keeps versionSelector focused on
 * UI state and version orchestration.
 */

export const versionSelector = {
  initializeVersionState() {
    return {
      templateVersions: [],
      selectedVersionId: null,
      isVersionDropdownOpen: false,
      isActivating: false,
    };
  },

  getSelectedVersionLabel(versions, selectedVersionId) {
    return getSelectedVersionLabel(versions, selectedVersionId);
  },

  getVersionDropdownButtonClasses(versions, selectedVersionId) {
    if (!selectedVersionId || versions.length === 0) {
      return "slds-button slds-button_neutral";
    }
    return "slds-button slds-button_neutral";
  },

  isSelectedVersionActive(versions, selectedVersionId, currentVersionId) {
    return isSelectedVersionActive(versions, selectedVersionId, currentVersionId);
  },

  shouldShowActivateButton(selectedVersionId, isActive) {
    return !!selectedVersionId && !isActive;
  },

  toggleVersionDropdown(state) {
    return {
      ...state,
      isVersionDropdownOpen: !state.isVersionDropdownOpen,
    };
  },

  closeVersionDropdown(state) {
    return {
      ...state,
      isVersionDropdownOpen: false,
    };
  },

  setVersionDropdownSelection(state, versionId) {
    return {
      ...state,
      templateVersions: withVersionDropdownClasses(
        state.templateVersions,
        versionId,
      ),
    };
  },

  /**
   * Select a version and trigger body load
   *
   * @param {Object} state - Current version selector state
   * @param {string} versionId - Version to select
   * @param {boolean} closeDropdown - Close dropdown after selection
   * @param {Function} onVersionSelect - Callback with (versionId, body)
   *                                      Caller is responsible for hydrating nodes
   * @returns {Object} Updated state
   */
  async selectVersion(state, versionId, closeDropdown, onVersionSelect) {
    if (!versionId) {
      return state;
    }

    const nextDropdownState = closeDropdown
      ? false
      : state.isVersionDropdownOpen;

    const newState = {
      ...state,
      selectedVersionId: versionId,
      isVersionDropdownOpen: nextDropdownState,
    };

    const stateAfterSelection = this.setVersionDropdownSelection(newState, versionId);

    try {
      const body = await templateVersionService.fetchTemplateVersionBody({
        versionId,
      });
      if (body && onVersionSelect) {
        await onVersionSelect(versionId, body);
      }
    } catch (err) {
      console.error("Error loading version", err);
    }

    return stateAfterSelection;
  },

  /**
   * Handle version select event from dropdown
   *
   * @param {Object} state - Current state
   * @param {Event} event - Click event from dropdown
   * @param {Function} onVersionSelect - Callback
   * @returns {Promise<Object>} Updated state
   */
  async handleVersionSelect(state, event, onVersionSelect) {
    const versionId = event.currentTarget.dataset.id;
    return this.selectVersion(state, versionId, true, onVersionSelect);
  },

  /**
   * Activate a version and refresh version list
   *
   * @param {Object} state - Current state
   * @param {string} templateRecordId - Template to activate version for
   * @param {Function} onVersionsRefreshed - Called with refreshed versions
   * @returns {Promise<Object>} Updated state
   */
  async activateVersion(
    state,
    templateRecordId,
    selectedVersionId,
    onVersionsRefreshed,
  ) {
    if (!selectedVersionId || state.isActivating) return state;

    const versionToActivate = selectedVersionId;
    const newState = { ...state, isActivating: true };

    // eslint-disable-next-line no-useless-catch
    try {
      await templateVersionService.activateTemplateVersion({
        versionId: versionToActivate,
      });

      // Refresh version list so isActive flags are up to date
      if (templateRecordId) {
        const { templateVersions, selectedVersionId: refreshedVersionId } =
          await templateVersionService.fetchTemplateVersionsStateSafe({
            templateRecordId,
            selectedVersionId: state.selectedVersionId,
          });

        const updatedState = {
          ...newState,
          selectedVersionId: refreshedVersionId,
          templateVersions: withVersionDropdownClasses(
            templateVersions,
            refreshedVersionId,
          ),
          isActivating: false,
        };

        if (onVersionsRefreshed) {
          await onVersionsRefreshed(versionToActivate);
        }

        return updatedState;
      }

      return { ...newState, isActivating: false };
    } catch (error) {
      throw error;
    }
  },

  /**
   * Handle activate button click
   *
   * @param {Object} state - Current state
   * @param {string} templateRecordId - Template ID
   * @param {Function} onVersionsRefreshed - Callback after refresh
   * @returns {Promise<Object>} Updated state
   */
  async handleActivateVersion(
    state,
    templateRecordId,
    onVersionsRefreshed,
  ) {
    return this.activateVersion(
      state,
      templateRecordId,
      state.selectedVersionId,
      onVersionsRefreshed,
    );
  },

  /**
   * Update version list with fresh data
   *
   * @param {Object} state - Current state
   * @param {Array} versions - New versions array
   * @param {string} selectedVersionId - Version to mark as selected
   * @returns {Object} Updated state
   */
  updateVersionList(state, versions, selectedVersionId) {
    return {
      ...state,
      templateVersions: withVersionDropdownClasses(versions, selectedVersionId),
      selectedVersionId,
    };
  },
};