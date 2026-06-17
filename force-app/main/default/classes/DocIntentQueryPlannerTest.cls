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
}