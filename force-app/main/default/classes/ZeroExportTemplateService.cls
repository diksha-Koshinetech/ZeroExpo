public with sharing class ZeroExportTemplateService {
  private static final Integer MAX_TEMPLATE_SIZE_BYTES = 1048576;
  private static Map<String, String> templateBodyCache = new Map<String, String>();
  private static final String DEFAULT_ENVIRONMENT_TAG = 'LWC';
  private static final String SAVE_ACTION_CLONE_NEW_VERSION = 'CLONE_NEW_VERSION';
  private static final String SAVE_ACTION_UPDATE_CURRENT = 'UPDATE_CURRENT';
  private static final String SAVE_ACTION_ACTIVATE = 'ACTIVATE';
  private static final String SAVE_MODE_UPDATE_CURRENT = 'update';
  private static final String SAVE_MODE_CLONE_NEW_VERSION = 'clone';

  private class SaveModeContext {
    public String environmentTag;
    public Boolean activateAfterSave;
    public String saveMode;
  }

  public class TemplateSummary {
    @AuraEnabled
    public Id templateId;
    @AuraEnabled
    public String templateKey;
    @AuraEnabled
    public String name;
    @AuraEnabled
    public String description;
    @AuraEnabled
    public String templateType;
    @AuraEnabled
    public String category;
    @AuraEnabled
    public String recordScope;
    @AuraEnabled
    public Boolean isSystem;
    @AuraEnabled
    public Boolean isLocked;
    @AuraEnabled
    public Boolean hasActiveContent;
    @AuraEnabled
    public Boolean isActive;
    @AuraEnabled
    public Id versionId;
  }

  public class TemplateVersionSummary {
    @AuraEnabled
    public Id versionId;
    @AuraEnabled
    public String name;
    @AuraEnabled
    public Boolean isActive;
    @AuraEnabled
    public String description;
    @AuraEnabled
    public DateTime createdDate;
  }

  @AuraEnabled
  public static List<TemplateVersionSummary> getTemplateVersions(
    Id templateId
  ) {
    List<TemplateVersionSummary> results = new List<TemplateVersionSummary>();
    if (templateId == null) {
      return results;
    }
    for (TemplateVersion__c tv : [
      SELECT Id, Name, IsActive__c, Description__c, CreatedDate
      FROM TemplateVersion__c
      WHERE Template__c = :templateId
      WITH USER_MODE
      ORDER BY CreatedDate DESC
    ]) {
      TemplateVersionSummary summary = new TemplateVersionSummary();
      summary.versionId = tv.Id;
      summary.name = tv.Name;
      summary.isActive = tv.IsActive__c;
      summary.description = tv.Description__c;
      summary.createdDate = tv.CreatedDate;
      results.add(summary);
    }
    return results;
  }

  @AuraEnabled
  public static void activateVersion(Id versionId) {
    if (versionId == null) {
      throw new AuraHandledException('Version ID is required');
    }
    // SYSTEM_MODE for both SOQL and DML: activation must reach and update all versions
    // for the template regardless of record ownership. Additionally, update as user fails
    // on TemplateVersion__c because Salesforce enforces FLS on the Template__c lookup
    // field (read-only in user-mode DML) even when the field value is not being changed.
    // Record-level access is still enforced via the with sharing class declaration.
    List<TemplateVersion__c> targetVersions = [
      SELECT Id, IsActive__c, Template__c
      FROM TemplateVersion__c
      WHERE Id = :versionId
      WITH SYSTEM_MODE
    ];
    if (targetVersions.isEmpty()) {
      throw new AuraHandledException('Version not found');
    }
    TemplateVersion__c targetVersion = targetVersions[0];
    if (targetVersion.IsActive__c) {
      return;
    }
    List<TemplateVersion__c> otherActiveVersions = [
      SELECT Id, IsActive__c
      FROM TemplateVersion__c
      WHERE
        Template__c = :targetVersion.Template__c
        AND IsActive__c = TRUE
        AND Id != :versionId
      WITH SYSTEM_MODE
    ];
    for (TemplateVersion__c other : otherActiveVersions) {
      other.IsActive__c = false;
    }
    if (!otherActiveVersions.isEmpty()) {
      update as system otherActiveVersions;
    }
    targetVersion.IsActive__c = true;
    try {
      update as system targetVersion;
    } catch (DmlException e) {
      throw new AuraHandledException(e.getDmlMessage(0));
    }
  }

  /**
   * Delete a specific TemplateVersion__c by Id.
   * Throws if the version is currently active — callers must activate a
   * different version before deleting this one.
   */
  @AuraEnabled
  public static void deleteVersion(Id versionId) {
    if (versionId == null) {
      throw new AuraHandledException('Version ID is required.');
    }
    List<TemplateVersion__c> versions = [
      SELECT Id, IsActive__c, Template__c
      FROM TemplateVersion__c
      WHERE Id = :versionId
      WITH USER_MODE
    ];
    if (versions.isEmpty()) {
      throw new AuraHandledException('Version not found: ' + versionId);
    }
    if (versions[0].IsActive__c) {
      throw new AuraHandledException(
        'Cannot delete the active version. Activate a different version first.'
      );
    }
    delete as user versions[0];
  }

  @AuraEnabled
  public static List<TemplateSummary> listTemplates() {
    // Step 1: load active versions
    Map<Id, TemplateVersion__c> activeByTemplateId = new Map<Id, TemplateVersion__c>();
    for (TemplateVersion__c version : [
      SELECT Id, Template__c, Description__c, IsActive__c
      FROM TemplateVersion__c
      WHERE IsActive__c = TRUE
      WITH USER_MODE
    ]) {
      activeByTemplateId.put(version.Template__c, version);
    }

    // Step 2: load the primary TDS record for each active version so we can
    // fall back to TemplateDataSource__c.PrimaryObject__c when
    // Template__c.TemplateType__c is blank.
    Set<Id> activeVersionIds = new Set<Id>();
    for (TemplateVersion__c v : activeByTemplateId.values()) {
      activeVersionIds.add(v.Id);
    }

    Map<Id, String> primaryObjectByVersionId = new Map<Id, String>();
    if (!activeVersionIds.isEmpty()) {
      for (TemplateDataSource__c tds : [
        SELECT TemplateVersion__c, PrimaryObject__c
        FROM TemplateDataSource__c
        WHERE
          TemplateVersion__c IN :activeVersionIds
          AND Role__c = 'Primary'
          AND IsActive__c = TRUE
          AND PrimaryObject__c != NULL
        WITH USER_MODE
        ORDER BY ExecutionOrder__c ASC NULLS LAST
      ]) {
        // Keep only the first (lowest-order) Primary TDS per version
        if (!primaryObjectByVersionId.containsKey(tds.TemplateVersion__c)) {
          primaryObjectByVersionId.put(
            tds.TemplateVersion__c,
            tds.PrimaryObject__c
          );
        }
      }
    }

    // Step 3: build summaries
    List<TemplateSummary> summaries = new List<TemplateSummary>();
    for (Template__c template : [
      SELECT
        Id,
        TemplateKey__c,
        Label__c,
        TemplateType__c,
        PrimaryObject__c,
        Category__c,
        RecordScope__c,
        IsSystem__c,
        IsLocked__c,
        IsActive__c,
        Description__c
      FROM Template__c
      WITH USER_MODE
      ORDER BY Category__c ASC, Label__c ASC
    ]) {
      TemplateSummary summary = new TemplateSummary();
      summary.templateId = template.Id;
      summary.templateKey = template.TemplateKey__c;
      summary.name = template.Label__c;
      summary.category = template.Category__c;
      summary.recordScope = String.isBlank(template.RecordScope__c)
        ? 'Single'
        : template.RecordScope__c;
      summary.isSystem = template.IsSystem__c;
      summary.isLocked = template.IsLocked__c;
      summary.isActive = template.IsActive__c;

      TemplateVersion__c active = activeByTemplateId.get(template.Id);
      summary.hasActiveContent = active != null;
      summary.versionId = active != null ? active.Id : null;
      summary.description = active != null
        ? active.Description__c
        : (template.Description__c != null ? template.Description__c : '');

      // Resolve templateType with three-level fallback:
      // 1. Template__c.TemplateType__c  (set by builder save)
      // 2. Template__c.PrimaryObject__c  (legacy / alternative store)
      // 3. TemplateDataSource__c.PrimaryObject__c on the active version
      String resolvedType = template.TemplateType__c;
      if (String.isBlank(resolvedType)) {
        resolvedType = template.PrimaryObject__c;
      }
      if (String.isBlank(resolvedType) && active != null) {
        resolvedType = primaryObjectByVersionId.get(active.Id);
      }
      summary.templateType = resolvedType;
      summary.recordScope = template.RecordScope__c;

      summaries.add(summary);
    }

    return summaries;
  }

  @AuraEnabled
  public static String getActiveTemplateBody(String templateKey) {
    validateTemplateKey(templateKey);

    if (templateBodyCache.containsKey(templateKey)) {
      return templateBodyCache.get(templateKey);
    }

    Template__c template = getTemplateOrThrow(templateKey);
    TemplateVersion__c version = getActiveTemplateVersionOrThrow(template.Id);

    // Merge structure from TemplateStructure__c and content from ContentVersion
    String body = mergeStructureAndContent(version);
    templateBodyCache.put(templateKey, body);
    return body;
  }

  @AuraEnabled
  public static String getActiveTemplateBodyById(Id templateId) {
    if (templateId == null) {
      throw new AuraHandledException('Template Id is required.');
    }

    List<Template__c> templates = [
      SELECT Id, TemplateKey__c
      FROM Template__c
      WHERE Id = :templateId
      WITH USER_MODE
      LIMIT 1
    ];

    if (templates.isEmpty()) {
      throw new AuraHandledException(
        'Template is not registered for Id: ' + String.valueOf(templateId)
      );
    }

    Template__c template = templates[0];
    TemplateVersion__c version = getActiveTemplateVersionOrThrow(template.Id);
    return mergeStructureAndContent(version);
  }

  /**
   * Merges structure from TemplateStructure__c and content from ContentVersion
   * into a complete template JSON for rendering
   */
  /**
   * Returns the fully merged template body (structure + content injected) for a
   * given TemplateVersion__c Id. Combines the structural skeleton from
   * TemplateStructure__c with actual content from ContentVersion.
   *
   * @param versionId  Id of the TemplateVersion__c record
   * @return           Merged template JSON string
   */
  @AuraEnabled
  public static String getMergedTemplateBodyForVersion(Id versionId) {
    List<TemplateVersion__c> versions = [
      SELECT Id, TemplateStructure__c, ContentDocumentId__c
      FROM TemplateVersion__c
      WHERE Id = :versionId
      WITH USER_MODE
      LIMIT 1
    ];
    if (versions.isEmpty()) {
      return null;
    }
    return mergeStructureAndContent(versions[0]);
  }

  /**
   * Reconstructs a dataSource map from TemplateDataSource__c records.
   * This is the authoritative source — not the embedded JSON in TemplateStructure__c.
   */
  private static Map<String, Object> buildDataSourceFromTDS(
    List<TemplateDataSource__c> tdsList
  ) {
    String primaryObject = '';
    List<Object> primaryFields = new List<Object>();
    List<Object> relatedSources = new List<Object>();
    String primaryTag = '';
    String primaryFilterClause = '';
    String primaryOrderByClause = '';
    Decimal primaryLimitClause = null;

    for (TemplateDataSource__c tds : tdsList) {
      List<String> rawPaths = String.isNotBlank(tds.Fields__c)
        ? tds.Fields__c.split(',')
        : new List<String>();

      if (tds.Role__c == 'Primary') {
        primaryObject = tds.PrimaryObject__c != null
          ? tds.PrimaryObject__c
          : '';
        primaryTag = tds.Alias__c != null ? tds.Alias__c : '';
        primaryFilterClause = tds.FilterClause__c != null
          ? tds.FilterClause__c
          : '';
        primaryOrderByClause = tds.OrderBy__c != null ? tds.OrderBy__c : '';
        primaryLimitClause = tds.LimitClause__c;
        for (String path : rawPaths) {
          String p = path.trim();
          if (String.isNotBlank(p)) {
            primaryFields.add(
              new Map<String, Object>{ 'path' => p, 'alias' => p }
            );
          }
        }
      } else {
        List<Object> relatedFields = new List<Object>();
        for (String path : rawPaths) {
          String p = path.trim();
          if (String.isNotBlank(p)) {
            relatedFields.add(p);
          }
        }
        Map<String, Object> relatedRow = new Map<String, Object>{
          'label' => tds.Alias__c != null ? tds.Alias__c : '',
          'tag' => tds.Alias__c != null ? tds.Alias__c : '',
          'relationshipName' => tds.RelationshipName__c != null
            ? tds.RelationshipName__c
            : '',
          'childObject' => tds.PrimaryObject__c != null
            ? tds.PrimaryObject__c
            : '',
          'role' => tds.Role__c != null ? tds.Role__c : '',
          'filterClause' => tds.FilterClause__c,
          'orderByClause' => tds.OrderBy__c,
          'limitClause' => tds.LimitClause__c,
          'fields' => relatedFields
        };
        if (tds.ParentAlias__c != null) {
          relatedRow.put('parentAlias', tds.ParentAlias__c);
        }
        relatedSources.add(relatedRow);
      }
    }

    Map<String, Object> result = new Map<String, Object>{
      'primaryObject' => primaryObject,
      'primaryFields' => primaryFields,
      'relatedSources' => relatedSources
    };
    if (String.isNotBlank(primaryTag)) {
      result.put('primaryTag', primaryTag);
    }
    if (String.isNotBlank(primaryFilterClause)) {
      result.put('primaryFilterClause', primaryFilterClause);
    }
    if (String.isNotBlank(primaryOrderByClause)) {
      result.put('primaryOrderByClause', primaryOrderByClause);
    }
    if (primaryLimitClause != null) {
      result.put('primaryLimitClause', primaryLimitClause);
    }
    return result;
  }

  private static String mergeStructureAndContent(TemplateVersion__c version) {
    // Get structure from TemplateStructure__c field
    String structureJson = version.TemplateStructure__c;
    if (String.isBlank(structureJson)) {
      // Fallback to legacy mode: all content in ContentVersion
      if (String.isNotBlank(version.ContentDocumentId__c)) {
        ContentVersion contentVersion = getLatestContentVersion(
          version.ContentDocumentId__c
        );
        return contentVersion.VersionData.toString();
      }
      throw new AuraHandledException(
        'Template has no structure or content defined.'
      );
    }

    // Get content from ContentVersion
    Map<String, Object> contentMap = new Map<String, Object>();
    if (String.isNotBlank(version.ContentDocumentId__c)) {
      ContentVersion contentVersion = getLatestContentVersion(
        version.ContentDocumentId__c
      );
      String contentJson = contentVersion.VersionData.toString();
      contentMap = (Map<String, Object>) JSON.deserializeUntyped(contentJson);
    }

    // Parse structure and inject content values
    Map<String, Object> structure = (Map<String, Object>) JSON.deserializeUntyped(
      structureJson
    );
    // Strip any legacy embedded dataSource — TDS is the authoritative source.
    structure.remove('dataSource');
    if (structure.containsKey('nodes')) {
      List<Object> nodes = (List<Object>) structure.get('nodes');
      injectContentIntoNodes(nodes, contentMap);
    }

    // Always rebuild dataSource from TemplateDataSource__c records — they are
    // the authoritative source and are kept in sync by syncTemplateDataSources.
    // This ensures we never return stale field lists embedded in the structure.
    if (version.Id != null) {
      List<TemplateDataSource__c> tdsList = [
        SELECT
          Role__c,
          PrimaryObject__c,
          Fields__c,
          RelationshipName__c,
          Alias__c,
          FilterClause__c,
          OrderBy__c,
          LimitClause__c,
          ExecutionOrder__c,
          ParentAlias__c
        FROM TemplateDataSource__c
        WHERE TemplateVersion__c = :version.Id AND IsActive__c = TRUE
        WITH USER_MODE
        ORDER BY ExecutionOrder__c ASC NULLS LAST
      ];
      if (!tdsList.isEmpty()) {
        structure.put('dataSource', buildDataSourceFromTDS(tdsList));
      }
    }

    return JSON.serialize(structure);
  }

  /**
   * Recursively injects content values into nodes by replacing contentRef with value
   */
  private static void injectContentIntoNodes(
    List<Object> nodes,
    Map<String, Object> contentMap
  ) {
    if (nodes == null)
      return;

    for (Object nodeObj : nodes) {
      Map<String, Object> node = (Map<String, Object>) nodeObj;

      // Replace contentRef with actual value from content map
      if (node.containsKey('contentRef')) {
        String contentRef = (String) node.get('contentRef');
        if (contentMap.containsKey(contentRef)) {
          node.put('value', contentMap.get(contentRef));
        }
        node.remove('contentRef');
      }

      // Recursively process children
      if (node.containsKey('children')) {
        List<Object> children = (List<Object>) node.get('children');
        injectContentIntoNodes(children, contentMap);
      }
    }
  }

  @AuraEnabled
  public static Id uploadTemplate(
    String templateKey,
    String fileName,
    String htmlContent,
    String contentType,
    String description,
    String environmentTag
  ) {
    return uploadTemplate(
      templateKey,
      fileName,
      htmlContent,
      contentType,
      description,
      environmentTag,
      true
    );
  }

  public static Id uploadTemplate(
    String templateKey,
    String fileName,
    String htmlContent,
    String contentType,
    String description,
    String environmentTag,
    Boolean activateVersion
  ) {
    validateTemplateKey(templateKey);
    validateHtmlUpload(fileName, htmlContent, contentType);

    Template__c template = getTemplateOrThrow(templateKey);
    if (template.IsLocked__c) {
      throw new AuraHandledException(
        'Template is locked and cannot be modified: ' + templateKey
      );
    }

    // Separate structure and content from the template JSON
    Map<String, Object> templateJson = (Map<String, Object>) JSON.deserializeUntyped(
      htmlContent
    );
    Map<String, Object> normalizedDataSource = extractAndNormalizeDataSource(
      templateJson
    );
    // dataSource is stored exclusively in TemplateDataSource__c records.
    // Do NOT embed it in TemplateStructure__c — TDS is the authoritative source.
    templateJson.remove('dataSource');
    Map<String, Object> contentMap = new Map<String, Object>();
    Integer contentRefCounter = 0;

    // Extract nodes and separate content from structure
    if (templateJson.containsKey('nodes')) {
      List<Object> nodes = (List<Object>) templateJson.get('nodes');
      contentRefCounter = extractContentFromNodes(
        nodes,
        contentMap,
        contentRefCounter
      );
    }

    // Structure JSON contains only nodes (dataSource stripped above)
    String structureJson = JSON.serialize(templateJson);

    // Content JSON contains the actual text values keyed by contentRef
    String contentJson = JSON.serialize(contentMap);

    ContentVersion version = new ContentVersion();
    version.Title = nextVersionTitle(templateKey);
    version.PathOnClient = normalizeFileName(fileName, templateKey)
      .replace('.html', '.json');
    version.VersionData = Blob.valueOf(contentJson);
    version.IsMajorVersion = true;
    insert as user version;

    ContentVersion insertedVersion = [
      SELECT Id, ContentDocumentId
      FROM ContentVersion
      WHERE Id = :version.Id
      WITH USER_MODE
      LIMIT 1
    ];

    // Deactivate any existing versions for this template
    List<TemplateVersion__c> existingVersions = [
      SELECT Id, IsActive__c
      FROM TemplateVersion__c
      WHERE Template__c = :template.Id AND IsActive__c = TRUE
      WITH USER_MODE
    ];
    for (TemplateVersion__c existing : existingVersions) {
      existing.IsActive__c = false;
    }
    if (!existingVersions.isEmpty()) {
      update as system existingVersions;
    }

    TemplateVersion__c newVersion = new TemplateVersion__c(
      Template__c = template.Id,
      TemplateStructure__c = structureJson,
      ContentDocumentId__c = String.valueOf(insertedVersion.ContentDocumentId),
      IsActive__c = false,
      Description__c = description,
      EnvironmentTag__c = environmentTag
    );
    insert as system newVersion;

    String normalizedPrimaryObject = asTrimmedString(
      normalizedDataSource.get('primaryObject')
    );
    if (String.isNotBlank(normalizedPrimaryObject)) {
      syncTemplateDataSources(newVersion.Id, normalizedDataSource);
    }

    if (activateVersion) {
      newVersion.IsActive__c = true;
      update as system newVersion;
    }

    invalidateTemplateCache(templateKey);
    return newVersion.Id;
  }

  @AuraEnabled(cacheable=true)
  public static String exportTemplate(String templateKey) {
    validateTemplateKey(templateKey);

    Template__c template = getTemplateOrThrow(templateKey);
    TemplateVersion__c version = getActiveTemplateVersionOrThrow(template.Id);

    // Merge structure and content for export
    String mergedContent = mergeStructureAndContent(version);

    Map<String, Object> payload = new Map<String, Object>();
    payload.put('templateKey', templateKey);
    payload.put('templateType', template.TemplateType__c);
    payload.put('htmlContent', mergedContent);
    payload.put('versionLabel', nextVersionTitle(templateKey));

    return JSON.serialize(payload);
  }

  @AuraEnabled
  public static Id importTemplate(String payloadJson) {
    if (String.isBlank(payloadJson)) {
      throw new AuraHandledException('Import payload is required.');
    }

    Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(
      payloadJson
    );

    String templateKey = (String) payload.get('templateKey');
    String htmlContent = (String) payload.get('htmlContent');
    String versionLabel = (String) payload.get('versionLabel');

    String fileName = String.isBlank(versionLabel)
      ? templateKey + '.html'
      : versionLabel + '.html';

    return uploadTemplate(
      templateKey,
      fileName,
      htmlContent,
      'text/html',
      'Imported template',
      'IMPORT'
    );
  }

  @AuraEnabled
  public static Id saveTemplate(
    String templateKey,
    String label,
    String templateType,
    String category,
    String description,
    String recordScope,
    String htmlContent,
    String environmentTag,
    Id targetVersionId
  ) {
    validateTemplateKey(templateKey);

    if (String.isBlank(label)) {
      throw new AuraHandledException('Template name is required.');
    }

    if (String.isBlank(htmlContent)) {
      throw new AuraHandledException('Template content is required.');
    }

    if (Blob.valueOf(htmlContent).size() > MAX_TEMPLATE_SIZE_BYTES) {
      throw new AuraHandledException(
        'Template exceeds maximum allowed size of 1MB.'
      );
    }

    SaveModeContext modeContext = parseSaveModeContext(environmentTag);
    String saveMode = modeContext.saveMode;
    Boolean activateAfterSave = modeContext.activateAfterSave;
    String resolvedEnvironmentTag = modeContext.environmentTag;
    String normalizedTemplateType = String.isBlank(templateType)
      ? ''
      : templateType;
    if (String.isBlank(category)) {
      throw new AuraHandledException('Template category is required.');
    }
    String normalizedCategory = category;
    String normalizedRecordScope = String.isBlank(recordScope)
      ? 'Single'
      : recordScope;
    String normalizedDescription = String.isBlank(description)
      ? ''
      : description;

    // Step 1: Get or create Template__c record
    List<Template__c> existing = [
      SELECT
        Id,
        TemplateKey__c,
        Label__c,
        TemplateType__c,
        Category__c,
        RecordScope__c,
        Description__c,
        IsSystem__c,
        IsLocked__c,
        IsActive__c
      FROM Template__c
      WHERE TemplateKey__c = :templateKey
      WITH USER_MODE
      LIMIT 1
    ];

    Template__c template;
    Boolean isNewTemplate = false;
    if (!existing.isEmpty()) {
      template = existing[0];

      if (template.IsLocked__c) {
        throw new AuraHandledException(
          'Template is locked and cannot be modified: ' + templateKey
        );
      }

      Boolean updateTemplate = false;
      if (template.Label__c != label) {
        template.Label__c = label;
        updateTemplate = true;
      }
      if (template.TemplateType__c != normalizedTemplateType) {
        template.TemplateType__c = normalizedTemplateType;
        updateTemplate = true;
      }
      if (template.Category__c != normalizedCategory) {
        template.Category__c = normalizedCategory;
        updateTemplate = true;
      }
      if (template.Description__c != normalizedDescription) {
        template.Description__c = normalizedDescription;
        updateTemplate = true;
      }
      if (template.RecordScope__c != normalizedRecordScope) {
        template.RecordScope__c = normalizedRecordScope;
        updateTemplate = true;
      }
      if (updateTemplate) {
        update as system template;
      }
    } else {
      isNewTemplate = true;

      List<Template__c> duplicateNameCategory = [
        SELECT Id
        FROM Template__c
        WHERE Label__c = :label AND Category__c = :normalizedCategory
        WITH USER_MODE
        LIMIT 1
      ];
      if (!duplicateNameCategory.isEmpty()) {
        throw new AuraHandledException(
          'A template with name "' +
            label +
            '" already exists for category "' +
            normalizedCategory +
            '". Choose a different category or template name.'
        );
      }

      // Create new Template__c record
      template = new Template__c(
        TemplateKey__c = templateKey,
        Label__c = label,
        TemplateType__c = normalizedTemplateType,
        Category__c = normalizedCategory,
        Description__c = normalizedDescription,
        RecordScope__c = normalizedRecordScope,
        IsActive__c = false,
        IsSystem__c = false,
        IsLocked__c = false
      );
      insert as system template;
    }

    // Step 2: Separate structure and content from the template JSON
    Map<String, Object> templateJson = (Map<String, Object>) JSON.deserializeUntyped(
      htmlContent
    );
    Map<String, Object> normalizedDataSource = extractAndNormalizeDataSource(
      templateJson
    );
    // dataSource is stored exclusively in TemplateDataSource__c records.
    // Do NOT embed it in TemplateStructure__c — TDS is the authoritative source.
    templateJson.remove('dataSource');

    Map<String, Object> contentMap = new Map<String, Object>();
    Integer contentRefCounter = 0;

    // Extract nodes and separate content from structure
    if (templateJson.containsKey('nodes')) {
      List<Object> nodes = (List<Object>) templateJson.get('nodes');
      contentRefCounter = extractContentFromNodes(
        nodes,
        contentMap,
        contentRefCounter
      );
    }

    // Structure JSON contains nodes with contentRefs instead of values
    String structureJson = JSON.serialize(templateJson);

    // Content JSON contains the actual text values keyed by contentRef
    String contentJson = JSON.serialize(contentMap);

    // Step 3: If requested, update selected/current version in-place.
    if (!isNewTemplate && saveMode == SAVE_MODE_UPDATE_CURRENT) {
      TemplateVersion__c targetVersion = null;

      if (targetVersionId != null) {
        List<TemplateVersion__c> requestedVersions = [
          SELECT Id, ContentDocumentId__c, IsActive__c
          FROM TemplateVersion__c
          WHERE Id = :targetVersionId AND Template__c = :template.Id
          WITH USER_MODE
          LIMIT 1
        ];
        if (!requestedVersions.isEmpty()) {
          targetVersion = requestedVersions[0];
        }
      }

      if (targetVersion == null) {
        List<TemplateVersion__c> activeVersions = [
          SELECT Id, ContentDocumentId__c, IsActive__c
          FROM TemplateVersion__c
          WHERE Template__c = :template.Id AND IsActive__c = TRUE
          WITH USER_MODE
          ORDER BY CreatedDate DESC
          LIMIT 1
        ];
        if (!activeVersions.isEmpty()) {
          targetVersion = activeVersions[0];
        }
      }

      if (
        targetVersion != null &&
        String.isNotBlank(targetVersion.ContentDocumentId__c)
      ) {
        Id existingDocId = null;

        try {
          existingDocId = Id.valueOf(targetVersion.ContentDocumentId__c);
        } catch (Exception e) {
          System.debug(
            LoggingLevel.WARN,
            'TemplateService: Invalid ContentDocumentId__c value "' +
              targetVersion.ContentDocumentId__c +
              '", treating as new document'
          );
          existingDocId = null;
        }

        if (existingDocId != null) {
          ContentVersion contentVer = new ContentVersion(
            Title = nextVersionTitle(templateKey),
            PathOnClient = templateKey + '.json',
            VersionData = Blob.valueOf(contentJson),
            ContentDocumentId = existingDocId,
            IsMajorVersion = true
          );
          insert as user contentVer;

          targetVersion.TemplateStructure__c = structureJson;
          targetVersion.Description__c = normalizedDescription;
          targetVersion.EnvironmentTag__c = resolvedEnvironmentTag;
          update as system targetVersion;

          syncTemplateDataSources(targetVersion.Id, normalizedDataSource);

          // When user chooses "Update Current" + "Save and Activate" on an
          // inactive version, switch active flag after content+datasource updates.
          if (activateAfterSave && !targetVersion.IsActive__c) {
            List<TemplateVersion__c> otherActiveVersions = [
              SELECT Id, IsActive__c
              FROM TemplateVersion__c
              WHERE
                Template__c = :template.Id
                AND IsActive__c = TRUE
                AND Id != :targetVersion.Id
              WITH USER_MODE
            ];
            for (TemplateVersion__c activeVer : otherActiveVersions) {
              activeVer.IsActive__c = false;
            }
            if (!otherActiveVersions.isEmpty()) {
              update as system otherActiveVersions;
            }

            targetVersion.IsActive__c = true;
            update as system targetVersion;
          }

          invalidateTemplateCache(templateKey);
          return targetVersion.Id;
        }
      }
    }

    // Step 4: Create ContentVersion (the content values)
    ContentVersion contentVer = new ContentVersion();
    contentVer.Title = nextVersionTitle(templateKey);
    contentVer.PathOnClient = templateKey + '.json';
    contentVer.VersionData = Blob.valueOf(contentJson);
    contentVer.IsMajorVersion = true;
    insert as user contentVer;

    ContentVersion insertedContentVer = [
      SELECT Id, ContentDocumentId
      FROM ContentVersion
      WHERE Id = :contentVer.Id
      WITH USER_MODE
      LIMIT 1
    ];

    Boolean shouldActivateNewVersion = !isNewTemplate && activateAfterSave;

    // Step 5: Create new version as inactive first so TemplateDataSource rows
    // can be inserted/updated under validation rules that block edits on active versions.
    TemplateVersion__c newVersion = new TemplateVersion__c(
      Template__c = template.Id,
      TemplateStructure__c = structureJson,
      ContentDocumentId__c = String.valueOf(
        insertedContentVer.ContentDocumentId
      ),
      IsActive__c = false,
      Description__c = normalizedDescription,
      EnvironmentTag__c = resolvedEnvironmentTag
    );
    insert as system newVersion;

    // Step 6: Sync TemplateDataSource rows while version is inactive.
    syncTemplateDataSources(newVersion.Id, normalizedDataSource);

    // Step 7: Activate the new version only when requested.
    if (shouldActivateNewVersion) {
      List<TemplateVersion__c> activeVersions = [
        SELECT Id, IsActive__c
        FROM TemplateVersion__c
        WHERE Template__c = :template.Id AND IsActive__c = TRUE
        WITH USER_MODE
      ];
      for (TemplateVersion__c activeVer : activeVersions) {
        activeVer.IsActive__c = false;
      }
      if (!activeVersions.isEmpty()) {
        update as system activeVersions;
      }

      newVersion.IsActive__c = true;
      update as system newVersion;
    }

    invalidateTemplateCache(templateKey);
    return newVersion.Id;
  }

  /**
   * Recursively extracts content values from nodes and replaces them with contentRefs.
   * Also pre-computes _css for nodes with a style object so the parser can skip
   * parseStyle() at render time via DocIntentStyle.fromCss().
   * Returns the updated contentRefCounter.
   */
  private static Integer extractContentFromNodes(
    List<Object> nodes,
    Map<String, Object> contentMap,
    Integer counter
  ) {
    if (nodes == null)
      return counter;

    for (Object nodeObj : nodes) {
      Map<String, Object> node = (Map<String, Object>) nodeObj;

      // Extract value and replace with contentRef
      if (node.containsKey('value')) {
        String contentRef = 'content-' + counter;
        contentMap.put(contentRef, node.get('value'));
        node.put('contentRef', contentRef);
        node.remove('value');
        counter++;
      }

      // Pre-compute CSS string for node-level style overrides so that the
      // parser can reconstruct a DocIntentStyle in O(1) without iterating props.
      // Skip nodes with spacing — spacing requires parseSpacing() and can't be
      // fully serialized to flat CSS here; those nodes use the parseStyle() path.
      if (node.containsKey('style') && !node.containsKey('_css')) {
        Map<String, Object> styleData = (Map<String, Object>) node.get('style');
        if (
          styleData != null &&
          !styleData.isEmpty() &&
          !styleData.containsKey('spacing')
        ) {
          String css = serializeStyleMap(styleData);
          if (String.isNotBlank(css)) {
            node.put('_css', css);
          }
        }
      }

      // Recursively process children
      if (node.containsKey('children')) {
        List<Object> children = (List<Object>) node.get('children');
        counter = extractContentFromNodes(children, contentMap, counter);
      }
    }

    return counter;
  }

  // Serializes a raw style map to a CSS inline string (key:value pairs joined by semicolons).
  // Mirrors parseStyle() behavior: converts boolean flags to their CSS equivalents.
  // Callers must not pass styleData containing 'spacing' — spacing requires parseSpacing()
  // and cannot be flattened here; only call this after checking !containsKey('spacing').
  private static String serializeStyleMap(Map<String, Object> styleData) {
    List<String> parts = new List<String>();
    for (String key : styleData.keySet()) {
      Object val = styleData.get(key);
      if (val == null || key == 'width-preset')
        continue;
      if (key == 'bold') {
        if ((Boolean) val == true)
          parts.add('font-weight:bold');
      } else if (key == 'italic') {
        if ((Boolean) val == true)
          parts.add('font-style:italic');
      } else if (key == 'underline') {
        if ((Boolean) val == true)
          parts.add('text-decoration:underline');
      } else if (key == 'strike') {
        if ((Boolean) val == true)
          parts.add('text-decoration:line-through');
      } else {
        parts.add(key + ':' + String.valueOf(val));
      }
    }
    return String.join(parts, ';');
  }

  @AuraEnabled
  public static void deleteTemplate(String templateKey) {
    validateTemplateKey(templateKey);

    Template__c template = getTemplateOrThrow(templateKey);
    if (template.IsSystem__c) {
      throw new AuraHandledException(
        'System templates cannot be deleted: ' + templateKey
      );
    }
    if (template.IsLocked__c) {
      throw new AuraHandledException(
        'Locked templates cannot be deleted: ' + templateKey
      );
    }

    List<TemplateVersion__c> versions = [
      SELECT Id
      FROM TemplateVersion__c
      WHERE Template__c = :template.Id
      WITH USER_MODE
    ];

    if (versions.isEmpty()) {
      throw new AuraHandledException(
        'No content exists for template: ' + templateKey
      );
    }

    delete as user versions;
    delete as user template;
    invalidateTemplateCache(templateKey);
  }

  @AuraEnabled
  public static void deleteTemplateById(Id templateId) {
    if (templateId == null) {
      throw new AuraHandledException('Template Id is required.');
    }

    List<Template__c> templates = [
      SELECT Id, TemplateKey__c, IsSystem__c, IsLocked__c
      FROM Template__c
      WHERE Id = :templateId
      WITH USER_MODE
      LIMIT 1
    ];

    if (templates.isEmpty()) {
      throw new AuraHandledException(
        'Template is not registered for Id: ' + String.valueOf(templateId)
      );
    }

    Template__c template = templates[0];
    if (template.IsSystem__c) {
      throw new AuraHandledException(
        'System templates cannot be deleted: ' + template.TemplateKey__c
      );
    }
    if (template.IsLocked__c) {
      throw new AuraHandledException(
        'Locked templates cannot be deleted: ' + template.TemplateKey__c
      );
    }

    List<TemplateVersion__c> versions = [
      SELECT Id
      FROM TemplateVersion__c
      WHERE Template__c = :template.Id
      WITH USER_MODE
    ];

    if (versions.isEmpty()) {
      throw new AuraHandledException(
        'No content exists for template: ' + template.TemplateKey__c
      );
    }

    delete as user versions;
    delete as user template;
    invalidateTemplateCache(template.TemplateKey__c);
  }

  @AuraEnabled
  public static void deactivateTemplate(Id templateId) {
    if (templateId == null) {
      throw new AuraHandledException('Template Id is required.');
    }

    List<Template__c> templates = [
      SELECT Id, TemplateKey__c, IsSystem__c, IsLocked__c, IsActive__c
      FROM Template__c
      WHERE Id = :templateId
      WITH USER_MODE
      LIMIT 1
    ];

    if (templates.isEmpty()) {
      throw new AuraHandledException(
        'Template not found: ' + String.valueOf(templateId)
      );
    }

    Template__c template = templates[0];
    if (template.IsSystem__c) {
      throw new AuraHandledException(
        'System templates cannot be deactivated: ' + template.TemplateKey__c
      );
    }
    if (template.IsLocked__c) {
      throw new AuraHandledException(
        'Locked templates cannot be deactivated: ' + template.TemplateKey__c
      );
    }
    if (!template.IsActive__c) {
      return;
    }

    // Deactivate all active versions first so the template has no active version
    // SYSTEM_MODE: must reach versions across ownership boundaries.
    List<TemplateVersion__c> activeVersions = [
      SELECT Id, IsActive__c
      FROM TemplateVersion__c
      WHERE Template__c = :templateId AND IsActive__c = TRUE
      WITH SYSTEM_MODE
    ];
    for (TemplateVersion__c v : activeVersions) {
      v.IsActive__c = false;
    }
    if (!activeVersions.isEmpty()) {
      update as system activeVersions;
    }

    template.IsActive__c = false;
    update as user template;
    invalidateTemplateCache(template.TemplateKey__c);
  }

  public static void invalidateTemplateCache(String templateKey) {
    if (String.isBlank(templateKey)) {
      return;
    }
    templateBodyCache.remove(templateKey);
  }

  public static void invalidateAllTemplateCache() {
    templateBodyCache.clear();
  }

  private static SaveModeContext parseSaveModeContext(String environmentTag) {
    SaveModeContext context = new SaveModeContext();
    String raw = String.isBlank(environmentTag)
      ? DEFAULT_ENVIRONMENT_TAG
      : environmentTag.trim();

    context.saveMode = SAVE_MODE_UPDATE_CURRENT;
    context.activateAfterSave = false;

    List<String> environmentParts = new List<String>();
    for (String segment : raw.split('\\|')) {
      String trimmed = segment == null ? '' : segment.trim();
      if (String.isBlank(trimmed)) {
        continue;
      }

      String token = trimmed.toUpperCase();
      if (token == SAVE_ACTION_CLONE_NEW_VERSION) {
        context.saveMode = SAVE_MODE_CLONE_NEW_VERSION;
        continue;
      }
      if (token == SAVE_ACTION_UPDATE_CURRENT) {
        context.saveMode = SAVE_MODE_UPDATE_CURRENT;
        continue;
      }
      if (token == SAVE_ACTION_ACTIVATE) {
        context.activateAfterSave = true;
        continue;
      }

      environmentParts.add(trimmed);
    }

    context.environmentTag = String.join(environmentParts, '|');

    if (String.isBlank(context.environmentTag)) {
      context.environmentTag = DEFAULT_ENVIRONMENT_TAG;
    }

    return context;
  }

  private static Map<String, Object> extractAndNormalizeDataSource(
    Map<String, Object> templateJson
  ) {
    Map<String, Object> raw = new Map<String, Object>();
    if (templateJson != null && templateJson.containsKey('dataSource')) {
      try {
        raw = (Map<String, Object>) templateJson.get('dataSource');
      } catch (Exception ignored) {
        raw = new Map<String, Object>();
      }
    }

    String normalizedPrimaryObject = asTrimmedString(raw.get('primaryObject'));
    String primaryTag = asTrimmedString(raw.get('primaryTag'));
    String primaryFilterClause = asTrimmedString(
      raw.get('primaryFilterClause')
    );
    String primaryOrderByClause = asTrimmedString(
      raw.get('primaryOrderByClause')
    );
    Decimal primaryLimitClause = normalizeLimitClause(
      raw.get('primaryLimitClause')
    );

    Map<String, Object> normalized = new Map<String, Object>{
      'primaryObject' => normalizedPrimaryObject,
      'primaryTag' => primaryTag,
      'primaryFilterClause' => primaryFilterClause,
      'primaryOrderByClause' => primaryOrderByClause,
      'primaryLimitClause' => primaryLimitClause,
      'primaryFields' => new List<Object>(),
      'relatedSources' => new List<Object>()
    };

    List<Object> primaryFields = new List<Object>();
    try {
      primaryFields = (List<Object>) raw.get('primaryFields');
    } catch (Exception ignored) {
      primaryFields = new List<Object>();
    }
    if (primaryFields == null) {
      primaryFields = new List<Object>();
    }

    List<Object> normalizedPrimaryFields = new List<Object>();
    for (Object fieldObj : primaryFields) {
      String path = '';
      String alias = '';

      if (fieldObj instanceof String) {
        path = ((String) fieldObj).trim();
        alias = path;
      } else {
        try {
          Map<String, Object> fieldMap = (Map<String, Object>) fieldObj;
          path = asTrimmedString(fieldMap.get('path'));
          alias = asTrimmedString(fieldMap.get('alias'));
        } catch (Exception ignored) {
          path = '';
          alias = '';
        }
      }

      if (String.isBlank(path)) {
        continue;
      }
      if (String.isBlank(alias)) {
        alias = path;
      }

      normalizedPrimaryFields.add(
        new Map<String, Object>{ 'path' => path, 'alias' => alias }
      );
    }
    normalized.put('primaryFields', normalizedPrimaryFields);

    List<Object> relatedSources = new List<Object>();
    try {
      relatedSources = (List<Object>) raw.get('relatedSources');
    } catch (Exception ignored) {
      relatedSources = new List<Object>();
    }
    if (relatedSources == null) {
      relatedSources = new List<Object>();
    }

    List<Object> normalizedRelated = new List<Object>();
    for (Object relatedObj : relatedSources) {
      Map<String, Object> related;
      try {
        related = (Map<String, Object>) relatedObj;
      } catch (Exception ignored) {
        continue;
      }

      String relationshipName = asTrimmedString(
        related.get('relationshipName')
      );
      String role = normalizeTemplateDataSourceRole(
        asTrimmedString(related.get('role')),
        relationshipName
      );

      if (role == 'ChildQuery' && String.isBlank(relationshipName)) {
        continue;
      }
      if (role == 'ParentLookup' && String.isBlank(relationshipName)) {
        continue;
      }
      if (role == 'NestedChild' && String.isBlank(relationshipName)) {
        continue;
      }

      String label = asTrimmedString(related.get('label'));
      if (String.isBlank(label)) {
        label = String.isNotBlank(relationshipName)
          ? relationshipName
          : asTrimmedString(related.get('childObject'));
      }

      List<String> fieldPaths = normalizeFieldList(related.get('fields'));
      Decimal limitClause = normalizeLimitClause(related.get('limitClause'));
      String filterClause = asTrimmedString(related.get('filterClause'));
      String orderByClause = asTrimmedString(related.get('orderByClause'));
      String relatedTag = asTrimmedString(related.get('tag'));
      String explicitChildObject = asTrimmedString(related.get('childObject'));

      String resolvedChildObject = '';
      if (role == 'ChildQuery') {
        resolvedChildObject = resolveChildObjectApiName(
          normalizedPrimaryObject,
          relationshipName,
          explicitChildObject
        );
      } else {
        resolvedChildObject = explicitChildObject;
      }

      if (String.isBlank(resolvedChildObject)) {
        continue;
      }

      Map<String, Object> normalizedRelatedRow = new Map<String, Object>{
        'label' => label,
        'tag' => relatedTag,
        'relationshipName' => relationshipName,
        'fields' => fieldPaths,
        'childObject' => resolvedChildObject,
        'role' => role
      };
      if (String.isNotBlank(filterClause)) {
        normalizedRelatedRow.put('filterClause', filterClause);
      }
      if (String.isNotBlank(orderByClause)) {
        normalizedRelatedRow.put('orderByClause', orderByClause);
      }
      if (limitClause != null && limitClause > 0) {
        normalizedRelatedRow.put('limitClause', limitClause);
      }
      if (role == 'NestedChild') {
        String parentAlias = asTrimmedString(related.get('parentAlias'));
        if (String.isNotBlank(parentAlias)) {
          normalizedRelatedRow.put('parentAlias', parentAlias);
        }
      }

      normalizedRelated.add(normalizedRelatedRow);
    }
    normalized.put('relatedSources', normalizedRelated);

    return normalized;
  }

  private static List<String> normalizeFieldList(Object rawFields) {
    List<String> result = new List<String>();
    List<Object> input = new List<Object>();

    if (rawFields == null) {
      return result;
    }

    try {
      input = (List<Object>) rawFields;
    } catch (Exception ignored) {
      input = new List<Object>();
    }

    for (Object fieldObj : input) {
      String value = asTrimmedString(fieldObj);
      if (String.isNotBlank(value)) {
        result.add(value);
      }
    }

    return result;
  }

  private static Decimal normalizeLimitClause(Object rawLimit) {
    if (rawLimit == null) {
      return null;
    }

    try {
      Decimal parsed = Decimal.valueOf(String.valueOf(rawLimit));
      return parsed > 0 ? parsed : null;
    } catch (Exception ignored) {
      return null;
    }
  }

  private static String truncateString(String value, Integer maxLength) {
    if (String.isBlank(value) || maxLength == null || maxLength <= 0) {
      return value;
    }
    String trimmed = value.trim();
    return trimmed.length() > maxLength
      ? trimmed.substring(0, maxLength)
      : trimmed;
  }

  private static String joinDistinctCsv(List<String> values) {
    if (values == null || values.isEmpty()) {
      return '';
    }

    Set<String> seen = new Set<String>();
    List<String> output = new List<String>();
    for (String value : values) {
      if (String.isBlank(value)) {
        continue;
      }
      String trimmed = value.trim();
      if (String.isBlank(trimmed) || seen.contains(trimmed)) {
        continue;
      }
      seen.add(trimmed);
      output.add(trimmed);
    }

    return String.join(output, ',');
  }

  private static void syncTemplateDataSources(
    Id versionId,
    Map<String, Object> dataSourceConfig
  ) {
    if (versionId == null) {
      return;
    }

    String primaryObject = asTrimmedString(
      dataSourceConfig.get('primaryObject')
    );
    if (String.isBlank(primaryObject)) {
      throw new AuraHandledException('Primary object is required.');
    }

    List<Object> primaryFieldsRaw;
    try {
      primaryFieldsRaw = (List<Object>) dataSourceConfig.get('primaryFields');
    } catch (Exception ignored) {
      primaryFieldsRaw = new List<Object>();
    }

    List<String> primaryFieldPaths = new List<String>();
    for (Object fieldObj : primaryFieldsRaw) {
      if (fieldObj instanceof String) {
        String path = asTrimmedString(fieldObj);
        if (String.isNotBlank(path)) {
          primaryFieldPaths.add(path);
        }
        continue;
      }

      Map<String, Object> fieldMap;
      try {
        fieldMap = (Map<String, Object>) fieldObj;
      } catch (Exception ignored) {
        fieldMap = null;
      }

      if (fieldMap == null) {
        continue;
      }

      String path = asTrimmedString(fieldMap.get('path'));
      if (String.isNotBlank(path)) {
        primaryFieldPaths.add(path);
      }
    }

    String primaryTag = asTrimmedString(dataSourceConfig.get('primaryTag'));
    String primaryFilterClause = asTrimmedString(
      dataSourceConfig.get('primaryFilterClause')
    );
    String primaryOrderByClause = asTrimmedString(
      dataSourceConfig.get('primaryOrderByClause')
    );
    Decimal primaryLimitClause = normalizeLimitClause(
      dataSourceConfig.get('primaryLimitClause')
    );

    List<TemplateDataSource__c> desiredRows = new List<TemplateDataSource__c>();
    Integer executionOrder = 1;

    // Primary row is mandatory and stored directly on TemplateDataSource__c.
    String primaryAlias = String.isNotBlank(primaryTag)
      ? truncateString(primaryTag, 80)
      : truncateString(primaryObject, 80);
    desiredRows.add(
      new TemplateDataSource__c(
        Alias__c = primaryAlias,
        Role__c = 'Primary',
        PrimaryObject__c = primaryObject,
        Fields__c = joinDistinctCsv(primaryFieldPaths),
        FilterClause__c = String.isNotBlank(primaryFilterClause)
          ? primaryFilterClause
          : null,
        OrderBy__c = String.isNotBlank(primaryOrderByClause)
          ? primaryOrderByClause
          : null,
        LimitClause__c = primaryLimitClause,
        ExecutionOrder__c = executionOrder,
        IsActive__c = true
      )
    );
    executionOrder++;

    List<Object> relatedSources;
    try {
      relatedSources = (List<Object>) dataSourceConfig.get('relatedSources');
    } catch (Exception ignored) {
      relatedSources = new List<Object>();
    }

    for (Object relatedObj : relatedSources) {
      Map<String, Object> related;
      try {
        related = (Map<String, Object>) relatedObj;
      } catch (Exception ignored) {
        continue;
      }

      String relationshipName = asTrimmedString(
        related.get('relationshipName')
      );
      String role = normalizeTemplateDataSourceRole(
        asTrimmedString(related.get('role')),
        relationshipName
      );

      if (
        (role == 'ChildQuery' ||
        role == 'ParentLookup' ||
        role == 'NestedChild') && String.isBlank(relationshipName)
      ) {
        continue;
      }

      String childObject = asTrimmedString(related.get('childObject'));
      if (role == 'ChildQuery') {
        childObject = resolveChildObjectApiName(
          primaryObject,
          relationshipName,
          childObject
        );
      }
      if (String.isBlank(childObject)) {
        continue;
      }

      String relTag = asTrimmedString(related.get('tag'));
      String alias = String.isNotBlank(relTag)
        ? relTag
        : asTrimmedString(related.get('label'));
      if (String.isBlank(alias)) {
        alias = String.isNotBlank(relationshipName)
          ? relationshipName
          : childObject;
      }

      List<String> relatedFieldPaths = normalizeFieldList(
        related.get('fields')
      );
      Decimal limitClause = normalizeLimitClause(related.get('limitClause'));
      String filterClause = asTrimmedString(related.get('filterClause'));
      String orderByClause = asTrimmedString(related.get('orderByClause'));

      String parentAlias = role == 'NestedChild'
        ? asTrimmedString(related.get('parentAlias'))
        : null;
      TemplateDataSource__c row = new TemplateDataSource__c(
        Alias__c = truncateString(alias, 80),
        Role__c = role,
        PrimaryObject__c = childObject,
        Fields__c = joinDistinctCsv(relatedFieldPaths),
        RelationshipName__c = String.isNotBlank(relationshipName)
          ? truncateString(relationshipName, 80)
          : null,
        ParentAlias__c = String.isNotBlank(parentAlias)
          ? truncateString(parentAlias, 255)
          : null,
        FilterClause__c = String.isNotBlank(filterClause) ? filterClause : null,
        OrderBy__c = String.isNotBlank(orderByClause) ? orderByClause : null,
        LimitClause__c = limitClause,
        ExecutionOrder__c = executionOrder,
        IsActive__c = true
      );
      desiredRows.add(row);
      executionOrder++;
    }

    List<TemplateDataSource__c> existingRows = [
      SELECT
        Id,
        Alias__c,
        Role__c,
        PrimaryObject__c,
        Fields__c,
        RelationshipName__c,
        ParentAlias__c,
        FilterClause__c,
        OrderBy__c,
        LimitClause__c,
        ExecutionOrder__c,
        IsActive__c
      FROM TemplateDataSource__c
      WHERE TemplateVersion__c = :versionId
      WITH SYSTEM_MODE
    ];

    Map<String, TemplateDataSource__c> existingByKey = new Map<String, TemplateDataSource__c>();
    List<TemplateDataSource__c> duplicateExisting = new List<TemplateDataSource__c>();
    for (TemplateDataSource__c existing : existingRows) {
      String key = buildTemplateDataSourceKey(
        existing.Role__c,
        existing.RelationshipName__c,
        existing.PrimaryObject__c
      );
      if (existingByKey.containsKey(key)) {
        duplicateExisting.add(existing);
      } else {
        existingByKey.put(key, existing);
      }
    }

    List<TemplateDataSource__c> toInsert = new List<TemplateDataSource__c>();
    List<TemplateDataSource__c> toUpdate = new List<TemplateDataSource__c>();

    for (TemplateDataSource__c desired : desiredRows) {
      String key = buildTemplateDataSourceKey(
        desired.Role__c,
        desired.RelationshipName__c,
        desired.PrimaryObject__c
      );

      if (existingByKey.containsKey(key)) {
        TemplateDataSource__c target = existingByKey.get(key);
        target.Alias__c = desired.Alias__c;
        target.Role__c = desired.Role__c;
        target.PrimaryObject__c = desired.PrimaryObject__c;
        target.Fields__c = desired.Fields__c;
        target.RelationshipName__c = desired.RelationshipName__c;
        target.ParentAlias__c = desired.ParentAlias__c;
        target.FilterClause__c = desired.FilterClause__c;
        target.OrderBy__c = desired.OrderBy__c;
        target.LimitClause__c = desired.LimitClause__c;
        target.ExecutionOrder__c = desired.ExecutionOrder__c;
        target.IsActive__c = true;
        toUpdate.add(target);
        existingByKey.remove(key);
      } else {
        desired.TemplateVersion__c = versionId;
        toInsert.add(desired);
      }
    }

    List<TemplateDataSource__c> toDelete = new List<TemplateDataSource__c>();
    toDelete.addAll(existingByKey.values());
    toDelete.addAll(duplicateExisting);

    if (!toDelete.isEmpty()) {
      delete as system toDelete;
    }
    if (!toUpdate.isEmpty()) {
      update as system toUpdate;
    }
    if (!toInsert.isEmpty()) {
      insert as system toInsert;
    }
  }

  private static String buildTemplateDataSourceKey(
    String role,
    String relationshipName,
    String primaryObject
  ) {
    String safeRole = String.isBlank(role) ? '' : role.trim();
    if (safeRole == 'Primary') {
      return 'PRIMARY';
    }

    return (safeRole.toLowerCase() +
    '|' +
    (String.isBlank(relationshipName)
      ? ''
      : relationshipName.trim().toLowerCase()) +
    '|' +
    (String.isBlank(primaryObject) ? '' : primaryObject.trim().toLowerCase()));
  }

  private static String asTrimmedString(Object value) {
    if (value == null) {
      return '';
    }

    String text = String.valueOf(value);
    return String.isBlank(text) ? '' : text.trim();
  }

  private static String normalizeTemplateDataSourceRole(
    String role,
    String relationshipName
  ) {
    String normalized = String.isBlank(role) ? '' : role.trim().toLowerCase();

    if (normalized == 'primary') {
      return 'Primary';
    }
    if (
      normalized == 'child' ||
      normalized == 'childquery' ||
      normalized == 'child query'
    ) {
      return 'ChildQuery';
    }
    if (
      normalized == 'parent' ||
      normalized == 'parentlookup' ||
      normalized == 'parent lookup'
    ) {
      return 'ParentLookup';
    }
    if (normalized == 'unrelated') {
      return 'Unrelated';
    }
    if (normalized == 'nestedchild' || normalized == 'nested child') {
      return 'NestedChild';
    }

    // Backward compatibility: rows with relationshipName but no explicit role were child queries.
    if (String.isNotBlank(relationshipName)) {
      return 'ChildQuery';
    }

    return 'Unrelated';
  }

  private static String resolveChildObjectApiName(
    String primaryObject,
    String relationshipName,
    String explicitChildObject
  ) {
    if (String.isNotBlank(explicitChildObject)) {
      return explicitChildObject.trim();
    }

    if (String.isBlank(primaryObject) || String.isBlank(relationshipName)) {
      return relationshipName;
    }

    try {
      Map<String, Schema.SObjectType> globalDescribe = Schema.getGlobalDescribe();
      Schema.SObjectType parentType = globalDescribe.get(primaryObject);
      if (parentType == null) {
        return relationshipName;
      }

      for (
        Schema.ChildRelationship rel : parentType.getDescribe()
          .getChildRelationships()
      ) {
        if (
          rel.getRelationshipName() == relationshipName &&
          rel.getChildSObject() != null
        ) {
          return rel.getChildSObject().getDescribe().getName();
        }
      }
    } catch (Exception ignored) {
      // Fallback below keeps behavior deterministic even if describe fails.
    }

    return relationshipName;
  }

  private static Template__c getTemplateOrThrow(String templateKey) {
    List<Template__c> templates = [
      SELECT
        Id,
        TemplateKey__c,
        Label__c,
        TemplateType__c,
        IsSystem__c,
        IsLocked__c,
        IsActive__c
      FROM Template__c
      WHERE TemplateKey__c = :templateKey
      WITH USER_MODE
      LIMIT 1
    ];

    if (templates.isEmpty()) {
      throw new AuraHandledException(
        'Template key is not registered: ' + templateKey
      );
    }

    return templates[0];
  }

  private static TemplateVersion__c getActiveTemplateVersionOrThrow(
    Id templateId
  ) {
    List<TemplateVersion__c> versions = [
      SELECT
        Id,
        Template__c,
        ContentDocumentId__c,
        TemplateStructure__c,
        IsActive__c
      FROM TemplateVersion__c
      WHERE Template__c = :templateId AND IsActive__c = TRUE
      WITH USER_MODE
      LIMIT 1
    ];

    if (versions.isEmpty()) {
      throw new AuraHandledException(
        'No active template version found for template ID: ' + templateId
      );
    }

    // Template must have either TemplateStructure__c or ContentDocumentId__c
    if (
      String.isBlank(versions[0].TemplateStructure__c) &&
      versions[0].ContentDocumentId__c == null
    ) {
      throw new AuraHandledException(
        'Active template version has no structure or content for template ID: ' +
        templateId
      );
    }

    return versions[0];
  }

  private static ContentVersion getLatestContentVersion(
    String contentDocumentId
  ) {
    if (String.isBlank(contentDocumentId)) {
      throw new AuraHandledException(
        'ContentDocumentId is missing on template mapping.'
      );
    }

    Id docId;
    try {
      docId = Id.valueOf(contentDocumentId);
    } catch (Exception e) {
      throw new AuraHandledException(
        'Invalid ContentDocumentId on template mapping: ' + contentDocumentId
      );
    }

    // ContentVersion.VersionNumber is a Text field — string sort ("9" > "10")
    // would return wrong results once a document has 10+ versions.
    // Sort by CreatedDate DESC to always get the most recently inserted version.
    List<ContentVersion> versions = [
      SELECT Id, Title, VersionNumber, VersionData
      FROM ContentVersion
      WHERE ContentDocumentId = :docId
      WITH USER_MODE
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];

    if (versions.isEmpty()) {
      throw new AuraHandledException(
        'No ContentVersion found for ContentDocument: ' + contentDocumentId
      );
    }

    return versions[0];
  }

  private static void validateTemplateKey(String templateKey) {
    if (String.isBlank(templateKey)) {
      throw new AuraHandledException('Template key is required.');
    }
  }

  private static void validateHtmlUpload(
    String fileName,
    String htmlContent,
    String contentType
  ) {
    if (String.isBlank(htmlContent)) {
      throw new AuraHandledException('Template HTML content is required.');
    }

    if (Blob.valueOf(htmlContent).size() > MAX_TEMPLATE_SIZE_BYTES) {
      throw new AuraHandledException(
        'Template exceeds maximum allowed size of 1MB.'
      );
    }

    Boolean typeAllowed =
      String.isBlank(contentType) || contentType.toLowerCase() == 'text/html';
    Boolean extensionAllowed =
      !String.isBlank(fileName) &&
      (fileName.toLowerCase().endsWith('.html') ||
      fileName.toLowerCase().endsWith('.htm'));

    if (!typeAllowed || (!String.isBlank(fileName) && !extensionAllowed)) {
      throw new AuraHandledException(
        'Only text/html template uploads are allowed.'
      );
    }
  }

  private static String normalizeFileName(String fileName, String templateKey) {
    if (
      String.isBlank(fileName) ||
      (!fileName.toLowerCase().endsWith('.html') &&
      !fileName.toLowerCase().endsWith('.htm'))
    ) {
      return templateKey + '.html';
    }
    return fileName;
  }

  private static String nextVersionTitle(String templateKey) {
    return templateKey + '_' + Datetime.now().format('yyyyMMddHHmmss');
  }
}