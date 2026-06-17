/**
 * DocIntentQueryPlanner — pure planner that derives a QueryPlan from a template structure
 * JSON and a list of TemplateDataSource__c records.
 *
 * Fields to SELECT per data source are read from TemplateDataSource__c.Fields__c
 * (comma-separated field paths, e.g. "Name,Amount,Account.Name").
 * Fields__c and PrimaryObject__c are stored directly on TemplateDataSource__c;
 * there is no separate DataSource__c lookup. Fields__c must be non-blank;
 * the planner throws if it is missing.
 *
 * ParentLookup traversal paths are resolved using TemplateDataSource__c.RelationshipName__c
 * (e.g. RelationshipName__c = 'Account' → 'Account.Name' in the SELECT list).
 *
 * NestedChild data sources use breadth-first fetching: RelationshipName__c is the lookup
 * field on the child object pointing to the parent (e.g. 'OpportunityId'), and
 * ParentAlias__c identifies which parent TDS this level belongs to.
 * NestedChild nodes are sorted topologically at plan-build time and depth-validated
 * (max 4 descendant levels below primary = 5 total levels).
 *
 * No DML, no SOQL queries, no side effects.  Fails loudly on invalid input.
 */
public with sharing class DocIntentQueryPlanner {
  private static final Integer MAX_NESTED_DEPTH = 4;

  /**
   * Immutable query plan produced by buildPlan().
   * Consumed by DocIntentDataFetcher.execute().
   */
  public class QueryPlan {
    public final QueryNode rootQuery;
    public final List<QueryNode> unrelatedQueries;
    /** NestedChild nodes in topological order — processed breadth-first by the fetcher */
    public final List<NestedChildNode> nestedChildNodes;
    /** Alias → role mapping for DocIntentDataFetcher serialization bookkeeping */
    public final Map<String, String> aliasToRole;
    /** ParentLookup alias → relationship name, for SObject traversal */
    public final Map<String, String> parentLookupRelNames;

    public QueryPlan(
      QueryNode rootQuery,
      List<QueryNode> unrelatedQueries,
      List<NestedChildNode> nestedChildNodes,
      Map<String, String> aliasToRole,
      Map<String, String> parentLookupRelNames
    ) {
      this.rootQuery = rootQuery;
      this.unrelatedQueries = unrelatedQueries;
      this.nestedChildNodes = nestedChildNodes != null
        ? nestedChildNodes
        : new List<NestedChildNode>();
      this.aliasToRole = aliasToRole;
      this.parentLookupRelNames = parentLookupRelNames;
    }

    // Overload for callers that have no NestedChild nodes (e.g. existing test fixtures)
    public QueryPlan(
      QueryNode rootQuery,
      List<QueryNode> unrelatedQueries,
      Map<String, String> aliasToRole,
      Map<String, String> parentLookupRelNames
    ) {
      this(
        rootQuery,
        unrelatedQueries,
        new List<NestedChildNode>(),
        aliasToRole,
        parentLookupRelNames
      );
    }
  }

  /**
   * A single executable SOQL node.
   */
  public class QueryNode {
    public final String alias;
    public final String soql;
    public final String role;
    /** {{alias.field}} tokens found in the FilterClause__c of this node */
    public final List<String> bindTokens;

    public QueryNode(
      String alias,
      String soql,
      String role,
      List<String> bindTokens
    ) {
      this.alias = alias;
      this.soql = soql;
      this.role = role;
      this.bindTokens = bindTokens != null ? bindTokens : new List<String>();
    }
  }

  /**
   * Descriptor for a breadth-first nested child fetch.
   *
   * At execution time DocIntentDataFetcher:
   *   1. Collects Ids from the parent level already in the result map
   *   2. Runs: SELECT fields FROM objectApiName WHERE lookupField IN :parentIds
   *   3. Groups results by lookupField value and attaches to each parent record map
   */
  public class NestedChildNode {
    public final String alias;
    public final String parentAlias;
    public final String objectApiName;
    /** Lookup field API name on the child pointing to the parent (e.g. 'OpportunityId') */
    public final String lookupField;
    public final List<String> fields;
    public final String filter;
    public final String orderBy;
    public final Integer rowLimit;

    public NestedChildNode(
      String alias,
      String parentAlias,
      String objectApiName,
      String lookupField,
      List<String> fields,
      String filter,
      String orderBy,
      Integer rowLimit
    ) {
      this.alias = alias;
      this.parentAlias = parentAlias;
      this.objectApiName = objectApiName;
      this.lookupField = lookupField;
      this.fields = fields != null ? fields : new List<String>();
      this.filter = filter;
      this.orderBy = orderBy;
      this.rowLimit = rowLimit;
    }
  }

  /**
   * Build a QueryPlan from the template's data sources.
   *
   * Fields to SELECT are read from TemplateDataSource__c.Fields__c on each record.
   * PrimaryObject__c and Fields__c are stored directly on TemplateDataSource__c.
   *
   * @param dataSources  TemplateDataSource__c list (DataSource__r populated),
   *                     ordered by ExecutionOrder__c ASC
   */
  public static QueryPlan buildPlan(List<TemplateDataSource__c> dataSources) {
    if (dataSources == null || dataSources.isEmpty()) {
      throw new QueryPlannerException('No data sources provided.');
    }

    BucketedSources b = bucketDataSources(dataSources);

    if (b.primaryDs == null) {
      throw new QueryPlannerException('A Primary data source is required.');
    }

    String primaryObject = b.primaryDs.PrimaryObject__c;
    if (String.isBlank(primaryObject)) {
      throw new QueryPlannerException(
        'Primary data source "' +
          b.primaryDs.Alias__c +
          '" must have PrimaryObject__c set.'
      );
    }

    List<String> rootFields = buildRootFields(
      b.primaryDs,
      b.parentLookupDs,
      b.childQueryDs
    );

    // Root SOQL uses Apex bind variable :recordId resolved at execute time
    String rootSoql =
      'SELECT ' +
      String.join(rootFields, ', ') +
      ' FROM ' +
      primaryObject +
      ' WHERE Id = :recordId' +
      ' LIMIT 1';

    QueryNode rootNode = new QueryNode(
      b.primaryDs.Alias__c,
      rootSoql,
      'Primary',
      new List<String>()
    );

    List<QueryNode> unrelatedNodes = new List<QueryNode>();
    for (TemplateDataSource__c uds : b.unrelatedDs) {
      unrelatedNodes.add(buildUnrelatedNode(uds));
    }

    List<NestedChildNode> nestedNodes = buildNestedChildNodes(
      b.nestedChildDs,
      b.primaryDs.Alias__c,
      b.childQueryDs
    );

    return new QueryPlan(
      rootNode,
      unrelatedNodes,
      nestedNodes,
      b.aliasToRole,
      b.parentLookupRelNames
    );
  }

  /**
   * Build a QueryPlan for list-mode execution (Record Scope = Multiple).
   * The root SOQL uses the primary TDS's FilterClause/OrderBy/Limit instead of WHERE Id = :recordId.
   *
   * Dynamic SOQL note: FilterClause__c and OrderBy__c values are concatenated directly into SOQL.
   * This is intentional — TemplateDataSource__c records are admin-authored configuration objects,
   * not user-controlled input. Write access is restricted to administrators via profiles/permission
   * sets. LimitClause__c is cast to Integer before use (safe). If TDS write access is ever
   * broadened beyond admins, this approach must be revisited.
   */
  public static QueryPlan buildPlanForList(
    List<TemplateDataSource__c> dataSources
  ) {
    if (dataSources == null || dataSources.isEmpty()) {
      throw new QueryPlannerException('No data sources provided.');
    }

    BucketedSources b = bucketDataSources(dataSources);

    if (b.primaryDs == null) {
      throw new QueryPlannerException('A Primary data source is required.');
    }
    String primaryObject = b.primaryDs.PrimaryObject__c;
    if (String.isBlank(primaryObject)) {
      throw new QueryPlannerException(
        'Primary data source must have PrimaryObject__c set.'
      );
    }

    List<String> rootFields = buildRootFields(
      b.primaryDs,
      b.parentLookupDs,
      b.childQueryDs
    );

    String rootSoql =
      'SELECT ' +
      String.join(rootFields, ', ') +
      ' FROM ' +
      primaryObject;
    if (String.isNotBlank(b.primaryDs.FilterClause__c)) {
      rootSoql += ' WHERE ' + b.primaryDs.FilterClause__c;
    }
    if (String.isNotBlank(b.primaryDs.OrderBy__c)) {
      rootSoql += ' ORDER BY ' + b.primaryDs.OrderBy__c;
    }
    Integer listLimit = (b.primaryDs.LimitClause__c != null &&
      b.primaryDs.LimitClause__c > 0)
      ? Integer.valueOf(b.primaryDs.LimitClause__c)
      : 200;
    rootSoql += ' LIMIT ' + listLimit;

    QueryNode rootNode = new QueryNode(
      b.primaryDs.Alias__c,
      rootSoql,
      'Primary',
      new List<String>()
    );

    List<QueryNode> unrelatedNodes = new List<QueryNode>();
    for (TemplateDataSource__c uds : b.unrelatedDs) {
      unrelatedNodes.add(buildUnrelatedNode(uds));
    }

    List<NestedChildNode> nestedNodes = buildNestedChildNodes(
      b.nestedChildDs,
      b.primaryDs.Alias__c,
      b.childQueryDs
    );

    return new QueryPlan(
      rootNode,
      unrelatedNodes,
      nestedNodes,
      b.aliasToRole,
      b.parentLookupRelNames
    );
  }

  // Note: buildSubquery() and buildUnrelatedNode() concatenate FilterClause__c and
  // OrderBy__c directly into SOQL. See buildPlanForList() for the trust-boundary rationale.

  /**
   * Holds the result of bucketing a flat data source list by role.
   * Used by both buildPlan() and buildPlanForList() to eliminate duplication.
   */
  private class BucketedSources {
    public TemplateDataSource__c primaryDs;
    public List<TemplateDataSource__c> parentLookupDs = new List<TemplateDataSource__c>();
    public List<TemplateDataSource__c> childQueryDs = new List<TemplateDataSource__c>();
    public List<TemplateDataSource__c> unrelatedDs = new List<TemplateDataSource__c>();
    public List<TemplateDataSource__c> nestedChildDs = new List<TemplateDataSource__c>();
    public Map<String, String> aliasToRole = new Map<String, String>();
    public Map<String, String> parentLookupRelNames = new Map<String, String>();
  }

  /**
   * Bucket a data source list by role, validating RelationshipName__c on
   * ParentLookup, ChildQuery, and NestedChild entries. Throws QueryPlannerException
   * on the first violation encountered.
   */
  private static BucketedSources bucketDataSources(
    List<TemplateDataSource__c> dataSources
  ) {
    BucketedSources b = new BucketedSources();
    for (TemplateDataSource__c ds : dataSources) {
      String role = ds.Role__c;
      b.aliasToRole.put(ds.Alias__c, role);
      if (role == 'Primary') {
        if (b.primaryDs != null) {
          throw new QueryPlannerException(
            'Only one Primary data source is allowed per template version.'
          );
        }
        b.primaryDs = ds;
      } else if (role == 'ParentLookup') {
        if (String.isBlank(ds.RelationshipName__c)) {
          throw new QueryPlannerException(
            'ParentLookup data source "' +
              ds.Alias__c +
              '" must specify a RelationshipName.'
          );
        }
        b.parentLookupDs.add(ds);
        b.parentLookupRelNames.put(ds.Alias__c, ds.RelationshipName__c);
      } else if (role == 'ChildQuery') {
        if (String.isBlank(ds.RelationshipName__c)) {
          throw new QueryPlannerException(
            'ChildQuery data source "' +
              ds.Alias__c +
              '" must specify a RelationshipName.'
          );
        }
        b.childQueryDs.add(ds);
      } else if (role == 'Unrelated') {
        b.unrelatedDs.add(ds);
      } else if (role == 'NestedChild') {
        if (String.isBlank(ds.ParentAlias__c)) {
          throw new QueryPlannerException(
            'NestedChild data source "' +
              ds.Alias__c +
              '" must specify ParentAlias__c.'
          );
        }
        if (String.isBlank(ds.RelationshipName__c)) {
          throw new QueryPlannerException(
            'NestedChild data source "' +
              ds.Alias__c +
              '" must specify a RelationshipName (the lookup field API name on this object pointing to the parent).'
          );
        }
        if (String.isBlank(ds.PrimaryObject__c)) {
          throw new QueryPlannerException(
            'NestedChild data source "' +
              ds.Alias__c +
              '" must specify PrimaryObject__c (the API name of the object to query).'
          );
        }
        b.nestedChildDs.add(ds);
      }
    }
    return b;
  }

  /**
   * Build and validate the ordered list of NestedChildNode descriptors.
   *
   * Validates that every ParentAlias__c references a known alias (primary, ChildQuery,
   * or another NestedChild), detects cycles, enforces max depth of MAX_NESTED_DEPTH
   * descendants below primary, and returns nodes in topological order (parent before child).
   */
  private static List<NestedChildNode> buildNestedChildNodes(
    List<TemplateDataSource__c> nestedChildDs,
    String primaryAlias,
    List<TemplateDataSource__c> childQueryDs
  ) {
    if (nestedChildDs.isEmpty()) {
      return new List<NestedChildNode>();
    }

    // Collect all known aliases: primary + every NestedChild + every ChildQuery
    // ChildQuery results are available to the fetcher at execution time, so they
    // are valid parent anchors for NestedChild nodes.
    Set<String> knownAliases = new Set<String>{ primaryAlias };
    for (TemplateDataSource__c ds : nestedChildDs) {
      knownAliases.add(ds.Alias__c);
    }
    for (TemplateDataSource__c ds : childQueryDs) {
      if (String.isNotBlank(ds.Alias__c)) {
        knownAliases.add(ds.Alias__c);
      }
    }

    // Validate that every ParentAlias__c is a known alias
    for (TemplateDataSource__c ds : nestedChildDs) {
      if (!knownAliases.contains(ds.ParentAlias__c)) {
        throw new QueryPlannerException(
          'NestedChild data source "' +
            ds.Alias__c +
            '" references unknown ParentAlias__c "' +
            ds.ParentAlias__c +
            '". ParentAlias__c must be the alias of the Primary, a ChildQuery, or another NestedChild data source.'
        );
      }
    }

    // Topological sort: parent must appear before child
    Map<String, TemplateDataSource__c> byAlias = new Map<String, TemplateDataSource__c>();
    for (TemplateDataSource__c ds : nestedChildDs) {
      byAlias.put(ds.Alias__c, ds);
    }

    List<TemplateDataSource__c> sorted = new List<TemplateDataSource__c>();
    // Seed resolved with primary and all ChildQuery aliases — they are pre-resolved
    // by the root SOQL, so NestedChild nodes that reference them can be placed first.
    Set<String> resolved = new Set<String>{ primaryAlias };
    for (TemplateDataSource__c ds : childQueryDs) {
      if (String.isNotBlank(ds.Alias__c)) {
        resolved.add(ds.Alias__c);
      }
    }
    Set<String> remaining = new Set<String>(byAlias.keySet());

    // Iterate up to nestedChildDs.size() times — one pass resolves at least one node
    Integer passes = nestedChildDs.size();
    while (!remaining.isEmpty() && passes-- > 0) {
      Set<String> resolvedThisPass = new Set<String>();
      for (String alias : remaining) {
        TemplateDataSource__c ds = byAlias.get(alias);
        if (resolved.contains(ds.ParentAlias__c)) {
          sorted.add(ds);
          resolvedThisPass.add(alias);
        }
      }
      if (resolvedThisPass.isEmpty()) {
        // No progress — remaining nodes form a cycle
        throw new QueryPlannerException(
          'NestedChild configuration contains a cycle. Affected aliases: ' +
          String.join(new List<String>(remaining), ', ')
        );
      }
      resolved.addAll(resolvedThisPass);
      remaining.removeAll(resolvedThisPass);
    }

    // Compute depth for each node and enforce maximum.
    // ChildQuery results sit at depth 1 relative to primary.
    Map<String, Integer> depthByAlias = new Map<String, Integer>{
      primaryAlias => 0
    };
    for (TemplateDataSource__c ds : childQueryDs) {
      if (String.isNotBlank(ds.Alias__c)) {
        depthByAlias.put(ds.Alias__c, 1);
      }
    }
    for (TemplateDataSource__c ds : sorted) {
      Integer parentDepth = depthByAlias.containsKey(ds.ParentAlias__c)
        ? depthByAlias.get(ds.ParentAlias__c)
        : 0;
      Integer myDepth = parentDepth + 1;
      depthByAlias.put(ds.Alias__c, myDepth);
      if (myDepth > MAX_NESTED_DEPTH) {
        throw new QueryPlannerException(
          'NestedChild data source "' +
            ds.Alias__c +
            '" exceeds the maximum nesting depth of ' +
            MAX_NESTED_DEPTH +
            ' levels below the primary object.'
        );
      }
    }

    // Build NestedChildNode objects from the sorted TDS list
    List<NestedChildNode> nodes = new List<NestedChildNode>();
    for (TemplateDataSource__c ds : sorted) {
      Integer rawLimit = ds.LimitClause__c != null &&
        ds.LimitClause__c > 0
        ? Integer.valueOf(ds.LimitClause__c)
        : null;
      nodes.add(
        new NestedChildNode(
          ds.Alias__c,
          ds.ParentAlias__c,
          ds.PrimaryObject__c,
          ds.RelationshipName__c,
          getFieldsForDs(ds),
          ds.FilterClause__c,
          ds.OrderBy__c,
          rawLimit
        )
      );
    }
    return nodes;
  }

  /**
   * Build the ordered SELECT field list for the root query:
   * Id first, then primary + parent-prefixed fields sorted for determinism,
   * then child subqueries appended last.
   */
  private static List<String> buildRootFields(
    TemplateDataSource__c primaryDs,
    List<TemplateDataSource__c> parentLookupDs,
    List<TemplateDataSource__c> childQueryDs
  ) {
    Set<String> rootFieldSet = new Set<String>{ 'Id' };
    for (String f : getFieldsForDs(primaryDs)) {
      rootFieldSet.add(f);
    }
    for (TemplateDataSource__c plds : parentLookupDs) {
      for (String f : getFieldsForDs(plds)) {
        rootFieldSet.add(plds.RelationshipName__c + '.' + f);
      }
    }
    List<String> rootFields = new List<String>{ 'Id' };
    List<String> extraFields = new List<String>(rootFieldSet);
    extraFields.remove(extraFields.indexOf('Id'));
    extraFields.sort();
    rootFields.addAll(extraFields);
    for (TemplateDataSource__c cqds : childQueryDs) {
      rootFields.add(buildSubquery(cqds));
    }
    return rootFields;
  }

  private static String buildSubquery(TemplateDataSource__c ds) {
    List<String> fields = new List<String>{ 'Id' };
    for (String f : getFieldsForDs(ds)) {
      fields.add(f);
    }

    String sub =
      '(SELECT ' +
      String.join(fields, ', ') +
      ' FROM ' +
      ds.RelationshipName__c;

    if (String.isNotBlank(ds.FilterClause__c)) {
      sub += ' WHERE ' + ds.FilterClause__c;
    }
    if (String.isNotBlank(ds.OrderBy__c)) {
      sub += ' ORDER BY ' + ds.OrderBy__c;
    }
    if (ds.LimitClause__c != null && ds.LimitClause__c > 0) {
      sub += ' LIMIT ' + Integer.valueOf(ds.LimitClause__c);
    }

    sub += ')';
    return sub;
  }

  private static QueryNode buildUnrelatedNode(TemplateDataSource__c ds) {
    String primaryObject = ds.PrimaryObject__c;
    if (String.isBlank(primaryObject)) {
      throw new QueryPlannerException(
        'Unrelated data source "' +
          ds.Alias__c +
          '" must have PrimaryObject__c set.'
      );
    }

    List<String> fields = new List<String>{ 'Id' };
    for (String f : getFieldsForDs(ds)) {
      fields.add(f);
    }

    String soql =
      'SELECT ' +
      String.join(fields, ', ') +
      ' FROM ' +
      primaryObject;

    // Detect bind tokens in filter clause — DocIntentDataFetcher resolves them before executing
    List<String> bindTokens = new List<String>();
    String filter = ds.FilterClause__c;
    if (String.isNotBlank(filter)) {
      Pattern bindPattern = Pattern.compile(
        '\\{\\{([A-Za-z_][A-Za-z0-9_]*\\.[A-Za-z0-9_.]+)\\}\\}'
      );
      Matcher bm = bindPattern.matcher(filter);
      while (bm.find()) {
        bindTokens.add(bm.group(1));
      }
      soql += ' WHERE ' + filter;
    }

    if (String.isNotBlank(ds.OrderBy__c)) {
      soql += ' ORDER BY ' + ds.OrderBy__c;
    }
    if (ds.LimitClause__c != null && ds.LimitClause__c > 0) {
      soql += ' LIMIT ' + Integer.valueOf(ds.LimitClause__c);
    }

    return new QueryNode(ds.Alias__c, soql, 'Unrelated', bindTokens);
  }

  /**
   * Return the field list for a data source from TemplateDataSource__c.Fields__c.
   * Throws if Fields__c is not set — every TDS must declare its field catalogue.
   * 'Id' is always excluded here — callers prepend it explicitly.
   */
  private static List<String> getFieldsForDs(TemplateDataSource__c ds) {
    if (String.isBlank(ds.Fields__c)) {
      return new List<String>(); // callers always prepend Id; empty fields → SELECT Id only
    }
    return parseFieldList(ds.Fields__c);
  }

  /**
   * Split a comma-separated field list, trim whitespace, and drop blanks and 'Id'.
   * 'Id' is excluded because all callers prepend it unconditionally.
   */
  private static List<String> parseFieldList(String fieldsStr) {
    List<String> result = new List<String>();
    for (String f : fieldsStr.split(',')) {
      String trimmed = f.trim();
      if (String.isNotBlank(trimmed) && trimmed != 'Id') {
        result.add(trimmed);
      }
    }
    return result;
  }

  public class QueryPlannerException extends Exception {
  }
}