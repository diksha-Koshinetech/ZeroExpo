@IsTest
private class DocIntentQueryPlannerTest {
  private static Template__c insertTemplate() {
    Template__c t = new Template__c(
      Label__c = 'QP Test Template',
      TemplateKey__c = 'qp_test_' + System.currentTimeMillis()
    );
    insert t;
    return t;
  }

  private static TemplateVersion__c insertVersion(Id templateId) {
    TemplateVersion__c tv = new TemplateVersion__c(
      Template__c = templateId,
      IsActive__c = false
    );
    insert tv;
    return tv;
  }

  private static TemplateDataSource__c insertTDS(
    Id versionId,
    String primaryObject,
    String fields,
    String alias,
    String role,
    String relName,
    String filter,
    Decimal limitVal,
    Integer order
  ) {
    TemplateDataSource__c tds = new TemplateDataSource__c(
      TemplateVersion__c = versionId,
      PrimaryObject__c = primaryObject,
      Fields__c = fields,
      Alias__c = alias,
      Role__c = role,
      RelationshipName__c = relName,
      FilterClause__c = filter,
      LimitClause__c = limitVal,
      ExecutionOrder__c = order,
      IsActive__c = true
    );
    insert tds;
    return tds;
  }

  private static List<TemplateDataSource__c> queryTDS(Id versionId) {
    return [
      SELECT
        Id,
        Alias__c,
        Role__c,
        RelationshipName__c,
        FilterClause__c,
        OrderBy__c,
        LimitClause__c,
        ExecutionOrder__c,
        IsActive__c,
        PrimaryObject__c,
        Fields__c
      FROM TemplateDataSource__c
      WHERE TemplateVersion__c = :versionId
      ORDER BY ExecutionOrder__c ASC NULLS LAST
    ];
  }

  @IsTest
  static void buildPlan_nullList_throws() {
    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(null);
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
    }
    System.assert(threw, 'Null data source list should throw.');
  }

  @IsTest
  static void buildPlan_emptyList_throws() {
    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(new List<TemplateDataSource__c>());
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
    }
    System.assert(threw, 'Empty data source list should throw.');
  }

  @IsTest
  static void buildPlan_noPrimary_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(tv.Id, 'Account', null, 'Acct', 'Unrelated', null, null, null, 1);

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDS(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('Primary'),
        'Error should mention Primary.'
      );
    }
    System.assert(threw, 'Missing Primary should throw.');
  }

  @IsTest
  static void buildPlan_twoPrimaries_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(tv.Id, 'Account', 'Name', 'Acct', 'Primary', null, null, null, 1);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      2
    );

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDS(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
    }
    System.assert(threw, 'Two Primary sources should throw.');
  }

  @IsTest
  static void buildPlan_parentLookupMissingRelName_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'Account',
      'Name',
      'Acct',
      'ParentLookup',
      null,
      null,
      null,
      2
    );

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDS(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('RelationshipName'),
        'Error should mention RelationshipName.'
      );
    }
    System.assert(threw, 'ParentLookup without RelationshipName should throw.');
  }

  @IsTest
  static void buildPlan_childQueryMissingRelName_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice',
      'Lines',
      'ChildQuery',
      null,
      null,
      null,
      2
    );

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDS(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
    }
    System.assert(threw, 'ChildQuery without RelationshipName should throw.');
  }

  @IsTest
  static void buildPlan_primaryOnly_correctSoql() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Account',
      'Name,Industry',
      'Acct',
      'Primary',
      null,
      null,
      null,
      1
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    System.assertNotEquals(null, plan);
    System.assertNotEquals(null, plan.rootQuery);
    System.assertEquals('Acct', plan.rootQuery.alias);
    System.assertEquals('Primary', plan.rootQuery.role);

    String soql = plan.rootQuery.soql;
    System.assert(
      soql.contains('FROM Account'),
      'SOQL should SELECT FROM Account.'
    );
    System.assert(
      soql.contains('WHERE Id = :recordId'),
      'SOQL should have Id bind.'
    );
    System.assert(soql.contains('Name'), 'SOQL should include Name.');
    System.assert(soql.contains('Industry'), 'SOQL should include Industry.');
    System.assertEquals(0, plan.unrelatedQueries.size());
  }

  @IsTest
  static void buildPlan_parentLookup_prefixesRelName() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Amount',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'Account',
      'Name,BillingCity',
      'Acct',
      'ParentLookup',
      'Account',
      null,
      null,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    String soql = plan.rootQuery.soql;
    System.assert(
      soql.contains('Account.BillingCity'),
      'ParentLookup field should be prefixed.'
    );
    System.assert(
      soql.contains('Account.Name'),
      'ParentLookup Name should be prefixed.'
    );
    System.assert(
      soql.contains('Amount'),
      'Primary field Amount should be in root.'
    );
    System.assert(
      plan.parentLookupRelNames.get('Acct') == 'Account',
      'parentLookupRelNames should map Acct → Account.'
    );
  }

  @IsTest
  static void buildPlan_childQuery_appendsSubquery() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Amount',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice',
      'Lines',
      'ChildQuery',
      'OpportunityLineItems',
      null,
      10,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    String soql = plan.rootQuery.soql;
    System.assert(soql.contains('(SELECT'), 'SOQL should have a subquery.');
    System.assert(
      soql.contains('FROM OpportunityLineItems'),
      'Subquery should reference child rel.'
    );
    System.assert(
      soql.contains('UnitPrice'),
      'Subquery should include UnitPrice.'
    );
    System.assert(
      soql.contains('LIMIT 10'),
      'Subquery should honour LimitClause.'
    );
  }

  @IsTest
  static void buildPlan_unrelated_separateNodeWithBindTokens() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(tv.Id, 'Account', 'Name', 'Acct', 'Primary', null, null, null, 1);
    insertTDS(
      tv.Id,
      'Contact',
      'LastName',
      'Con',
      'Unrelated',
      null,
      'AccountId = {{Acct.Id}}',
      null,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    System.assertEquals(
      1,
      plan.unrelatedQueries.size(),
      'One unrelated node expected.'
    );
    DocIntentQueryPlanner.QueryNode uNode = plan.unrelatedQueries[0];
    System.assertEquals('Con', uNode.alias);
    System.assertEquals('Unrelated', uNode.role);
    System.assert(
      uNode.soql.contains('FROM Contact'),
      'Unrelated SOQL should target Contact.'
    );
    System.assert(
      uNode.soql.contains('LastName'),
      'Unrelated SOQL should include LastName.'
    );
    System.assertEquals(1, uNode.bindTokens.size(), 'One bind token expected.');
    System.assertEquals('Acct.Id', uNode.bindTokens[0]);
  }

  @IsTest
  static void buildPlan_aliasToRoleMapPopulated() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'Account',
      'Name',
      'Acct',
      'ParentLookup',
      'Account',
      null,
      null,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    System.assertEquals('Primary', plan.aliasToRole.get('Opp'));
    System.assertEquals('ParentLookup', plan.aliasToRole.get('Acct'));
  }

  @IsTest
  static void buildPlanForList_nullList_throws() {
    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlanForList(null);
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
    }
    System.assert(threw, 'Null data source list should throw.');
  }

  @IsTest
  static void buildPlanForList_emptyList_throws() {
    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlanForList(new List<TemplateDataSource__c>());
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
    }
    System.assert(threw, 'Empty data source list should throw.');
  }

  @IsTest
  static void buildPlanForList_noPrimary_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(tv.Id, 'Account', null, 'Acct', 'Unrelated', null, null, null, 1);

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlanForList(queryTDS(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('Primary'),
        'Error should mention Primary.'
      );
    }
    System.assert(threw, 'Missing Primary should throw.');
  }

  @IsTest
  static void buildPlanForList_parentLookupMissingRelName_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'Account',
      'Name',
      'Acct',
      'ParentLookup',
      null,
      null,
      null,
      2
    );

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlanForList(queryTDS(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('RelationshipName'),
        'Error should mention RelationshipName.'
      );
    }
    System.assert(threw, 'ParentLookup without RelationshipName should throw.');
  }

  @IsTest
  static void buildPlanForList_childQueryMissingRelName_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice',
      'Lines',
      'ChildQuery',
      null,
      null,
      null,
      2
    );

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlanForList(queryTDS(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
    }
    System.assert(threw, 'ChildQuery without RelationshipName should throw.');
  }

  @IsTest
  static void buildPlanForList_primaryOnly_defaultLimit200() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Account',
      'Name,Industry',
      'Accts',
      'Primary',
      null,
      null,
      null,
      1
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlanForList(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    System.assertNotEquals(null, plan);
    System.assertEquals('Accts', plan.rootQuery.alias);
    String soql = plan.rootQuery.soql;
    System.assert(soql.startsWith('SELECT'), 'SOQL should start with SELECT.');
    System.assert(soql.contains('FROM Account'), 'SOQL should FROM Account.');
    System.assert(soql.contains('Name'), 'SOQL should include Name.');
    System.assert(soql.contains('Industry'), 'SOQL should include Industry.');
    System.assert(
      !soql.contains(':recordId'),
      'List-mode SOQL must not contain :recordId bind.'
    );
    System.assert(soql.contains('LIMIT 200'), 'Default LIMIT should be 200.');
    System.assertEquals(0, plan.unrelatedQueries.size());
  }

  @IsTest
  static void buildPlanForList_withFilterOrderByLimit_correctSoql() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name,Amount',
      'Opps',
      'Primary',
      null,
      'StageName = \'Closed Won\'',
      50,
      1
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlanForList(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    String soql = plan.rootQuery.soql;
    System.assert(
      soql.contains('WHERE StageName'),
      'SOQL should include WHERE clause.'
    );
    System.assert(
      soql.contains('LIMIT 50'),
      'SOQL should honour explicit LimitClause.'
    );
  }

  @IsTest
  static void buildPlanForList_withUnrelated_separateQueryNode() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Account',
      'Name',
      'Accts',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertTDS(
      tv.Id,
      'Contact',
      'LastName',
      'Cons',
      'Unrelated',
      null,
      null,
      null,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlanForList(
      queryTDS(tv.Id)
    );
    Test.stopTest();

    System.assertEquals(1, plan.unrelatedQueries.size());
    DocIntentQueryPlanner.QueryNode node = plan.unrelatedQueries[0];
    System.assertEquals('Cons', node.alias);
    System.assertEquals('Unrelated', node.role);
    System.assert(node.soql.contains('FROM Contact'));
  }

  // ── NestedChild tests ─────────────────────────────────────────────────────

  private static TemplateDataSource__c insertNestedChildTDS(
    Id versionId,
    String primaryObject,
    String fields,
    String alias,
    String relName,
    String parentAlias,
    String filter,
    Decimal limitVal,
    Integer order
  ) {
    TemplateDataSource__c tds = new TemplateDataSource__c(
      TemplateVersion__c = versionId,
      PrimaryObject__c = primaryObject,
      Fields__c = fields,
      Alias__c = alias,
      Role__c = 'NestedChild',
      RelationshipName__c = relName,
      ParentAlias__c = parentAlias,
      FilterClause__c = filter,
      LimitClause__c = limitVal,
      ExecutionOrder__c = order,
      IsActive__c = true
    );
    insert tds;
    return tds;
  }

  private static List<TemplateDataSource__c> queryTDSWithParentAlias(
    Id versionId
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
        IsActive__c,
        PrimaryObject__c,
        Fields__c
      FROM TemplateDataSource__c
      WHERE TemplateVersion__c = :versionId
      ORDER BY ExecutionOrder__c ASC NULLS LAST
    ];
  }

  @IsTest
  static void nestedChild_missingParentAlias_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    // Insert NestedChild without ParentAlias__c (blank)
    TemplateDataSource__c tds = new TemplateDataSource__c(
      TemplateVersion__c = tv.Id,
      PrimaryObject__c = 'OpportunityLineItem',
      Fields__c = 'UnitPrice',
      Alias__c = 'Lines',
      Role__c = 'NestedChild',
      RelationshipName__c = 'OpportunityId',
      ParentAlias__c = null,
      ExecutionOrder__c = 2,
      IsActive__c = true
    );
    insert tds;

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDSWithParentAlias(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('ParentAlias__c'),
        'Error should mention ParentAlias__c.'
      );
    }
    System.assert(threw, 'NestedChild without ParentAlias__c should throw.');
  }

  @IsTest
  static void nestedChild_missingRelationshipName_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    TemplateDataSource__c tds = new TemplateDataSource__c(
      TemplateVersion__c = tv.Id,
      PrimaryObject__c = 'OpportunityLineItem',
      Fields__c = 'UnitPrice',
      Alias__c = 'Lines',
      Role__c = 'NestedChild',
      RelationshipName__c = null,
      ParentAlias__c = 'Opp',
      ExecutionOrder__c = 2,
      IsActive__c = true
    );
    insert tds;

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDSWithParentAlias(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('RelationshipName'),
        'Error should mention RelationshipName.'
      );
    }
    System.assert(threw, 'NestedChild without RelationshipName should throw.');
  }

  @IsTest
  static void nestedChild_missingPrimaryObject_throws() {
    // PrimaryObject__c is required at the DB level so we cannot insert a null value.
    // Build both TDS objects in-memory and pass directly to buildPlan() to test
    // the planner-level validation of a blank PrimaryObject__c on a NestedChild.
    TemplateDataSource__c primaryTds = new TemplateDataSource__c(
      PrimaryObject__c = 'Opportunity',
      Fields__c = 'Name',
      Alias__c = 'Opp',
      Role__c = 'Primary',
      ExecutionOrder__c = 1
    );
    TemplateDataSource__c nestedTds = new TemplateDataSource__c(
      PrimaryObject__c = '',
      Fields__c = 'UnitPrice',
      Alias__c = 'Lines',
      Role__c = 'NestedChild',
      RelationshipName__c = 'OpportunityId',
      ParentAlias__c = 'Opp',
      ExecutionOrder__c = 2
    );

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(
        new List<TemplateDataSource__c>{ primaryTds, nestedTds }
      );
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('PrimaryObject__c'),
        'Error should mention PrimaryObject__c.'
      );
    }
    System.assert(threw, 'NestedChild without PrimaryObject__c should throw.');
  }

  @IsTest
  static void nestedChild_unknownParentAlias_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertNestedChildTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice',
      'Lines',
      'OpportunityId',
      'DoesNotExist',
      null,
      null,
      2
    );

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDSWithParentAlias(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('DoesNotExist'),
        'Error should name the unknown alias.'
      );
    }
    System.assert(threw, 'Unknown ParentAlias__c should throw.');
  }

  @IsTest
  static void nestedChild_exceedsMaxDepth_throws() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(tv.Id, 'Account', 'Name', 'Acct', 'Primary', null, null, null, 1);
    // Build 5 descendant levels (depth 1-5; max allowed = 4)
    String[] aliases = new List<String>{ 'L1', 'L2', 'L3', 'L4', 'L5' };
    String[] parents = new List<String>{ 'Acct', 'L1', 'L2', 'L3', 'L4' };
    for (Integer i = 0; i < 5; i++) {
      insertNestedChildTDS(
        tv.Id,
        'Contact',
        'LastName',
        aliases[i],
        'AccountId',
        parents[i],
        null,
        null,
        i + 2
      );
    }

    Boolean threw = false;
    try {
      DocIntentQueryPlanner.buildPlan(queryTDSWithParentAlias(tv.Id));
    } catch (DocIntentQueryPlanner.QueryPlannerException ex) {
      threw = true;
      System.assert(
        ex.getMessage().contains('depth') ||
        ex.getMessage().contains('nesting'),
        'Error should mention depth.'
      );
    }
    System.assert(threw, 'Depth exceeding 4 should throw.');
  }

  @IsTest
  static void nestedChild_singleLevel_planBuildsCorrectly() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name,Amount',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertNestedChildTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice,Quantity',
      'Lines',
      'OpportunityId',
      'Opp',
      null,
      10,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDSWithParentAlias(tv.Id)
    );
    Test.stopTest();

    System.assertEquals(
      1,
      plan.nestedChildNodes.size(),
      'One NestedChildNode expected.'
    );
    DocIntentQueryPlanner.NestedChildNode node = plan.nestedChildNodes[0];
    System.assertEquals('Lines', node.alias);
    System.assertEquals('Opp', node.parentAlias);
    System.assertEquals('OpportunityLineItem', node.objectApiName);
    System.assertEquals('OpportunityId', node.lookupField);
    System.assertEquals(10, node.rowLimit);
    System.assert(
      node.fields.contains('UnitPrice'),
      'Fields should include UnitPrice.'
    );
    System.assert(
      node.fields.contains('Quantity'),
      'Fields should include Quantity.'
    );
    // Root query should not contain a subquery for NestedChild
    System.assert(
      !plan.rootQuery.soql.contains('(SELECT'),
      'Root query must not contain a subquery for NestedChild.'
    );
  }

  @IsTest
  static void nestedChild_twoLevelsDeep_topologicalOrder() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertNestedChildTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice',
      'Lines',
      'OpportunityId',
      'Opp',
      null,
      null,
      2
    );
    insertNestedChildTDS(
      tv.Id,
      'Contact',
      'LastName',
      'Contacts',
      'AccountId',
      'Lines',
      null,
      null,
      3
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDSWithParentAlias(tv.Id)
    );
    Test.stopTest();

    System.assertEquals(
      2,
      plan.nestedChildNodes.size(),
      'Two NestedChildNodes expected.'
    );
    // Topological order: Lines (parent=Opp) must come before Contacts (parent=Lines)
    System.assertEquals(
      'Lines',
      plan.nestedChildNodes[0].alias,
      'Lines must be first (parent is primary).'
    );
    System.assertEquals(
      'Contacts',
      plan.nestedChildNodes[1].alias,
      'Contacts must be second (parent is Lines).'
    );
  }

  @IsTest
  static void nestedChild_withFilter_included() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertNestedChildTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice',
      'Lines',
      'OpportunityId',
      'Opp',
      'Quantity > 0',
      null,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDSWithParentAlias(tv.Id)
    );
    Test.stopTest();

    DocIntentQueryPlanner.NestedChildNode node = plan.nestedChildNodes[0];
    System.assertEquals(
      'Quantity > 0',
      node.filter,
      'Filter should be preserved.'
    );
  }

  @IsTest
  static void nestedChild_aliasToRoleMap_populated() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(
      tv.Id,
      'Opportunity',
      'Name',
      'Opp',
      'Primary',
      null,
      null,
      null,
      1
    );
    insertNestedChildTDS(
      tv.Id,
      'OpportunityLineItem',
      'UnitPrice',
      'Lines',
      'OpportunityId',
      'Opp',
      null,
      null,
      2
    );

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDSWithParentAlias(tv.Id)
    );
    Test.stopTest();

    System.assertEquals('Primary', plan.aliasToRole.get('Opp'));
    System.assertEquals('NestedChild', plan.aliasToRole.get('Lines'));
  }

  @IsTest
  static void nestedChild_noNestedChildren_emptyList() {
    Template__c t = insertTemplate();
    TemplateVersion__c tv = insertVersion(t.Id);
    insertTDS(tv.Id, 'Account', 'Name', 'Acct', 'Primary', null, null, null, 1);

    Test.startTest();
    DocIntentQueryPlanner.QueryPlan plan = DocIntentQueryPlanner.buildPlan(
      queryTDSWithParentAlias(tv.Id)
    );
    Test.stopTest();

    System.assertNotEquals(
      null,
      plan.nestedChildNodes,
      'nestedChildNodes must not be null.'
    );
    System.assertEquals(
      0,
      plan.nestedChildNodes.size(),
      'No NestedChild TDS → empty list.'
    );
  }
}