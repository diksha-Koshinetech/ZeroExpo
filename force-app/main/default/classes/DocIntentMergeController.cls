public with sharing class DocIntentMergeController {
  private static final Pattern AGG_TOKEN_PATTERN = Pattern.compile(
    '(?i)\\{\\{\\s*([^.}]+)\\.(count|sum|min|max|avg)(?:\\(([^)]+)\\))?\\s*\\}\\}'
  );
  private static final Pattern LIST_ROOT_TOKEN_PATTERN = Pattern.compile(
    '\\{\\{\\s*([^.}]+)\\.([^}]+)\\}\\}'
  );
  private static final Pattern MERGE_TOKEN_PATTERN = Pattern.compile(
    '\\{\\{([^}]+)\\}\\}'
  );

  // Preferred field names tried in order when an object has no standard name field.
  // Checked dynamically against the actual schema — no object names hardcoded.
  // Covers common display fields across both standard and custom objects.
  private static final List<String> PREFERRED_DISPLAY_FIELD_NAMES = new List<String>{
    'name',
    'fullname',
    'subject',
    'title',
    'username',
    'casenumber',
    'contractnumber',
    'ordernumber',
    'solutionnumber',
    'serialnumber'
  };

  @AuraEnabled(cacheable=true)
  public static List<LookupResult> searchAccounts(String searchTerm) {
    String searchPattern = '%' + searchTerm + '%';
    List<Account> accounts = [
      SELECT Id, Name, Industry, Type
      FROM Account
      WHERE Name LIKE :searchPattern
      WITH USER_MODE
      ORDER BY Name
      LIMIT 10
    ];

    List<LookupResult> results = new List<LookupResult>();
    for (Account acc : accounts) {
      results.add(
        new LookupResult(
          acc.Id,
          acc.Name,
          'Account',
          acc.Industry + ' • ' + (acc.Type != null ? acc.Type : 'N/A')
        )
      );
    }
    return results;
  }

  @AuraEnabled(cacheable=true)
  public static List<LookupResult> searchContacts(String searchTerm) {
    String searchPattern = '%' + searchTerm + '%';
    List<Contact> contacts = [
      SELECT Id, Name, Title, Account.Name
      FROM Contact
      WHERE Name LIKE :searchPattern
      WITH USER_MODE
      ORDER BY Name
      LIMIT 10
    ];

    List<LookupResult> results = new List<LookupResult>();
    for (Contact con : contacts) {
      results.add(
        new LookupResult(
          con.Id,
          con.Name,
          'Contact',
          (con.Title != null ? con.Title : '') +
          (con.Account != null ? ' • ' + con.Account.Name : '')
        )
      );
    }
    return results;
  }

  @AuraEnabled(cacheable=true)
  public static List<LookupResult> searchRecords(
    String objectApiName,
    String searchTerm
  ) {
    // Dynamically search based on object type
    if (objectApiName == 'Account') {
      return searchAccounts(searchTerm);
    } else if (objectApiName == 'Contact') {
      return searchContacts(searchTerm);
    }

    // Generic search for other objects
    return searchGenericObject(objectApiName, searchTerm);
  }

  /**
   * Generic object search using Name field with Record ID fallback.
   * When the object has no searchable name field (e.g. Contract whose name
   * field is an auto-number), or when the search term is a 15/18-char
   * Salesforce ID, the method falls back to a direct Id lookup so the user
   * can paste a record ID into the search box and still find the record.
   */
  private static List<LookupResult> searchGenericObject(
    String objectApiName,
    String searchTerm
  ) {
    List<LookupResult> results = new List<LookupResult>();
    if (String.isBlank(objectApiName)) {
      throw new AuraHandledException(
        'Object API Name parameter is required and cannot be blank.'
      );
    }
    if (String.isBlank(searchTerm)) {
      return results;
    }

    Schema.SObjectType sObjectType = Schema.getGlobalDescribe()
      .get(objectApiName);
    if (sObjectType == null) {
      throw new AuraHandledException('Unsupported object: ' + objectApiName);
    }

    Schema.DescribeSObjectResult describe = sObjectType.getDescribe();
    if (
      describe == null ||
      !describe.isAccessible() ||
      !describe.isQueryable()
    ) {
      throw new AuraHandledException('Unsupported object: ' + objectApiName);
    }

    Map<String, Schema.SObjectField> fieldMap = describe.fields.getMap();

    // Pass 1: find the standard name field (isNameField).
    // May be an auto-number on some objects — still usable for LIKE search.
    String nameFieldApi;
    for (String fieldApi : fieldMap.keySet()) {
      Schema.DescribeFieldResult fd = fieldMap.get(fieldApi).getDescribe();
      if (fd != null && fd.isNameField()) {
        nameFieldApi = fieldApi;
        break;
      }
    }

    // Pass 2: if no standard name field, resolve a display field dynamically —
    // no object names hardcoded. Works for any custom object.
    // Step A: try preferred names in order (fast map lookups).
    // Step B: fall back to the first accessible, filterable String field on the object.
    String displayFieldApi = nameFieldApi;
    if (String.isBlank(displayFieldApi)) {
      for (String preferred : PREFERRED_DISPLAY_FIELD_NAMES) {
        if (!fieldMap.containsKey(preferred))
          continue;
        Schema.DescribeFieldResult fd = fieldMap.get(preferred).getDescribe();
        if (fd != null && fd.isAccessible() && fd.isFilterable()) {
          displayFieldApi = preferred;
          break;
        }
      }
    }
    if (String.isBlank(displayFieldApi)) {
      for (String fieldApi : fieldMap.keySet()) {
        if (fieldApi == 'id')
          continue;
        Schema.DescribeFieldResult fd = fieldMap.get(fieldApi).getDescribe();
        if (
          fd != null &&
          fd.isAccessible() &&
          fd.isFilterable() &&
          fd.getType() == Schema.DisplayType.STRING
        ) {
          displayFieldApi = fieldApi;
          break;
        }
      }
    }

    // Detect whether the search term looks like a Salesforce record ID
    // (15 or 18 alphanumeric characters). If so, attempt a direct Id lookup
    // regardless of whether a display field was resolved.
    Boolean isIdLike =
      (searchTerm.length() == 15 || searchTerm.length() == 18) &&
      searchTerm.isAlphanumeric();

    Set<String> seenIds = new Set<String>();

    // --- Display-field search (skipped when no usable field was resolved) ---
    if (String.isNotBlank(displayFieldApi)) {
      try {
        String searchPattern = '%' + searchTerm + '%';
        String query =
          'SELECT Id, ' +
          displayFieldApi +
          ' FROM ' +
          objectApiName +
          ' WHERE ' +
          displayFieldApi +
          ' LIKE :searchPattern ORDER BY ' +
          displayFieldApi +
          ' LIMIT 10';

        Map<String, Object> binds = new Map<String, Object>{
          'searchPattern' => searchPattern
        };
        List<SObject> records = Database.queryWithBinds(
          query,
          binds,
          AccessLevel.USER_MODE
        );

        for (SObject record : records) {
          String recId = (String) record.get('Id');
          if (seenIds.add(recId)) {
            results.add(
              new LookupResult(
                recId,
                (String) record.get(displayFieldApi),
                objectApiName,
                recId
              )
            );
          }
        }
      } catch (Exception e) {
        System.debug(
          LoggingLevel.ERROR,
          'Error searching ' + objectApiName + ' by name: ' + e.getMessage()
        );
      }
    }

    // --- Record ID fallback ---
    // Run when: the search term looks like a Salesforce ID, OR no display field
    // was resolved (so name search was skipped and we must try something).
    if (isIdLike || String.isBlank(displayFieldApi)) {
      try {
        String selectFields = String.isNotBlank(displayFieldApi)
          ? 'Id, ' + displayFieldApi
          : 'Id';
        String query =
          'SELECT ' +
          selectFields +
          ' FROM ' +
          objectApiName +
          ' WHERE Id = :searchTerm LIMIT 1';

        Map<String, Object> binds = new Map<String, Object>{
          'searchTerm' => searchTerm
        };
        List<SObject> records = Database.queryWithBinds(
          query,
          binds,
          AccessLevel.USER_MODE
        );

        for (SObject record : records) {
          String recId = (String) record.get('Id');
          if (seenIds.add(recId)) {
            String displayLabel = String.isNotBlank(displayFieldApi)
              ? (String) record.get(displayFieldApi)
              : recId;
            results.add(
              new LookupResult(recId, displayLabel, objectApiName, recId)
            );
          }
        }
      } catch (Exception e) {
        System.debug(
          LoggingLevel.ERROR,
          'Error searching ' + objectApiName + ' by Id: ' + e.getMessage()
        );
      }
    }

    if (results.isEmpty() && String.isBlank(displayFieldApi) && !isIdLike) {
      throw new AuraHandledException(
        'Object does not support name-based search: ' +
          objectApiName +
          '. Try pasting the Record ID directly.'
      );
    }

    return results;
  }

  /**
   * Fetch merged record data for a template version using DocIntentQueryPlanner + DocIntentDataFetcher.
   *
   * Returns a JSON-serialized alias-keyed map suitable for passing directly into
   * mergeTemplate() as the recordData argument.
   *
   * Fields queried are driven by TemplateDataSource__c.Fields__c on each TDS record.
   *
   * @param templateVersionId  Id of the TemplateVersion__c record
   * @param recordId           Id of the primary SObject record to fetch data for
   */
  @AuraEnabled
  public static String getRecordDataByVersion(
    String templateVersionId,
    String recordId
  ) {
    if (String.isBlank(templateVersionId)) {
      throw new AuraHandledException('templateVersionId is required.');
    }
    if (String.isBlank(recordId)) {
      throw new AuraHandledException('recordId is required.');
    }

    if (!DocIntentDataSourceRepository.versionExists(templateVersionId)) {
      throw new AuraHandledException(
        'TemplateVersion not found: ' + templateVersionId
      );
    }

    try {
      List<TemplateDataSource__c> dataSources = DocIntentDataSourceRepository.getActiveSourcesForVersion(
        templateVersionId
      );

      if (dataSources.isEmpty()) {
        return '{}';
      }

      DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
        dataSources
      );
      Map<String, Object> dataMap = DocIntentDataFetcher.execute(
        plan,
        recordId,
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
        'SOQL error — check field names and WHERE/ORDER BY clauses: ' +
        ex.getMessage()
      );
    } catch (Exception ex) {
      throw new AuraHandledException(
        'Data fetch failed: ' + ex.getTypeName() + ': ' + ex.getMessage()
      );
    }
  }

  @AuraEnabled
  public static String mergeTemplate(String templateJson, String recordData) {
    Map<String, Object> template = (Map<String, Object>) JSON.deserializeUntyped(
      templateJson
    );
    Map<String, Object> data = (Map<String, Object>) JSON.deserializeUntyped(
      recordData
    );

    // One-pass scan of the raw JSON to find all aggregate tokens before traversal
    List<AggToken> aggTokens = extractAggregateTokens(templateJson);

    // Build global conditions lookup from the conditions[] array at the template root
    Map<String, Map<String, Object>> globalConditions = buildGlobalConditions(
      template
    );

    // Pre-compute global aggregates and inject into data before merge traversal
    if (!aggTokens.isEmpty()) {
      injectAggregates(aggTokens, data);
    }

    if (template.containsKey('nodes')) {
      List<Object> nodes = (List<Object>) template.get('nodes');
      template.put(
        'nodes',
        mergeNodesIterative(nodes, data, globalConditions, aggTokens)
      );
    }
    if (template.containsKey('header')) {
      List<Object> headerNodes = (List<Object>) template.get('header');
      template.put(
        'header',
        mergeNodesIterative(headerNodes, data, globalConditions, aggTokens)
      );
    }
    if (template.containsKey('footer')) {
      List<Object> footerNodes = (List<Object>) template.get('footer');
      template.put(
        'footer',
        mergeNodesIterative(footerNodes, data, globalConditions, aggTokens)
      );
    }

    return JSON.serialize(template);
  }

  /**
   * Extracts the global conditions array from the template root and returns a
   * map keyed by condition id for O(1) lookup during node evaluation.
   */
  private static Map<String, Map<String, Object>> buildGlobalConditions(
    Map<String, Object> template
  ) {
    Map<String, Map<String, Object>> result = new Map<String, Map<String, Object>>();
    if (!template.containsKey('conditions')) {
      return result;
    }
    Object raw = template.get('conditions');
    if (!(raw instanceof List<Object>)) {
      return result;
    }
    for (Object item : (List<Object>) raw) {
      if (!(item instanceof Map<String, Object>)) {
        continue;
      }
      Map<String, Object> cond = (Map<String, Object>) item;
      if (!cond.containsKey('id')) {
        continue;
      }
      String id = String.valueOf(cond.get('id')).trim();
      if (String.isNotBlank(id)) {
        result.put(id, cond);
      }
    }
    return result;
  }

  /**
   * Iterative, non-recursive merge implementation.
   * - Walks the node tree using an explicit stack
   * - Detects tokens that reference a list in the data payload and expands
   *   that node's children once per item in the list
   * - Resolves global condition references via the globalConditions map
   */
  private static List<Object> mergeNodesIterative(
    List<Object> nodes,
    Map<String, Object> data,
    Map<String, Map<String, Object>> globalConditions,
    List<AggToken> aggTokens
  ) {
    // Uses class-level MergeWork

    List<Object> merged = new List<Object>();

    // stack holds MergeWork; push initial nodes in reverse so they process in-order
    List<MergeWork> stack = new List<MergeWork>();
    for (Integer i = nodes.size() - 1; i >= 0; i--) {
      stack.add(new MergeWork((Map<String, Object>) nodes[i], data, merged));
    }

    while (!stack.isEmpty()) {
      MergeWork w = stack.remove(stack.size() - 1);
      Map<String, Object> node = w.node;

      Map<String, Object> mergedNode = new Map<String, Object>(node);
      mergeNodeTextFields(mergedNode, node, w.ctx);

      // Table-group expansion: when a table's rows span a parent-child hierarchy
      // (e.g. Opportunities rows + OpportunityLineItem rows), expand the body rows
      // as a group per outer list item so line items stay scoped to their parent.
      String nodeType = node.containsKey('type')
        ? (String) node.get('type')
        : '';
      if (nodeType == 'table' && node.containsKey('children')) {
        String outerRoot = findTableOuterListRoot(node, w.ctx);
        if (outerRoot != null) {
          List<Object> outerList = resolveListFromData(w.ctx, outerRoot);
          if (outerList != null && !outerList.isEmpty()) {
            // Partition rows: static header prefix (before first list-token row) + body
            List<Object> allRows = (List<Object>) node.get('children');
            Integer bodyStart = allRows.size(); // default: no body (all header)
            for (Integer ri = 0; ri < allRows.size(); ri++) {
              if (!(allRows[ri] instanceof Map<String, Object>))
                continue;
              Set<String> rowRoots = new Set<String>();
              collectListRootsDeep(
                (Map<String, Object>) allRows[ri],
                w.ctx,
                rowRoots
              );
              if (!rowRoots.isEmpty()) {
                bodyStart = ri;
                break;
              }
            }
            List<Object> headerRows = new List<Object>();
            for (Integer ri2 = 0; ri2 < bodyStart; ri2++)
              headerRows.add(allRows[ri2]);
            List<Object> bodyRows = new List<Object>();
            for (Integer ri2 = bodyStart; ri2 < allRows.size(); ri2++)
              bodyRows.add(allRows[ri2]);

            List<Object> expandedChildren = new List<Object>(
              mergeNodesIterative(
                headerRows,
                w.ctx,
                globalConditions,
                aggTokens
              )
            );
            for (Object outerItem : outerList) {
              if (!(outerItem instanceof Map<String, Object>))
                continue;
              Map<String, Object> outerItemMap = (Map<String, Object>) outerItem;
              Map<String, Object> itemCtx = new Map<String, Object>(w.ctx);
              itemCtx.put(outerRoot, outerItemMap);
              // Promote nested child lists from this item to top level so inner
              // rows (e.g. {{OpportunityLineItem.Name}}) expand against only
              // this parent's children, not the global flat aggregate.
              for (String nestedKey : outerItemMap.keySet()) {
                Object nestedVal = outerItemMap.get(nestedKey);
                if (nestedVal instanceof List<Object>)
                  itemCtx.put(nestedKey, nestedVal);
              }
              // Per-item scoped aggregates: clear inherited global __agg__ so that
              // injectAggregates recomputes against this item's promoted child lists
              // (not the global pre-pass values shared via the shallow ctx copy).
              itemCtx.remove('__agg__');
              if (!aggTokens.isEmpty())
                injectAggregates(aggTokens, itemCtx);
              expandedChildren.addAll(
                mergeNodesIterative(
                  bodyRows,
                  itemCtx,
                  globalConditions,
                  aggTokens
                )
              );
            }

            Map<String, Object> mergedTable = new Map<String, Object>(node);
            mergeNodeTextFields(mergedTable, node, w.ctx);
            mergedTable.put('children', expandedChildren);
            w.output.add(mergedTable);
            continue;
          }
        }
      }

      // List expansion: iterate items array using the same semantics as table row expansion.
      // Each template item is checked for a list-root token; if found, it is expanded once
      // per record in that collection. Child items are processed recursively, enabling
      // arbitrary-depth nested relationship rendering (Lots → Transactions → ...).
      if (nodeType == 'list' && node.containsKey('items')) {
        if (
          !DocIntentConditionalVisibility.shouldRender(
            node,
            w.ctx,
            globalConditions
          )
        )
          continue;
        List<Object> templateItems = (List<Object>) node.get('items');
        mergedNode.put(
          'items',
          expandListItems(templateItems, w.ctx, globalConditions, aggTokens)
        );
        w.output.add(mergedNode);
        continue;
      }

      // If the node (or its subtree) references a list root, expand per item
      String listRoot = findListRootInNode(node, w.ctx);
      List<Object> resolvedList = listRoot != null
        ? resolveListFromData(w.ctx, listRoot)
        : null;
      if (resolvedList != null) {
        List<Object> listItems = resolvedList;
        // For each item, create a merged node and process children with item-scoped context
        for (Integer li = 0; li < listItems.size(); li++) {
          Object listItem = listItems[li];
          Map<String, Object> itemCtx = new Map<String, Object>(w.ctx);
          // Map the root name to the element so resolveToken can traverse it
          if (listItem instanceof Map<String, Object>) {
            itemCtx.put(listRoot, (Map<String, Object>) listItem);
          } else {
            // If item is primitive, wrap it under a key 'value'
            Map<String, Object> wrapper = new Map<String, Object>();
            wrapper.put('value', listItem);
            itemCtx.put(listRoot, wrapper);
          }

          // Evaluate visibility against item-scoped context so conditions like
          // Contacts.IsPrimary = true are resolved correctly per item, not against
          // the parent context where the list root is still a collection.
          if (
            !DocIntentConditionalVisibility.shouldRender(
              node,
              itemCtx,
              globalConditions
            )
          ) {
            continue;
          }

          // Clone the original node and resolve text within the item-scoped context
          Map<String, Object> nodeForItem = new Map<String, Object>(node);
          mergeNodeTextFields(nodeForItem, node, itemCtx);

          // Attach empty children list for fill when this node has children
          List<Object> childOutput = new List<Object>();
          if (node.containsKey('children')) {
            nodeForItem.put('children', childOutput);
          }
          w.output.add(nodeForItem);

          // Push children of original node onto stack for this item's childOutput
          if (node.containsKey('children')) {
            List<Object> children = (List<Object>) node.get('children');
            for (Integer ci = children.size() - 1; ci >= 0; ci--) {
              stack.add(
                new MergeWork(
                  (Map<String, Object>) children[ci],
                  itemCtx,
                  childOutput
                )
              );
            }
          }
        }

        continue; // processed this node via expansion
      }

      // Normal, non-repeating node: evaluate visibility against current context.
      if (
        !DocIntentConditionalVisibility.shouldRender(
          node,
          w.ctx,
          globalConditions
        )
      ) {
        continue;
      }

      // Normal, non-repeating node handling
      if (node.containsKey('children')) {
        List<Object> childOutput = new List<Object>();
        mergedNode.put('children', childOutput);
        w.output.add(mergedNode);
        List<Object> children = (List<Object>) node.get('children');
        for (Integer ci = children.size() - 1; ci >= 0; ci--) {
          stack.add(
            new MergeWork(
              (Map<String, Object>) children[ci],
              w.ctx,
              childOutput
            )
          );
        }
      } else {
        w.output.add(mergedNode);
      }
    }

    return merged;
  }

  /**
   * Merge scalar text fields and inline link tokens for a node using the provided context.
   */
  private static void mergeNodeTextFields(
    Map<String, Object> targetNode,
    Map<String, Object> sourceNode,
    Map<String, Object> ctx
  ) {
    // Merge simple text fields
    if (sourceNode.containsKey('value')) {
      String value = (String) sourceNode.get('value');
      targetNode.put('value', replaceTokens(value, ctx));
    }
    if (sourceNode.containsKey('label')) {
      String label = (String) sourceNode.get('label');
      targetNode.put('label', replaceTokens(label, ctx));
    }

    // Merge inlineLinks array - replace tokens in key, label, and other fields
    if (sourceNode.containsKey('inlineLinks')) {
      List<Object> inlineLinks = (List<Object>) sourceNode.get('inlineLinks');
      if (inlineLinks != null && !inlineLinks.isEmpty()) {
        List<Object> mergedInlineLinks = new List<Object>();
        for (Object linkObj : inlineLinks) {
          Map<String, Object> link = (Map<String, Object>) linkObj;
          Map<String, Object> mergedLink = new Map<String, Object>(link);

          if (link.containsKey('key')) {
            String keyValue = (String) link.get('key');
            mergedLink.put('key', replaceTokens(keyValue, ctx));
          }
          if (link.containsKey('label')) {
            String labelValue = (String) link.get('label');
            mergedLink.put('label', replaceTokens(labelValue, ctx));
          }
          if (link.containsKey('url')) {
            String urlValue = (String) link.get('url');
            mergedLink.put('url', replaceTokens(urlValue, ctx));
          }

          mergedInlineLinks.add(mergedLink);
        }
        targetNode.put('inlineLinks', mergedInlineLinks);
      }
    }
  }

  // Expands list items using the same iteration semantics as table row expansion.
  // Items that reference a data list are expanded once per record (dynamic).
  // Items with only scalar tokens are resolved in place (static).
  // Recurses into children for arbitrary-depth nested relationship rendering.
  private static List<Object> expandListItems(
    List<Object> templateItems,
    Map<String, Object> ctx,
    Map<String, Map<String, Object>> globalConditions,
    List<AggToken> aggTokens
  ) {
    List<Object> result = new List<Object>();
    for (Object itemObj : templateItems) {
      if (!(itemObj instanceof Map<String, Object>)) {
        result.add(itemObj);
        continue;
      }
      Map<String, Object> item = (Map<String, Object>) itemObj;
      String itemText = item.containsKey('text')
        ? (String) item.get('text')
        : (item.containsKey('value') ? (String) item.get('value') : null);

      String listRoot = String.isBlank(itemText)
        ? null
        : findListRootInText(itemText, ctx);
      List<Object> dataList = listRoot != null
        ? resolveListFromData(ctx, listRoot)
        : null;

      if (dataList != null && !dataList.isEmpty()) {
        // Dynamic: expand once per record — mirrors table row expansion
        for (Object record : dataList) {
          if (!(record instanceof Map<String, Object>))
            continue;
          Map<String, Object> recordMap = (Map<String, Object>) record;
          Map<String, Object> itemCtx = new Map<String, Object>(ctx);
          itemCtx.put(listRoot, recordMap);
          // Promote this record's own nested child lists so recursive calls can
          // find them — same promotion the table group expansion performs.
          for (String nestedKey : recordMap.keySet()) {
            Object nestedVal = recordMap.get(nestedKey);
            if (nestedVal instanceof List<Object>)
              itemCtx.put(nestedKey, nestedVal);
          }
          itemCtx.remove('__agg__');
          if (!aggTokens.isEmpty())
            injectAggregates(aggTokens, itemCtx);

          Map<String, Object> expandedItem = new Map<String, Object>(item);
          if (item.containsKey('text')) {
            expandedItem.put(
              'text',
              replaceTokens((String) item.get('text'), itemCtx)
            );
          }
          if (item.containsKey('value')) {
            expandedItem.put(
              'value',
              replaceTokens((String) item.get('value'), itemCtx)
            );
          }
          if (item.containsKey('children')) {
            List<Object> childItems = (List<Object>) item.get('children');
            if (childItems != null && !childItems.isEmpty()) {
              expandedItem.put(
                'children',
                expandListItems(
                  childItems,
                  itemCtx,
                  globalConditions,
                  aggTokens
                )
              );
            }
          }
          result.add(expandedItem);
        }
      } else {
        // Static: scalar tokens only — resolve in current context
        Map<String, Object> mergedItem = new Map<String, Object>(item);
        if (item.containsKey('text')) {
          mergedItem.put('text', replaceTokens((String) item.get('text'), ctx));
        }
        if (item.containsKey('value')) {
          mergedItem.put(
            'value',
            replaceTokens((String) item.get('value'), ctx)
          );
        }
        if (item.containsKey('children')) {
          List<Object> childItems = (List<Object>) item.get('children');
          if (childItems != null && !childItems.isEmpty()) {
            mergedItem.put(
              'children',
              expandListItems(childItems, ctx, globalConditions, aggTokens)
            );
          }
        }
        result.add(mergedItem);
      }
    }
    return result;
  }

  /**
   * Find a root token name used in the node subtree that maps to a List in the provided data.
   * Returns the first matching root name or null.
   */
  private static String findListRootInNode(
    Map<String, Object> node,
    Map<String, Object> data
  ) {
    // Only inspect the node itself and its direct children (one level deep).
    // This ensures expansion triggers at the correct level.
    // When a TABLE is processed, it checks table → rows (but NOT row → cells).
    // When a ROW is processed separately during iteration, it checks row → cells.
    // This prevents TABLE-level expansion and ensures only ROWs expand.

    // 1. Check the node's own value/label
    if (node.containsKey('value') && node.get('value') instanceof String) {
      String tok = findListRootInText((String) node.get('value'), data);
      if (tok != null)
        return tok;
    }
    if (node.containsKey('label') && node.get('label') instanceof String) {
      String tok = findListRootInText((String) node.get('label'), data);
      if (tok != null)
        return tok;
    }

    // 2. Check each direct child's value/label (one level only)
    if (node.containsKey('children')) {
      List<Object> children = (List<Object>) node.get('children');
      for (Object c : children) {
        if (!(c instanceof Map<String, Object>))
          continue;
        Map<String, Object> child = (Map<String, Object>) c;
        if (
          child.containsKey('value') && child.get('value') instanceof String
        ) {
          String tok = findListRootInText((String) child.get('value'), data);
          if (tok != null)
            return tok;
        }
        if (
          child.containsKey('label') && child.get('label') instanceof String
        ) {
          String tok = findListRootInText((String) child.get('label'), data);
          if (tok != null)
            return tok;
        }
      }
    }

    return null;
  }

  /**
   * Return the List<Object> stored under the given key, searching:
   *   1. Top-level keys of data (direct match)
   *   2. One level inside nested Map values (primary object wrapper — single-record mode)
   *   3. Flattened from inside List values (Multiple scope — child list nested per parent row)
   * Returns null if not found or if the value is not a list (prevents double-expansion).
   */
  private static List<Object> resolveListFromData(
    Map<String, Object> data,
    String key
  ) {
    if (data == null || String.isBlank(key))
      return null;

    // 1. Direct top-level match — return null if value is not a list (prevents re-expansion
    //    after the parent row has already been expanded into a single Map context).
    if (data.containsKey(key)) {
      return data.get(key) instanceof List<Object>
        ? (List<Object>) data.get(key)
        : null;
    }

    // 2. One level inside nested Map values (single-record primary object wrapper).
    for (Object v : data.values()) {
      if (v instanceof Map<String, Object>) {
        Map<String, Object> m = (Map<String, Object>) v;
        if (m.containsKey(key) && m.get(key) instanceof List<Object>)
          return (List<Object>) m.get(key);
      }
    }

    // 3. Multiple-scope: child list is nested inside each item of a parent List.
    //    Flatten all child lists across every parent row into one list.
    for (Object v : data.values()) {
      if (!(v instanceof List<Object>))
        continue;
      List<Object> parentList = (List<Object>) v;
      if (parentList.isEmpty())
        continue;
      // Check if first item has the child key as a list.
      Object firstItem = parentList[0];
      if (!(firstItem instanceof Map<String, Object>))
        continue;
      Map<String, Object> firstMap = (Map<String, Object>) firstItem;
      if (
        !firstMap.containsKey(key) ||
        !(firstMap.get(key) instanceof List<Object>)
      )
        continue;
      // Confirmed — flatten across all parent rows.
      List<Object> flattened = new List<Object>();
      for (Object item : parentList) {
        if (!(item instanceof Map<String, Object>))
          continue;
        Map<String, Object> itemMap = (Map<String, Object>) item;
        if (
          itemMap.containsKey(key) && itemMap.get(key) instanceof List<Object>
        ) {
          flattened.addAll((List<Object>) itemMap.get(key));
        }
      }
      return flattened.isEmpty() ? null : flattened;
    }

    return null;
  }

  /**
   * Scan all merge tokens in text and return the first alias that resolves to a List
   * in the given data context.  This handles paragraphs that mix scalar tokens
   * (e.g. {{Account.Name}}) with list tokens (e.g. {{Opportunities.Amount}}) in the
   * same value — the first non-list root no longer short-circuits list expansion.
   */
  private static String findListRootInText(
    String text,
    Map<String, Object> data
  ) {
    if (String.isBlank(text) || !text.contains('{{'))
      return null;
    Matcher m = LIST_ROOT_TOKEN_PATTERN.matcher(text);
    while (m.find()) {
      String candidate = m.group(1).trim();
      String field = m.group(2).trim();
      if (isAggregateField(field))
        continue;
      if (resolveListFromData(data, candidate) != null)
        return candidate;
    }
    return null;
  }

  /**
   * Recursively collect every list-root alias referenced anywhere in the node subtree.
   * Used by findTableOuterListRoot to detect multi-level tables.
   */
  private static void collectListRootsDeep(
    Map<String, Object> node,
    Map<String, Object> data,
    Set<String> roots
  ) {
    for (String field : new List<String>{ 'value', 'label' }) {
      if (node.containsKey(field) && node.get(field) instanceof String) {
        String text = (String) node.get(field);
        if (text.contains('{{')) {
          Matcher m = LIST_ROOT_TOKEN_PATTERN.matcher(text);
          while (m.find()) {
            String candidate = m.group(1).trim();
            String aggField = m.group(2).trim();
            if (isAggregateField(aggField))
              continue;
            if (resolveListFromData(data, candidate) != null)
              roots.add(candidate);
          }
        }
      }
    }
    if (node.containsKey('children')) {
      for (Object c : (List<Object>) node.get('children')) {
        if (c instanceof Map<String, Object>)
          collectListRootsDeep((Map<String, Object>) c, data, roots);
      }
    }
  }

  /**
   * For a table whose rows collectively span a parent-child list hierarchy,
   * return the outermost (parent) list alias so the table can be group-expanded
   * per parent item instead of expanding each row independently.
   *
   * Returns null when the table references only one list root (single-level tables
   * continue to use the existing row-level expansion path unchanged).
   */
  private static String findTableOuterListRoot(
    Map<String, Object> tableNode,
    Map<String, Object> data
  ) {
    Set<String> allRoots = new Set<String>();
    collectListRootsDeep(tableNode, data, allRoots);

    if (allRoots.size() < 2)
      return null;

    // The outer root is a direct top-level List whose items contain another root as a nested List.
    for (String candidate : allRoots) {
      Object val = data.get(candidate);
      if (!(val instanceof List<Object>))
        continue;
      List<Object> items = (List<Object>) val;
      if (items.isEmpty())
        continue;
      Object first = items[0];
      if (!(first instanceof Map<String, Object>))
        continue;
      Map<String, Object> firstMap = (Map<String, Object>) first;
      for (String otherRoot : allRoots) {
        if (otherRoot == candidate)
          continue;
        if (
          firstMap.containsKey(otherRoot) &&
          firstMap.get(otherRoot) instanceof List<Object>
        )
          return candidate;
      }
    }

    return null;
  }

  // Aggregate helpers

  private static List<AggToken> extractAggregateTokens(String templateJson) {
    List<AggToken> result = new List<AggToken>();
    if (String.isBlank(templateJson))
      return result;
    Set<String> seen = new Set<String>();
    Matcher m = AGG_TOKEN_PATTERN.matcher(templateJson);
    while (m.find()) {
      String alias = m.group(1).trim();
      String fn = m.group(2).toLowerCase();
      String field = m.group(3); // null for "count"
      String dedupeKey =
        alias +
        '.' +
        fn +
        (field != null ? '(' + field + ')' : '');
      if (seen.contains(dedupeKey))
        continue;
      seen.add(dedupeKey);
      result.add(new AggToken(alias, fn, field));
    }
    return result;
  }

  // Computes each token's aggregate and stores the result in data["__agg__"][alias][key].
  // Calling this multiple times with the same data map is safe: already-computed keys are skipped.
  private static void injectAggregates(
    List<AggToken> tokens,
    Map<String, Object> data
  ) {
    if (tokens == null || tokens.isEmpty())
      return;
    Map<String, Object> aggMap = data.containsKey('__agg__')
      ? (Map<String, Object>) data.get('__agg__')
      : new Map<String, Object>();
    for (AggToken tok : tokens) {
      List<Object> itemList = resolveListFromData(data, tok.alias);
      if (itemList == null)
        continue;
      if (!aggMap.containsKey(tok.alias))
        aggMap.put(tok.alias, new Map<String, Object>());
      Map<String, Object> aliasAgg = (Map<String, Object>) aggMap.get(
        tok.alias
      );
      if (!aliasAgg.containsKey(tok.aggKey))
        aliasAgg.put(tok.aggKey, computeAgg(tok, itemList));
    }
    data.put('__agg__', aggMap);
  }

  private static Object computeAgg(AggToken tok, List<Object> items) {
    if (tok.fn == 'count')
      return items.size();
    // Cross-level field: "OpportunityLineItem.TotalPrice" — flatten nested list
    Boolean crossLevel = tok.field != null && tok.field.contains('.');
    Decimal sum = 0;
    Decimal minVal = null;
    Decimal maxVal = null;
    Integer valCount = 0;
    for (Object item : items) {
      if (!(item instanceof Map<String, Object>))
        continue;
      Map<String, Object> itemMap = (Map<String, Object>) item;
      if (crossLevel) {
        Integer dotIdx = tok.field.indexOf('.');
        String childAlias = tok.field.substring(0, dotIdx);
        String childField = tok.field.substring(dotIdx + 1);
        Object childObj = itemMap.get(childAlias);
        if (!(childObj instanceof List<Object>))
          continue;
        for (Object child : (List<Object>) childObj) {
          if (!(child instanceof Map<String, Object>))
            continue;
          Decimal d = toDecimal(((Map<String, Object>) child).get(childField));
          if (d == null)
            continue;
          sum += d;
          valCount++;
          if (minVal == null || d < minVal)
            minVal = d;
          if (maxVal == null || d > maxVal)
            maxVal = d;
        }
      } else {
        Decimal d = toDecimal(itemMap.get(tok.field));
        if (d == null)
          continue;
        sum += d;
        valCount++;
        if (minVal == null || d < minVal)
          minVal = d;
        if (maxVal == null || d > maxVal)
          maxVal = d;
      }
    }
    if (tok.fn == 'sum')
      return sum;
    if (tok.fn == 'min')
      return minVal;
    if (tok.fn == 'max')
      return maxVal;
    if (tok.fn == 'avg')
      return valCount > 0 ? (sum / valCount) : (Decimal) 0;
    return null;
  }

  private static Decimal toDecimal(Object val) {
    if (val == null)
      return null;
    try {
      return Decimal.valueOf(String.valueOf(val));
    } catch (Exception e) {
      return null;
    }
  }

  private static String formatAggregateValue(Object val) {
    if (val == null)
      return '';
    if (val instanceof Integer)
      return String.valueOf((Integer) val);
    if (val instanceof Decimal) {
      Decimal d = (Decimal) val;
      Long longVal = d.longValue();
      return d == Decimal.valueOf(longVal)
        ? String.valueOf(longVal)
        : String.valueOf(d.setScale(2, RoundingMode.HALF_UP));
    }
    return String.valueOf(val);
  }

  // Returns true when a token field part is an aggregate function name.
  // Prevents aggregate tokens from being treated as list expansion triggers.
  private static Boolean isAggregateField(String field) {
    if (String.isBlank(field))
      return false;
    String lower = field.toLowerCase();
    return lower == 'count' ||
      lower.startsWith('sum(') ||
      lower.startsWith('min(') ||
      lower.startsWith('max(') ||
      lower.startsWith('avg(');
  }

  private static String replaceTokens(String text, Map<String, Object> data) {
    if (String.isBlank(text) || !text.contains('{{')) {
      return text;
    }

    String result = text;
    Matcher matcher = MERGE_TOKEN_PATTERN.matcher(text);

    while (matcher.find()) {
      String token = matcher.group(1).trim();
      String value = resolveToken(token, data);
      result = result.replace('{{' + matcher.group(1) + '}}', value);
    }

    return result;
  }

  private static String resolveToken(String token, Map<String, Object> data) {
    // Aggregate tokens (count / sum / min / max / avg) can't navigate into a List,
    // so they're resolved from the pre-computed data["__agg__"][alias][aggKey] map.
    if (data.containsKey('__agg__') && token.contains('.')) {
      Integer dotIdx = token.indexOf('.');
      String aliasCandidate = token.substring(0, dotIdx).trim();
      String fnCandidate = token.substring(dotIdx + 1).trim();
      Map<String, Object> agg = (Map<String, Object>) data.get('__agg__');
      if (agg.containsKey(aliasCandidate)) {
        Map<String, Object> aliasAgg = (Map<String, Object>) agg.get(
          aliasCandidate
        );
        if (aliasAgg.containsKey(fnCandidate)) {
          return formatAggregateValue(aliasAgg.get(fnCandidate));
        }
      }
    }

    List<String> parts = token.split('\\.');
    Object current = data;
    Map<String, Object> parentMap = null;
    String lastKey = null;

    for (String part : parts) {
      if (current instanceof Map<String, Object>) {
        Map<String, Object> currentMap = (Map<String, Object>) current;
        if (currentMap.containsKey(part)) {
          parentMap = currentMap;
          lastKey = part;
          current = currentMap.get(part);
        } else {
          return ''; // Field not found
        }
      } else {
        return ''; // Can't traverse further
      }
    }

    if (current == null) {
      return '';
    }

    // Look up field display type from __types__ metadata embedded by DataFetcher
    // (needed to distinguish Currency from Decimal and MultiPicklist from String)
    String fieldType = null;
    if (
      parentMap != null &&
      lastKey != null &&
      parentMap.containsKey(DocIntentDataFetcher.META_FIELD_TYPES)
    ) {
      Map<String, Object> types = (Map<String, Object>) parentMap.get(
        DocIntentDataFetcher.META_FIELD_TYPES
      );
      if (types.containsKey(lastKey)) {
        fieldType = (String) types.get(lastKey);
      }
    }

    // In multi-currency orgs, use the record's own CurrencyIsoCode so the
    // symbol matches the record's currency, not the running user's default.
    String recordCurrency = null;
    if (
      parentMap != null &&
      parentMap.containsKey(DocIntentDataFetcher.META_RECORD_CURRENCY)
    ) {
      recordCurrency = (String) parentMap.get(
        DocIntentDataFetcher.META_RECORD_CURRENCY
      );
    }

    return DocIntentMergeFieldFormatter.formatValue(
      current,
      fieldType,
      recordCurrency
    );
  }

  /**
   * Wrapper class for lookup results
   */
  public class LookupResult {
    @AuraEnabled
    public String id { get; set; }
    @AuraEnabled
    public String label { get; set; }
    @AuraEnabled
    public String objectType { get; set; }
    @AuraEnabled
    public String subtitle { get; set; }

    public LookupResult(
      String id,
      String label,
      String objectType,
      String subtitle
    ) {
      this.id = id;
      this.label = label;
      this.objectType = objectType;
      this.subtitle = subtitle;
    }
  }

  // Internal work item for iterative merge traversal
  private class MergeWork {
    public Map<String, Object> node;
    public Map<String, Object> ctx;
    public List<Object> output;

    public MergeWork(
      Map<String, Object> n,
      Map<String, Object> c,
      List<Object> o
    ) {
      this.node = n;
      this.ctx = c;
      this.output = o;
    }
  }

  private class AggToken {
    String alias;
    String fn;
    String field; // null for "count"; dotted for cross-level e.g. "OpportunityLineItem.TotalPrice"
    String aggKey; // storage key in __agg__ map: "count", "sum(Amount)", etc.
    AggToken(String a, String f, String fd) {
      alias = a;
      fn = f.toLowerCase();
      field = fd;
      aggKey = fn + (fd != null ? '(' + fd + ')' : '');
    }
  }
}