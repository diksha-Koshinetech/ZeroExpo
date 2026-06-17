/**
 * Controller for merge field operations in DocIntent Builder
 * Provides record lookup and merge token replacement functionality
 */
public with sharing class DocIntentMergeController {
  /**
   * Search for Accounts by name
   */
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

  /**
   * Search for Contacts by name
   */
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

  /**
   * Search records for any object type
   */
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

    // Detect the name field (may be null for objects like Contract where the
    // name field is an auto-number that isn't useful for free-text search).
    String nameFieldApi;
    Map<String, Schema.SObjectField> fieldMap = describe.fields.getMap();
    for (String fieldApi : fieldMap.keySet()) {
      Schema.DescribeFieldResult fd = fieldMap.get(fieldApi).getDescribe();
      if (fd != null && fd.isNameField()) {
        nameFieldApi = fieldApi;
        break;
      }
    }

    // Detect whether the search term looks like a Salesforce record ID
    // (15 or 18 alphanumeric characters). If so, attempt a direct Id lookup
    // regardless of whether a name field exists.
    Boolean isIdLike =
      (searchTerm.length() == 15 || searchTerm.length() == 18) &&
      searchTerm.isAlphanumeric();

    Set<String> seenIds = new Set<String>();

    // --- Name-field search (skipped when object has no usable name field) ---
    if (String.isNotBlank(nameFieldApi)) {
      try {
        String searchPattern = '%' + searchTerm + '%';
        String query =
          'SELECT Id, ' +
          nameFieldApi +
          ' FROM ' +
          objectApiName +
          ' WHERE ' +
          nameFieldApi +
          ' LIKE :searchPattern ORDER BY ' +
          nameFieldApi +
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
                (String) record.get(nameFieldApi),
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
    // Run when: the search term looks like a Salesforce ID, OR no name field
    // exists (so name search was skipped and we must try something).
    if (isIdLike || String.isBlank(nameFieldApi)) {
      try {
        String query =
          'SELECT Id, ' +
          (String.isNotBlank(nameFieldApi) ? nameFieldApi : 'Id') +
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
            String displayLabel = String.isNotBlank(nameFieldApi)
              ? (String) record.get(nameFieldApi)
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

    if (results.isEmpty() && String.isBlank(nameFieldApi) && !isIdLike) {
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

  /**
   * Merge template JSON with record data
   */
  @AuraEnabled
  public static String mergeTemplate(String templateJson, String recordData) {
    Map<String, Object> template = (Map<String, Object>) JSON.deserializeUntyped(
      templateJson
    );
    Map<String, Object> data = (Map<String, Object>) JSON.deserializeUntyped(
      recordData
    );

    // Build global conditions lookup from the conditions[] array at the template root
    Map<String, Map<String, Object>> globalConditions = buildGlobalConditions(
      template
    );

    if (template.containsKey('nodes')) {
      List<Object> nodes = (List<Object>) template.get('nodes');
      template.put('nodes', mergeNodesIterative(nodes, data, globalConditions));
    }
    if (template.containsKey('header')) {
      List<Object> headerNodes = (List<Object>) template.get('header');
      template.put(
        'header',
        mergeNodesIterative(headerNodes, data, globalConditions)
      );
    }
    if (template.containsKey('footer')) {
      List<Object> footerNodes = (List<Object>) template.get('footer');
      template.put(
        'footer',
        mergeNodesIterative(footerNodes, data, globalConditions)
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
   * Recursively merge nodes
   */
  private static List<Object> mergeNodes(
    List<Object> nodes,
    Map<String, Object> data
  ) {
    List<Object> mergedNodes = new List<Object>();

    for (Object nodeObj : nodes) {
      Map<String, Object> node = (Map<String, Object>) nodeObj;
      Map<String, Object> mergedNode = new Map<String, Object>(node);

      // Merge value field if it exists
      if (node.containsKey('value')) {
        String value = (String) node.get('value');
        mergedNode.put('value', replaceTokens(value, data));
      }

      // Merge label field if it exists
      if (node.containsKey('label')) {
        String label = (String) node.get('label');
        mergedNode.put('label', replaceTokens(label, data));
      }

      // Recursively merge children
      if (node.containsKey('children')) {
        List<Object> children = (List<Object>) node.get('children');
        if (children != null && !children.isEmpty()) {
          mergedNode.put('children', mergeNodes(children, data));
        }
      }

      mergedNodes.add(mergedNode);
    }

    return mergedNodes;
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
    Map<String, Map<String, Object>> globalConditions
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
      String tok = extractListRootFromText((String) node.get('value'));
      if (tok != null && dataHasListForKey(data, tok))
        return tok;
    }
    if (node.containsKey('label') && node.get('label') instanceof String) {
      String tok = extractListRootFromText((String) node.get('label'));
      if (tok != null && dataHasListForKey(data, tok))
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
          String tok = extractListRootFromText((String) child.get('value'));
          if (tok != null && dataHasListForKey(data, tok))
            return tok;
        }
        if (
          child.containsKey('label') && child.get('label') instanceof String
        ) {
          String tok = extractListRootFromText((String) child.get('label'));
          if (tok != null && dataHasListForKey(data, tok))
            return tok;
        }
      }
    }

    return null;
  }

  /**
   * Check whether the provided data map contains a list under the given key.
   * This will check top-level keys and one level of nested maps (e.g., primary object wrapper).
   */
  private static Boolean dataHasListForKey(
    Map<String, Object> data,
    String key
  ) {
    return resolveListFromData(data, key) != null;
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
   * Extract the root alias name from the first merge token in text.
   * Stops at the first dot so that aliases containing spaces (e.g. "Opportunity Product")
   * are returned in full: {{Opportunity Product.Name}} -> "Opportunity Product".
   */
  private static String extractListRootFromText(String text) {
    if (String.isBlank(text) || !text.contains('{{'))
      return null;
    // Match everything between {{ and the first dot (the alias, which may contain spaces).
    Pattern tokenPattern = Pattern.compile('\\{\\{\\s*([^.}]+)\\.');
    Matcher m = tokenPattern.matcher(text);
    if (m.find()) {
      return m.group(1).trim();
    }
    return null;
  }

  /**
   * Replace merge tokens like {{Account.Name}} with actual values
   */
  private static String replaceTokens(String text, Map<String, Object> data) {
    if (String.isBlank(text) || !text.contains('{{')) {
      return text;
    }

    String result = text;
    Pattern tokenPattern = Pattern.compile('\\{\\{([^}]+)\\}\\}');
    Matcher matcher = tokenPattern.matcher(text);

    while (matcher.find()) {
      String token = matcher.group(1).trim();
      String value = resolveToken(token, data);
      result = result.replace('{{' + matcher.group(1) + '}}', value);
    }

    return result;
  }

  /**
   * Resolve a token path like "Account.Name" or "Contact.Email"
   */
  private static String resolveToken(String token, Map<String, Object> data) {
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
}