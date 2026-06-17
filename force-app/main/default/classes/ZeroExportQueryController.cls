/**
 * ZeroExportQueryController — UI controller for list-mode (Record Scope = Multiple) data fetching.
 *
 * Delegates all planning and execution to DocIntentQueryPlanner and DocIntentDataFetcher.
 * Contains no rendering, merge, or data-model logic.
 */
public with sharing class ZeroExportQueryController {
  /**
   * Fetch data for list-mode templates (Record Scope = Multiple).
   * Executes the primary TDS query plan and returns the alias-keyed data map as JSON.
   * FilterClause is optional — omitting it fetches all records up to the default LIMIT 200.
   *
   * @param templateVersionId  Id of the TemplateVersion__c record
   */
  @AuraEnabled
  public static String getDataByQueryPlan(String templateVersionId) {
    if (String.isBlank(templateVersionId)) {
      throw new AuraHandledException('templateVersionId is required.');
    }

    try {
      List<TemplateDataSource__c> dataSources = DocIntentDataSourceRepository.getActiveSourcesForVersion(
        templateVersionId
      );

      if (dataSources.isEmpty()) {
        return '{}';
      }

      // Require a Primary source — return empty rather than throw, to handle
      // partially-configured templates gracefully in the builder UI.
      Boolean hasPrimary = false;
      for (TemplateDataSource__c ds : dataSources) {
        if (ds.Role__c == 'Primary') {
          hasPrimary = true;
          break;
        }
      }
      if (!hasPrimary) {
        return '{}';
      }

      DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlanForList(
        dataSources
      );
      Map<String, Object> dataMap = DocIntentDataFetcher.executeList(
        plan,
        dataSources
      );
      return JSON.serialize(dataMap);
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      throw new AuraHandledException(
        'Query planning failed: ' + ex.getMessage()
      );
    } catch (DocIntentDataFetcher.DataFetcherException ex) {
      throw new AuraHandledException('Data fetch failed: ' + ex.getMessage());
    } catch (System.QueryException ex) {
      throw new AuraHandledException(
        'SOQL error — check your WHERE/ORDER BY clauses (use single quotes in SOQL, not double quotes): ' +
        ex.getMessage()
      );
    } catch (Exception ex) {
      throw new AuraHandledException(
        'Data fetch failed: ' + ex.getTypeName() + ': ' + ex.getMessage()
      );
    }
  }
}