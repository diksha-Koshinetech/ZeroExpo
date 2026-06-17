/**
 * DocIntentDataFetcher — pure executor that consumes a QueryPlan and a primary record ID,
 * returning a merged alias-keyed data map suitable for template merge tokens.
 *
 * No planning logic, no object model knowledge.  Executes exactly what
 * DocIntentQueryPlanner.buildPlan() produces, then resolves {{alias.field}} bind tokens
 * in unrelated queries from already-fetched data.
 *
 * Result map shape (scalar alias entries):
 *   {
 *     'Opp'  : { 'Id': '006...', 'Amount': 5000, 'CloseDate': '2026-03-01',
 *                '__types__'   : { 'Amount': 'CURRENCY', 'CloseDate': 'DATE' },
 *                '__currency__': 'USD' },
 *     'Acct' : { 'Name': 'Acme Corp', 'Industry': 'Technology' },
 *     'Lines'    : [ { 'Id': '00k...', 'Name': 'Widget', 'UnitPrice': 100 }, ... ],
 *     'Contacts' : [ { 'Id': '003...', 'LastName': 'Smith' }, ... ]
 *   }
 *
 * For NestedChild data sources the result additionally contains a top-level flat list
 * under the child alias, AND each parent record map has the child list nested under the
 * same alias key — enabling per-parent scoping in the merge layer:
 *   'Opps' : [ { 'Id': '006...', ..., 'Lines': [ {line1}, {line2} ] }, ... ]
 *   'Lines': [ {line1}, {line2}, {line3} ]   // flat aggregate for direct token access
 *
 * Metadata keys (see META_FIELD_TYPES and META_RECORD_CURRENCY constants):
 *   __types__    — injected when any Date, Datetime, Currency, or MultiPicklist field is
 *                  populated; maps each such field name to its Schema.DisplayType string.
 *                  Read by DocIntentMergeController.resolveToken to select correct formatter.
 *   __currency__ — injected when CurrencyIsoCode is populated (multi-currency orgs only).
 *                  Read by resolveToken to use the record's own currency symbol instead of
 *                  the running user's default.
 */
public with sharing class DocIntentDataFetcher {
  // Keys for merge-formatter metadata injected by flattenSObjectScalars.
  // Read by DocIntentMergeController.resolveToken — both sides must use the same values.
  public static final String META_FIELD_TYPES = '__types__';
  public static final String META_RECORD_CURRENCY = '__currency__';

  /**
   * Execute a QueryPlan against a primary record and return the alias-keyed result map.
   *
   * @param plan            QueryPlan produced by DocIntentQueryPlanner.buildPlan()
   * @param primaryRecordId Salesforce record Id to bind as :recordId in the root query
   * @param dataSources     Same TemplateDataSource__c list used during planning;
   *                        needed to map child/parent aliases to relationship names
   */
  public static Map<String, Object> execute(
    DocIntentQueryPlanner.QueryPlan plan,
    String primaryRecordId,
    List<TemplateDataSource__c> dataSources
  ) {
    if (plan == null || plan.rootQuery == null) {
      throw new DataFetcherException('QueryPlan must contain a root query.');
    }
    if (String.isBlank(primaryRecordId)) {
      throw new DataFetcherException('primaryRecordId is required.');
    }

    Map<String, Object> result = new Map<String, Object>();

    // Declare recordId in scope so Apex dynamic SOQL bind (:recordId) resolves
    String recordId = primaryRecordId; // NOPMD: required for Database.query bind
    List<SObject> rootRows = Security.stripInaccessible(
        AccessType.READABLE,
        Database.query(plan.rootQuery.soql)
      )
      .getRecords();

    if (rootRows.isEmpty()) {
      throw new DataFetcherException(
        'No record found for Id: ' + primaryRecordId
      );
    }

    SObject rootRecord = rootRows[0];

    Map<String, Object> rootData = flattenSObjectScalars(rootRecord);
    result.put(plan.rootQuery.alias, rootData);
    // Also index by SObject type name so tokens like {{Opportunity.Name}} work
    // even when the tag/alias was set to a plural label like "Opportunities".
    String rootSObjectType = String.valueOf(rootRecord.getSObjectType());
    if (
      String.isNotBlank(rootSObjectType) &&
      !rootSObjectType.equalsIgnoreCase(plan.rootQuery.alias) &&
      !result.containsKey(rootSObjectType)
    ) {
      result.put(rootSObjectType, rootData);
    }

    for (String lookupAlias : plan.parentLookupRelNames.keySet()) {
      String relName = plan.parentLookupRelNames.get(lookupAlias);
      try {
        SObject parentSobj = rootRecord.getSObject(relName);
        Map<String, Object> parentData = parentSobj != null
          ? flattenSObjectScalars(parentSobj)
          : new Map<String, Object>();
        result.put(lookupAlias, parentData);
        if (
          String.isNotBlank(relName) &&
          relName != lookupAlias &&
          !result.containsKey(relName)
        ) {
          result.put(relName, parentData);
        }
      } catch (SObjectException ex) {
        // Relationship not populated (no fields referenced in template) — skip
      }
    }

    for (TemplateDataSource__c ds : dataSources) {
      if (ds.Role__c != 'ChildQuery')
        continue;

      List<Map<String, Object>> childRows = new List<Map<String, Object>>();
      try {
        List<SObject> children = rootRecord.getSObjects(ds.RelationshipName__c);
        if (children != null) {
          for (SObject child : children) {
            childRows.add(flattenSObjectScalars(child));
          }
        }
      } catch (SObjectException ex) {
        // Relationship not populated — return empty list (not an error)
      }
      result.put(ds.Alias__c, childRows);
      if (
        String.isNotBlank(ds.RelationshipName__c) &&
        ds.RelationshipName__c != ds.Alias__c &&
        !result.containsKey(ds.RelationshipName__c)
      ) {
        result.put(ds.RelationshipName__c, childRows);
      }
    }

    // Bind tokens in filters are resolved from already-fetched result map
    for (DocIntentQueryPlanner.QueryNode node : plan.unrelatedQueries) {
      String resolvedSoql = resolveBindTokens(node.soql, result);
      List<SObject> rows = Security.stripInaccessible(
          AccessType.READABLE,
          Database.query(resolvedSoql)
        )
        .getRecords();
      List<Map<String, Object>> rowList = new List<Map<String, Object>>();
      for (SObject row : rows) {
        rowList.add(flattenSObjectScalars(row));
      }
      result.put(node.alias, rowList);
    }

    // Breadth-first nested child fetch — processes levels in topological order
    if (!plan.nestedChildNodes.isEmpty()) {
      applyNestedChildren(plan.nestedChildNodes, result, plan.rootQuery.alias);
    }

    return result;
  }

  /**
   * Execute a QueryPlan for list-mode (Record Scope = Multiple).
   * Runs the root query without a record Id bind and returns a data map keyed
   * by alias.  If no rows are returned, returns an empty map (caller renders as-is).
   */
  public static Map<String, Object> executeList(
    DocIntentQueryPlanner.QueryPlan plan,
    List<TemplateDataSource__c> dataSources
  ) {
    if (plan == null || plan.rootQuery == null) {
      throw new DataFetcherException('QueryPlan must contain a root query.');
    }

    Map<String, Object> result = new Map<String, Object>();

    List<SObject> rootRows = Security.stripInaccessible(
        AccessType.READABLE,
        Database.query(plan.rootQuery.soql)
      )
      .getRecords();
    if (rootRows.isEmpty()) {
      return result;
    }

    // Return all root rows as a list under the alias key
    List<Map<String, Object>> rootRowList = new List<Map<String, Object>>();
    for (SObject row : rootRows) {
      Map<String, Object> flatRow = flattenSObjectScalars(row);

      // Attach child query rows per root record
      for (TemplateDataSource__c ds : dataSources) {
        if (ds.Role__c != 'ChildQuery')
          continue;
        List<Map<String, Object>> childRows = new List<Map<String, Object>>();
        try {
          List<SObject> children = row.getSObjects(ds.RelationshipName__c);
          if (children != null) {
            for (SObject child : children) {
              childRows.add(flattenSObjectScalars(child));
            }
          }
        } catch (SObjectException ex) {
          // Relationship not populated — return empty list (not an error)
        }
        flatRow.put(ds.Alias__c, childRows);
        // Also index by RelationshipName so tokens like {{OpportunityLineItems.Field}} work
        if (
          String.isNotBlank(ds.RelationshipName__c) &&
          ds.RelationshipName__c != ds.Alias__c
        ) {
          flatRow.put(ds.RelationshipName__c, childRows);
        }
      }

      // Attach parent lookup data per root record so each row resolves its own parent
      for (String lookupAlias : plan.parentLookupRelNames.keySet()) {
        String relName = plan.parentLookupRelNames.get(lookupAlias);
        try {
          SObject parentSobj = row.getSObject(relName);
          Map<String, Object> parentData = parentSobj != null
            ? flattenSObjectScalars(parentSobj)
            : new Map<String, Object>();
          flatRow.put(lookupAlias, parentData);
          if (String.isNotBlank(relName) && relName != lookupAlias) {
            flatRow.put(relName, parentData);
          }
        } catch (SObjectException ex) {
          System.debug(
            '[DataFetcher] Parent lookup not populated: ' +
              relName +
              ' — ' +
              ex.getMessage()
          );
        }
      }

      rootRowList.add(flatRow);
    }
    result.put(plan.rootQuery.alias, rootRowList);
    // Also index by SObject type name so tokens like {{Opportunity.Name}} work
    // even when the alias is a plural label like "Opportunities".
    String rootSObjectType = String.valueOf(rootRows[0].getSObjectType());
    if (
      String.isNotBlank(rootSObjectType) &&
      !rootSObjectType.equalsIgnoreCase(plan.rootQuery.alias) &&
      !result.containsKey(rootSObjectType)
    ) {
      result.put(rootSObjectType, rootRowList);
    }

    for (DocIntentQueryPlanner.QueryNode node : plan.unrelatedQueries) {
      String resolvedSoql = resolveBindTokens(node.soql, result);
      List<SObject> rows = Security.stripInaccessible(
          AccessType.READABLE,
          Database.query(resolvedSoql)
        )
        .getRecords();
      List<Map<String, Object>> rowList = new List<Map<String, Object>>();
      for (SObject row : rows) {
        rowList.add(flattenSObjectScalars(row));
      }
      result.put(node.alias, rowList);
    }

    // Breadth-first nested child fetch — processes levels in topological order.
    // Before running, build top-level flat aggregates for ChildQuery results so that
    // a NestedChild whose parentAlias references a ChildQuery alias can resolve its
    // parent records via getParentRecordMaps(result, childQueryAlias).
    if (!plan.nestedChildNodes.isEmpty()) {
      for (TemplateDataSource__c ds : dataSources) {
        if (ds.Role__c != 'ChildQuery' || String.isBlank(ds.Alias__c)) {
          continue;
        }
        List<Object> flat = new List<Object>();
        for (Map<String, Object> rec : rootRowList) {
          Object nested = rec.get(ds.Alias__c);
          if (nested instanceof List<Object>) {
            flat.addAll((List<Object>) nested);
          }
        }
        result.put(ds.Alias__c, flat);
      }
      applyNestedChildren(plan.nestedChildNodes, result, plan.rootQuery.alias);
    }

    return result;
  }

  /**
   * Breadth-first nested child fetch.
   *
   * For each NestedChildNode (already in topological order from the planner):
   *   1. Collect parent record maps from result using parentAlias
   *   2. Collect all parent Ids
   *   3. Run one SOQL: SELECT fields FROM obj WHERE lookupField IN :parentIds
   *   4. Group results by lookupField value (= parent Id)
   *   5. Attach the per-parent child list to each parent record map
   *   6. Put a flat aggregate list in result under the child alias
   *      (enables direct top-level token access and case-3 merge-layer resolution)
   *
   * Because nodes are in topological order, Level 2 parents are already populated
   * by the time Level 3 processing starts — no recursion needed.
   */
  private static void applyNestedChildren(
    List<DocIntentQueryPlanner.NestedChildNode> nodes,
    Map<String, Object> result,
    String primaryAlias
  ) {
    for (DocIntentQueryPlanner.NestedChildNode node : nodes) {
      List<Map<String, Object>> parentMaps = getParentRecordMaps(
        result,
        node.parentAlias
      );

      if (parentMaps.isEmpty()) {
        result.put(node.alias, new List<Object>());
        continue;
      }

      // Collect unique parent Ids
      Set<Id> parentIds = new Set<Id>();
      for (Map<String, Object> pm : parentMaps) {
        Object idVal = pm.get('Id');
        if (idVal != null) {
          try {
            parentIds.add((Id) idVal);
          } catch (Exception ex) {
            // Id cast failed — skip this parent
          }
        }
      }

      if (parentIds.isEmpty()) {
        result.put(node.alias, new List<Object>());
        continue;
      }

      // Build SOQL — lookupField and objectApiName come from admin-authored TDS config
      String childSoql = buildNestedChildSoql(node);

      // Execute with parentIds in scope for the :parentIds bind variable
      List<SObject> childRows = Security.stripInaccessible(
          AccessType.READABLE,
          Database.queryWithBinds(
            childSoql,
            new Map<String, Object>{ 'parentIds' => parentIds },
            AccessLevel.USER_MODE
          )
        )
        .getRecords();

      // Group by parent Id and flatten for the top-level aggregate
      Map<Id, List<Map<String, Object>>> grouped = new Map<Id, List<Map<String, Object>>>();
      List<Map<String, Object>> allChildren = new List<Map<String, Object>>();

      for (SObject childRow : childRows) {
        Map<String, Object> flat = flattenSObjectScalars(childRow);
        Object rawParentId = childRow.get(node.lookupField);
        if (rawParentId == null)
          continue;
        Id parentId;
        try {
          parentId = (Id) rawParentId;
        } catch (Exception ex) {
          continue;
        }
        if (!grouped.containsKey(parentId)) {
          grouped.put(parentId, new List<Map<String, Object>>());
        }
        grouped.get(parentId).add(flat);
        allChildren.add(flat);
      }

      // Attach per-parent child list to each parent record map
      for (Map<String, Object> pm : parentMaps) {
        Object idVal = pm.get('Id');
        if (idVal == null)
          continue;
        Id parentId;
        try {
          parentId = (Id) idVal;
        } catch (Exception ex) {
          continue;
        }
        List<Map<String, Object>> childList = grouped.containsKey(parentId)
          ? grouped.get(parentId)
          : new List<Map<String, Object>>();
        pm.put(node.alias, childList);
      }

      // Top-level flat aggregate — also used by merge layer case-1 and case-3 resolution
      result.put(node.alias, allChildren);
    }
  }

  /**
   * Retrieve the list of record maps for the given alias from the result map.
   * Handles both single-record mode (alias → Map) and list mode (alias → List<Map>).
   */
  private static List<Map<String, Object>> getParentRecordMaps(
    Map<String, Object> result,
    String alias
  ) {
    Object val = result.get(alias);
    if (val == null) {
      return new List<Map<String, Object>>();
    }
    if (val instanceof Map<String, Object>) {
      return new List<Map<String, Object>>{ (Map<String, Object>) val };
    }
    if (val instanceof List<Object>) {
      List<Map<String, Object>> maps = new List<Map<String, Object>>();
      for (Object item : (List<Object>) val) {
        if (item instanceof Map<String, Object>) {
          maps.add((Map<String, Object>) item);
        }
      }
      return maps;
    }
    return new List<Map<String, Object>>();
  }

  /**
   * Build the SOQL string for a NestedChildNode.
   * Uses :parentIds as a named bind variable resolved by the caller via queryWithBinds.
   * lookupField and objectApiName originate from admin-authored TDS config (trusted input).
   */
  private static String buildNestedChildSoql(
    DocIntentQueryPlanner.NestedChildNode node
  ) {
    // Always include Id and the lookup field; add configured fields without duplicates
    Set<String> fieldSet = new Set<String>{ 'Id', node.lookupField };
    for (String f : node.fields) {
      fieldSet.add(f);
    }
    List<String> fieldList = new List<String>{ 'Id' };
    if (node.lookupField != 'Id') {
      fieldList.add(node.lookupField);
    }
    for (String f : node.fields) {
      if (f != 'Id' && f != node.lookupField) {
        fieldList.add(f);
      }
    }

    String soql =
      'SELECT ' +
      String.join(fieldList, ', ') +
      ' FROM ' +
      node.objectApiName +
      ' WHERE ' +
      node.lookupField +
      ' IN :parentIds';

    if (String.isNotBlank(node.filter)) {
      soql += ' AND (' + node.filter + ')';
    }
    if (String.isNotBlank(node.orderBy)) {
      soql += ' ORDER BY ' + node.orderBy;
    }
    if (node.rowLimit != null && node.rowLimit > 0) {
      soql += ' LIMIT ' + node.rowLimit;
    }

    return soql;
  }

  /**
   * Flatten an SObject into a Map<String, Object>.
   * Scalar fields are copied directly.
   * Parent SObject relationships (e.g. Account on Opportunity, Product2 on OLI)
   * are recursed into as nested maps so that cross-object paths like
   * {{Opportunity.Account.Name}} and {{OpportunityLineItems.Product2.Name}}
   * can be resolved by the template merge engine.
   * Child lists (getSObjects) are excluded — they are handled via their own alias entries.
   */
  private static Map<String, Object> flattenSObjectScalars(SObject record) {
    Map<String, Object> data = new Map<String, Object>();
    if (record == null)
      return data;

    // Collect field-type metadata for types that cannot be inferred from the
    // Apex runtime type alone (Currency and MultiPicklist both serialize as
    // Decimal and String respectively, indistinguishable without schema info).
    Map<String, Schema.SObjectField> schemaFieldMap = record.getSObjectType()
      .getDescribe()
      .fields.getMap();
    Map<String, String> fieldTypes = new Map<String, String>();

    Map<String, Object> populatedFields = record.getPopulatedFieldsAsMap();
    for (String key : populatedFields.keySet()) {
      Object val = populatedFields.get(key);
      if (val instanceof List<SObject>)
        continue; // child relationship list — handled separately
      if (val instanceof SObject) {
        // parent relationship — recurse to produce a nested map
        data.put(key, flattenSObjectScalars((SObject) val));
      } else {
        data.put(key, val);
        // Record display type so the merge formatter can apply correct formatting
        // after JSON round-trip (Date/Datetime serialize to ISO strings; Currency
        // and MultiPicklist are indistinguishable from plain Decimal/String by
        // runtime type alone).
        String keyLower = key.toLowerCase();
        if (schemaFieldMap.containsKey(keyLower)) {
          Schema.DisplayType dt = schemaFieldMap.get(keyLower)
            .getDescribe()
            .getType();
          if (
            dt == Schema.DisplayType.DATE ||
            dt == Schema.DisplayType.DATETIME ||
            dt == Schema.DisplayType.CURRENCY ||
            dt == Schema.DisplayType.MULTIPICKLIST
          ) {
            fieldTypes.put(key, String.valueOf(dt));
          }
        }
      }
    }

    if (!fieldTypes.isEmpty()) {
      data.put(META_FIELD_TYPES, fieldTypes);
    }

    // In multi-currency orgs each record carries its own CurrencyIsoCode.
    // Store it so resolveToken can pass the correct symbol to the formatter
    // instead of always falling back to the running user's default currency.
    if (populatedFields.containsKey('CurrencyIsoCode')) {
      Object iso = populatedFields.get('CurrencyIsoCode');
      if (iso instanceof String && String.isNotBlank((String) iso)) {
        data.put(META_RECORD_CURRENCY, iso);
      }
    }

    return data;
  }

  /**
   * Resolve {{alias.field}} bind tokens in a SOQL string using the data already
   * collected in resultMap.  Tokens referencing list aliases use the first element.
   */
  @TestVisible
  private static String resolveBindTokens(
    String soql,
    Map<String, Object> resultMap
  ) {
    Pattern p = Pattern.compile(
      '\\{\\{([A-Za-z_][A-Za-z0-9_]*)\\.([A-Za-z0-9_.]+)\\}\\}'
    );
    Matcher m = p.matcher(soql);

    // Collect all replacements first, then apply (Matcher state is forward-only)
    Map<String, String> replacements = new Map<String, String>();
    while (m.find()) {
      String token = m.group(0);
      String alias = m.group(1);
      String fieldPath = m.group(2);

      Object aliasData = resultMap.get(alias);
      Object rawValue = resolveAliasFieldValue(aliasData, fieldPath);
      replacements.put(token, formatSoqlLiteral(rawValue));
    }

    String resolved = soql;
    for (String token : replacements.keySet()) {
      String literal = replacements.get(token);
      // Support both WHERE X='{{Alias.Field}}' and WHERE X={{Alias.Field}}
      resolved = resolved.replace('\'' + token + '\'', literal);
      resolved = resolved.replace(token, literal);
    }
    return resolved;
  }

  private static Object resolveAliasFieldValue(
    Object aliasData,
    String fieldPath
  ) {
    if (aliasData instanceof Map<String, Object>) {
      return resolveFieldPathValue((Map<String, Object>) aliasData, fieldPath);
    }

    if (aliasData instanceof List<Object>) {
      List<Object> lst = (List<Object>) aliasData;
      if (!lst.isEmpty() && lst[0] instanceof Map<String, Object>) {
        return resolveFieldPathValue((Map<String, Object>) lst[0], fieldPath);
      }
    }

    return null;
  }

  private static Object resolveFieldPathValue(
    Map<String, Object> source,
    String fieldPath
  ) {
    if (source == null || String.isBlank(fieldPath)) {
      return null;
    }

    Object cursor = source;
    for (String segment : fieldPath.split('\\.')) {
      if (!(cursor instanceof Map<String, Object>)) {
        return null;
      }
      cursor = ((Map<String, Object>) cursor).get(segment);
      if (cursor == null) {
        return null;
      }
    }
    return cursor;
  }

  private static String formatSoqlLiteral(Object value) {
    if (value == null) {
      return 'NULL';
    }

    if (value instanceof Boolean) {
      return ((Boolean) value) ? 'TRUE' : 'FALSE';
    }

    if (
      value instanceof Integer ||
      value instanceof Long ||
      value instanceof Decimal ||
      value instanceof Double
    ) {
      return String.valueOf(value);
    }

    if (value instanceof Date) {
      return String.valueOf(value);
    }

    if (value instanceof Datetime) {
      return ((Datetime) value).formatGMT('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
    }

    String escaped = String.escapeSingleQuotes(String.valueOf(value));
    return '\'' + escaped + '\'';
  }

  public class DataFetcherException extends Exception {
  }
}