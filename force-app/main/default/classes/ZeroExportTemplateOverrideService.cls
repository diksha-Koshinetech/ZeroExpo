public with sharing class ZeroExportTemplateOverrideService {
  public class OverrideResult {
    @AuraEnabled
    public Id overrideId;
    @AuraEnabled
    public String templateStructureJson;
    @AuraEnabled
    public Boolean isNew;
    @AuraEnabled
    public String lastModifiedDate; // ISO string — held by LWC for conflict detection
  }

  public class OverrideMetadata {
    @AuraEnabled
    public String templateName;
    @AuraEnabled
    public String recordName;
    @AuraEnabled
    public Id templateId;
    @AuraEnabled
    public String recordId;
  }

  public class ConflictException extends Exception {
  }

  /**
   * Returns the shared override for a template + record, or creates one seeded
   * from the active template version. One record per Template+Record — shared
   * across all users. EditedBy__c tracks who last opened/saved it.
   */
  @AuraEnabled
  public static OverrideResult getOrCreateOverride(
    Id templateId,
    String recordId
  ) {
    if (templateId == null || String.isBlank(recordId)) {
      throw new AuraHandledException('templateId and recordId are required.');
    }

    Id currentUserId = UserInfo.getUserId();

    List<TemplateOverride__c> existing = [
      SELECT Id, TemplateStructureJson__c, LastModifiedDate
      FROM TemplateOverride__c
      WHERE Template__c = :templateId AND RecordId__c = :recordId
      WITH USER_MODE
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];

    if (!existing.isEmpty()) {
      // Return the existing record without any write — performing a DML here
      // would bump LastModifiedDate and invalidate the optimistic concurrency
      // token held by any user who already has the document open.
      // EditedBy__c is stamped only on actual saves (in saveOverride).
      OverrideResult result = new OverrideResult();
      result.overrideId = existing[0].Id;
      result.templateStructureJson = existing[0].TemplateStructureJson__c;
      result.lastModifiedDate = String.valueOf(existing[0].LastModifiedDate);
      result.isNew = false;
      return result;
    }

    // Seed from active template version
    String seedJson = loadActiveTemplateStructure(templateId);

    TemplateOverride__c overrideRecord = new TemplateOverride__c(
      Template__c = templateId,
      RecordId__c = recordId,
      UniqueKey__c = templateId + ':' + recordId,
      EditedBy__c = currentUserId,
      TemplateStructureJson__c = seedJson
    );
    // upsert on UniqueKey__c prevents duplicate rows when two sessions open
    // the same template+record concurrently — only one record is ever created.
    upsert as system overrideRecord TemplateOverride__c.UniqueKey__c;

    // Re-query to get the LastModifiedDate
    TemplateOverride__c inserted = [
      SELECT Id, LastModifiedDate
      FROM TemplateOverride__c
      WHERE Id = :overrideRecord.Id
      WITH USER_MODE
      LIMIT 1
    ];

    OverrideResult result = new OverrideResult();
    result.overrideId = overrideRecord.Id;
    result.templateStructureJson = seedJson;
    result.lastModifiedDate = String.valueOf(inserted.LastModifiedDate);
    result.isNew = true;
    return result;
  }

  /**
   * Persists the updated template structure. Uses optimistic concurrency:
   * if lastKnownModified does not match the record's current LastModifiedDate,
   * another user saved since this user opened — throws a conflict error.
   */
  @AuraEnabled
  public static String saveOverride(
    Id overrideId,
    String templateStructureJson,
    String lastKnownModified
  ) {
    if (overrideId == null) {
      throw new AuraHandledException('overrideId is required.');
    }

    List<TemplateOverride__c> records = [
      SELECT Id, LastModifiedDate, EditedBy__c
      FROM TemplateOverride__c
      WHERE Id = :overrideId
      WITH USER_MODE
      LIMIT 1
    ];

    if (records.isEmpty()) {
      throw new AuraHandledException(
        'Override record not found: ' + overrideId
      );
    }

    // Optimistic concurrency check
    if (String.isNotBlank(lastKnownModified)) {
      String currentModified = String.valueOf(records[0].LastModifiedDate);
      if (currentModified != lastKnownModified) {
        throw new AuraHandledException(
          'CONFLICT: This document was modified by another user since you opened it. ' +
          'Please reload to see the latest version before saving.'
        );
      }
    }

    records[0].TemplateStructureJson__c = templateStructureJson;
    records[0].EditedBy__c = UserInfo.getUserId();
    update as system records[0];

    // Return the new LastModifiedDate so the LWC can update its token
    TemplateOverride__c updated = [
      SELECT LastModifiedDate
      FROM TemplateOverride__c
      WHERE Id = :overrideId
      WITH USER_MODE
      LIMIT 1
    ];
    return String.valueOf(updated.LastModifiedDate);
  }

  /**
   * Returns the stored template structure JSON for an override record.
   * Requires the caller to have read access to the parent Template__c record —
   * prevents guessed IDs from leaking override JSON across template boundaries.
   */
  @AuraEnabled
  public static String getOverrideStructure(Id overrideId) {
    if (overrideId == null) {
      throw new AuraHandledException('overrideId is required.');
    }

    List<TemplateOverride__c> records = [
      SELECT Id, TemplateStructureJson__c, Template__c
      FROM TemplateOverride__c
      WHERE Id = :overrideId
      WITH USER_MODE
      LIMIT 1
    ];

    if (records.isEmpty()) {
      throw new AuraHandledException(
        'Override record not found: ' + overrideId
      );
    }

    // Verify the caller can read the parent Template — runs in sharing context
    // so users without access to the template are blocked here.
    List<Template__c> templates = [
      SELECT Id
      FROM Template__c
      WHERE Id = :records[0].Template__c
      WITH USER_MODE
      LIMIT 1
    ];
    if (templates.isEmpty()) {
      throw new AuraHandledException('Access denied: template not accessible.');
    }

    return records[0].TemplateStructureJson__c;
  }

  /**
   * Returns metadata about the override: template name and record name.
   * Used by the override editor to display context information.
   */
  @AuraEnabled
  public static OverrideMetadata getOverrideMetadata(Id overrideId) {
    if (overrideId == null) {
      throw new AuraHandledException('overrideId is required.');
    }

    List<TemplateOverride__c> records = [
      SELECT Id, Template__c, RecordId__c, Template__r.Label__c
      FROM TemplateOverride__c
      WHERE Id = :overrideId
      WITH USER_MODE
      LIMIT 1
    ];

    if (records.isEmpty()) {
      throw new AuraHandledException(
        'Override record not found: ' + overrideId
      );
    }

    OverrideMetadata metadata = new OverrideMetadata();
    metadata.templateId = records[0].Template__c;
    metadata.templateName = records[0].Template__r.Label__c;
    metadata.recordId = records[0].RecordId__c;
    metadata.recordName = getRecordName(records[0].RecordId__c);

    return metadata;
  }

  /**
   * Attempts to fetch a display name for the given record ID.
   * Falls back to the record ID if Name field is not available.
   */
  private static String getRecordName(String recordId) {
    if (String.isBlank(recordId)) {
      return recordId;
    }

    try {
      // Use generic describe to get the object type
      Id recId = Id.valueOf(recordId);
      Schema.SObjectType sObjType = recId.getSObjectType();
      String objectType = sObjType.getDescribe().getName();

      // Determine which field to query based on object type
      String fieldName = 'Name';
      Map<String, Schema.SObjectField> fieldMap = sObjType.getDescribe()
        .fields.getMap();

      // Some objects use different field names for their display name
      if (objectType == 'Task' || objectType == 'Event') {
        fieldName = 'Subject';
      } else if (!fieldMap.containsKey('Name')) {
        // If Name field doesn't exist, try to find an alternative
        if (fieldMap.containsKey('Subject')) {
          fieldName = 'Subject';
        } else if (fieldMap.containsKey('Title')) {
          fieldName = 'Title';
        } else {
          // No suitable field found, return the ID
          return recordId;
        }
      }

      // Build dynamic SOQL for the resolved object and display field.
      // fieldName and objectType come from Schema.getDescribe() — not user input.
      // escapeSingleQuotes is applied to satisfy static analysis.
      String safeFieldName = String.escapeSingleQuotes(fieldName);
      String safeObjectType = String.escapeSingleQuotes(objectType);
      String query =
        'SELECT Id, ' +
        safeFieldName +
        ' FROM ' +
        safeObjectType +
        ' WHERE Id = :recId WITH USER_MODE LIMIT 1';
      List<SObject> records = Database.query(query);

      if (!records.isEmpty() && records[0].get(fieldName) != null) {
        return String.valueOf(records[0].get(fieldName));
      }
    } catch (Exception e) {
      // If query fails, return the ID
      System.debug('Could not fetch record name: ' + e.getMessage());
    }

    return recordId;
  }

  private static String loadActiveTemplateStructure(Id templateId) {
    return ZeroExportTemplateService.getActiveTemplateBodyById(templateId);
  }
}