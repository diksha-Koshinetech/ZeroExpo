public with sharing class ZeroExportTemplateActivationHandler {
  public static void validateBeforeInsert(List<Template__c> newRecords) {
    List<Template__c> activating = new List<Template__c>();
    for (Template__c rec : newRecords) {
      if (rec.IsActive__c) {
        activating.add(rec);
      }
    }
    if (activating.isEmpty()) {
      return;
    }

    ZeroExportPlanConfig config = ZeroExportPlanConfig.load();
    enforceQuota(activating, config, 0);
  }

  public static void validateBeforeUpdate(
    List<Template__c> newRecords,
    Map<Id, Template__c> oldMap
  ) {
    List<Template__c> activating = collectActivating(newRecords, oldMap);
    if (activating.isEmpty()) {
      return;
    }

    Integer deactivatingCount = 0;
    for (Template__c rec : newRecords) {
      Template__c old = oldMap.get(rec.Id);
      if (old != null && old.IsActive__c && !rec.IsActive__c) {
        deactivatingCount++;
      }
    }

    ZeroExportPlanConfig config = ZeroExportPlanConfig.load();
    enforceQuota(activating, config, deactivatingCount);
  }

  private static List<Template__c> collectActivating(
    List<Template__c> newRecords,
    Map<Id, Template__c> oldMap
  ) {
    List<Template__c> result = new List<Template__c>();
    for (Template__c rec : newRecords) {
      Template__c old = oldMap.get(rec.Id);
      if (old != null && !old.IsActive__c && rec.IsActive__c) {
        result.add(rec);
      }
    }
    return result;
  }

  private static void enforceQuota(
    List<Template__c> activating,
    ZeroExportPlanConfig config,
    Integer deactivatingCount
  ) {
    if (config.hasUnlimitedTemplates) {
      return;
    }

    // Lock both currently-active templates AND the templates being activated (by existing Id).
    // Locking active rows serializes transactions when quota is already partially consumed.
    // Including the activating records' Ids ensures serialization even when zero templates
    // are currently active — both concurrent transactions compete for the same row lock
    // on the record being activated (update context only; insert records have no Id yet).
    Set<Id> activatingIds = new Set<Id>();
    for (Template__c t : activating) {
      if (t.Id != null) {
        activatingIds.add(t.Id);
      }
    }
    List<Template__c> lockSet = [
      SELECT Id, IsActive__c
      FROM Template__c
      WHERE IsActive__c = TRUE OR Id IN :activatingIds
      WITH SYSTEM_MODE
      FOR UPDATE
    ];
    Integer activeCount = 0;
    for (Template__c t : lockSet) {
      if (t.IsActive__c) {
        activeCount++;
      }
    }
    // Subtract in-batch deactivations so quota is evaluated against the intended after-state,
    // not the stale pre-update snapshot. Without this, an atomic deactivate+activate is
    // incorrectly rejected when the plan limit is already reached.
    Integer effectiveActiveCount = activeCount - deactivatingCount;
    Integer availableSlots = config.maxActiveTemplates - effectiveActiveCount;

    for (Integer i = 0; i < activating.size(); i++) {
      if (i >= availableSlots) {
        activating[i]
          .addError(
            'Your current plan allows up to ' +
              config.maxActiveTemplates +
              ' active template(s). Deactivate an existing template or upgrade your plan to continue.'
          );
      }
    }
  }
}