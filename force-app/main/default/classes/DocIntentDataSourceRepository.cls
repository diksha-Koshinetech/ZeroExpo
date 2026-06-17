/**
 * DocIntentDataSourceRepository — SOQL repository for TemplateDataSource__c records.
 *
 * Provides read-only access to data source configuration associated with a template version.
 * Contains no rendering, planning, or merge logic.
 */
public with sharing class DocIntentDataSourceRepository {
  public static List<TemplateDataSource__c> getActiveSourcesForVersion(
    String templateVersionId
  ) {
    return [
      SELECT
        Id,
        Alias__c,
        Role__c,
        RelationshipName__c,
        ParentAlias__c,
        FilterClause__c,
        OrderBy__c,
        LimitClause__c,
        ExecutionOrder__c,
        PrimaryObject__c,
        Fields__c
      FROM TemplateDataSource__c
      WHERE TemplateVersion__c = :templateVersionId AND IsActive__c = TRUE
      WITH USER_MODE
      ORDER BY ExecutionOrder__c ASC NULLS LAST
    ];
  }

  public static Boolean versionExists(String templateVersionId) {
    return [
        SELECT COUNT()
        FROM TemplateVersion__c
        WHERE Id = :templateVersionId
        WITH USER_MODE
      ] > 0;
  }
}