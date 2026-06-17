// Custom setting queries intentionally omit WITH USER_MODE — Salesforce does not
// support user-mode enforcement on setup objects (custom settings).
public with sharing class ZeroExportRuntimeStateService {
  private static final String DEFAULT_ROW = 'DEFAULT';

  public static ZeroExportRuntimeState__c getStateForUpdate() {
    List<ZeroExportRuntimeState__c> rows = [
      SELECT
        Id,
        Name,
        ActiveTemplateId__c,
        LastTemplateActivatedAt__c,
        ActiveTemplateVersionId__c,
        LastVersionActivatedAt__c,
        OnboardingCompleted__c
      FROM ZeroExportRuntimeState__c
      WHERE Name = :DEFAULT_ROW
      LIMIT 1
      FOR UPDATE
    ];

    if (rows.isEmpty()) {
      ZeroExportRuntimeState__c created = new ZeroExportRuntimeState__c(
        Name = DEFAULT_ROW
      );
      insert created;
      rows = [
        SELECT
          Id,
          Name,
          ActiveTemplateId__c,
          LastTemplateActivatedAt__c,
          ActiveTemplateVersionId__c,
          LastVersionActivatedAt__c,
          OnboardingCompleted__c
        FROM ZeroExportRuntimeState__c
        WHERE Name = :DEFAULT_ROW
        LIMIT 1
        FOR UPDATE
      ];
    }

    return rows[0];
  }

  public static void templateActivated(
    Id templateId,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static void templateDeactivated(
    Id templateId,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static void templateDeactivatedBulk(
    Set<Id> templateIds,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static void templateDeletedBulk(
    Set<Id> templateIds,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static void templateVersionDeletedBulk(
    Set<Id> versionIds,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static void templateVersionActivated(
    Id templateVersionId,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static void templateVersionDeactivated(
    Id templateVersionId,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static void templateVersionDeactivatedBulk(
    Set<Id> versionIds,
    ZeroExportRuntimeState__c state
  ) {
    // Legacy compatibility stub: runtime-state mutation is intentionally disabled.
    return;
  }

  public static String getTemplateCooldownRemaining() {
    // Cooldown enforcement is retired; method kept for API compatibility.
    return null;
  }

  public static String getVersionCooldownRemaining() {
    // Cooldown enforcement is retired; method kept for API compatibility.
    return null;
  }

  public static Boolean isDebugEnabled() {
    List<ZeroExportRuntimeState__c> rows = [
      SELECT DebugEnabled__c
      FROM ZeroExportRuntimeState__c
      WHERE Name = :DEFAULT_ROW
      LIMIT 1
    ];
    return !rows.isEmpty() && rows[0].DebugEnabled__c == true;
  }

  public static boolean getOnboardingCompleted() {
    List<ZeroExportRuntimeState__c> rows = [
      SELECT OnboardingCompleted__c
      FROM ZeroExportRuntimeState__c
      WHERE Name = :DEFAULT_ROW
      LIMIT 1
    ];

    return !rows.isEmpty() && rows[0].OnboardingCompleted__c == true;
  }

  public static void setOnboardingCompleted(ZeroExportRuntimeState__c state) {
    if (state?.Id != null) {
      state.OnboardingCompleted__c = true;
      update state;
    }
  }
}