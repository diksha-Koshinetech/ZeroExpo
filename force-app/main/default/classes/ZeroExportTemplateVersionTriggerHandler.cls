public with sharing class ZeroExportTemplateVersionTriggerHandler {
  public static void handleBeforeInsert(List<TemplateVersion__c> newRecords) {
    validateUpserts(newRecords, null, true);
  }

  public static void handleBeforeUpdate(
    List<TemplateVersion__c> newRecords,
    Map<Id, TemplateVersion__c> oldMap
  ) {
    validateUpserts(newRecords, oldMap, false);
  }

  public static void handleBeforeDelete(List<TemplateVersion__c> oldRecords) {
    Set<Id> templateIds = new Set<Id>();
    for (TemplateVersion__c record : oldRecords) {
      if (record.Template__c != null) {
        templateIds.add(record.Template__c);
      }
    }

    Map<Id, Template__c> templates = getTemplatesById(templateIds);

    for (TemplateVersion__c record : oldRecords) {
      Template__c template = templates.get(record.Template__c);
      if (template == null) {
        record.addError('Template is not registered: ' + record.Template__c);
        continue;
      }

      if (template.IsSystem__c) {
        record.addError('System template versions cannot be deleted.');
      }

      if (template.IsLocked__c) {
        record.addError('Locked template versions cannot be deleted.');
      }
    }
  }

  public static void handleAfterDml(
    List<TemplateVersion__c> newRecords,
    List<TemplateVersion__c> oldRecords
  ) {
    Set<Id> templateIds = new Set<Id>();

    if (newRecords != null) {
      for (TemplateVersion__c record : newRecords) {
        if (record.Template__c != null) {
          templateIds.add(record.Template__c);
        }
      }
    }

    if (oldRecords != null) {
      for (TemplateVersion__c record : oldRecords) {
        if (record.Template__c != null) {
          templateIds.add(record.Template__c);
        }
      }
    }

    // Invalidate cache based on template keys
    if (!templateIds.isEmpty()) {
      Map<Id, Template__c> templates = getTemplatesById(templateIds);
      for (Template__c template : templates.values()) {
        if (!String.isBlank(template.TemplateKey__c)) {
          ZeroExportTemplateService.invalidateTemplateCache(
            template.TemplateKey__c
          );
        }
      }
    }
  }

  public static void handleAfterDelete(List<TemplateVersion__c> oldRecords) {
    handleAfterDml(null, oldRecords);
  }

  public static void handleAfterUpdate(
    List<TemplateVersion__c> newRecords,
    Map<Id, TemplateVersion__c> oldMap
  ) {
    handleAfterDml(newRecords, oldMap.values());
    autoActivateParentTemplates(newRecords, oldMap);
  }

  private static void autoActivateParentTemplates(
    List<TemplateVersion__c> newRecords,
    Map<Id, TemplateVersion__c> oldMap
  ) {
    Map<Id, TemplateVersion__c> versionByTemplateId = new Map<Id, TemplateVersion__c>();
    for (TemplateVersion__c rec : newRecords) {
      TemplateVersion__c old = oldMap.get(rec.Id);
      if (
        old != null &&
        !old.IsActive__c &&
        rec.IsActive__c &&
        rec.Template__c != null
      ) {
        versionByTemplateId.put(rec.Template__c, rec);
      }
    }

    if (versionByTemplateId.isEmpty()) {
      return;
    }

    // SYSTEM_MODE: must read IsActive__c across ownership boundaries to correctly
    // identify inactive parent templates that need auto-activation.
    List<Template__c> toActivate = new List<Template__c>();
    for (Template__c t : [
      SELECT Id, IsActive__c
      FROM Template__c
      WHERE Id IN :versionByTemplateId.keySet() AND IsActive__c = FALSE
      WITH SYSTEM_MODE
    ]) {
      t.IsActive__c = true;
      toActivate.add(t);
    }

    if (toActivate.isEmpty()) {
      return;
    }

    try {
      update as system toActivate;
    } catch (DmlException e) {
      // Surface the template-level rejection (e.g. plan quota) back on the version record
      // so the caller sees a clean message instead of an unhandled trigger exception.
      String msg = e.getDmlMessage(0);
      if (String.isBlank(msg)) {
        msg = e.getMessage();
      }
      for (Template__c t : toActivate) {
        TemplateVersion__c ver = versionByTemplateId.get(t.Id);
        if (ver != null) {
          ver.addError(msg);
        }
      }
    }
  }

  private static void validateUpserts(
    List<TemplateVersion__c> newRecords,
    Map<Id, TemplateVersion__c> oldMap,
    Boolean isInsert
  ) {
    Set<Id> templateIds = new Set<Id>();
    Set<Id> currentIds = new Set<Id>();
    for (TemplateVersion__c record : newRecords) {
      if (record.Template__c != null) {
        templateIds.add(record.Template__c);
      }
      if (record.Id != null) {
        currentIds.add(record.Id);
      }
    }

    Map<Id, Template__c> templates = getTemplatesById(templateIds);

    Set<Id> activeTemplateIds = new Set<Id>();

    for (TemplateVersion__c record : newRecords) {
      if (record.Template__c == null) {
        record.addError('Template__c is required.');
        continue;
      }

      Template__c template = templates.get(record.Template__c);
      if (template == null) {
        record.addError('Template is not registered: ' + record.Template__c);
        continue;
      }

      if (isInsert && template.IsLocked__c) {
        record.addError('Locked templates cannot be modified.');
      }

      if (!isInsert) {
        TemplateVersion__c oldRecord = oldMap.get(record.Id);
        if (oldRecord != null && oldRecord.Template__c != record.Template__c) {
          record.addError('Template__c is immutable once created.');
        }

        if (template.IsLocked__c && hasMeaningfulChange(oldRecord, record)) {
          record.addError('Locked templates cannot be modified.');
        }
      }

      if (record.IsActive__c) {
        activeTemplateIds.add(record.Template__c);
      }
    }

    if (activeTemplateIds.isEmpty()) {
      return;
    }

    // SYSTEM_MODE: deactivating competing versions requires visibility across record
    // ownership boundaries — USER_MODE would miss versions owned by other users.
    List<TemplateVersion__c> existingActive = [
      SELECT Id, Template__c
      FROM TemplateVersion__c
      WHERE
        IsActive__c = TRUE
        AND Template__c IN :activeTemplateIds
        AND Id NOT IN :currentIds
      WITH SYSTEM_MODE
    ];

    Set<Id> templateIdsWithActiveVersion = new Set<Id>();
    for (TemplateVersion__c existing : existingActive) {
      templateIdsWithActiveVersion.add(existing.Template__c);
    }

    for (TemplateVersion__c record : newRecords) {
      if (
        record.IsActive__c &&
        templateIdsWithActiveVersion.contains(record.Template__c)
      ) {
        record.addError(
          'Only one active TemplateVersion__c is allowed per Template__c.'
        );
      }
    }
  }

  private static Boolean hasMeaningfulChange(
    TemplateVersion__c oldRecord,
    TemplateVersion__c newRecord
  ) {
    if (oldRecord == null) {
      return true;
    }

    return oldRecord.ContentDocumentId__c != newRecord.ContentDocumentId__c ||
      oldRecord.IsActive__c != newRecord.IsActive__c ||
      oldRecord.Description__c != newRecord.Description__c ||
      oldRecord.EnvironmentTag__c != newRecord.EnvironmentTag__c;
  }

  private static Map<Id, Template__c> getTemplatesById(Set<Id> templateIds) {
    Map<Id, Template__c> templates = new Map<Id, Template__c>();

    if (templateIds == null || templateIds.isEmpty()) {
      return templates;
    }

    // SYSTEM_MODE: template guard checks (locked, system) must run regardless of
    // whether the triggering user has direct read access to the template record.
    for (Template__c template : [
      SELECT Id, TemplateKey__c, IsSystem__c, IsLocked__c, IsActive__c
      FROM Template__c
      WHERE Id IN :templateIds
      WITH SYSTEM_MODE
    ]) {
      templates.put(template.Id, template);
    }

    return templates;
  }
}