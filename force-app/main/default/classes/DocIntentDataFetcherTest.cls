@IsTest
private class DocIntentDataFetcherTest {
  @IsTest
  static void resolveBindTokens_noTokens_unchanged() {
    Map<String, Object> data = new Map<String, Object>{
      'Acct' => new Map<String, Object>{ 'Id' => 'abc' }
    };
    String soql = 'SELECT Id FROM Contact';
    String result = DocIntentDataFetcher.resolveBindTokens(soql, data);
    System.assertEquals(
      soql,
      result,
      'SOQL without tokens should be unchanged.'
    );
  }

  @IsTest
  static void resolveBindTokens_singleToken_replaced() {
    Map<String, Object> data = new Map<String, Object>{
      'Acct' => new Map<String, Object>{ 'Id' => '001TEST' }
    };
    String soql = 'SELECT Id FROM Contact WHERE AccountId = \'{{Acct.Id}}\'';
    String result = DocIntentDataFetcher.resolveBindTokens(soql, data);
    System.assertEquals(
      'SELECT Id FROM Contact WHERE AccountId = \'001TEST\'',
      result,
      'Token should be replaced with a correctly quoted literal.'
    );
    System.assert(
      !result.contains('{{'),
      'No unresolved tokens should remain.'
    );
  }

  @IsTest
  static void resolveBindTokens_missingAlias_replacedWithNull() {
    Map<String, Object> data = new Map<String, Object>();
    String soql = 'SELECT Id FROM Contact WHERE AccountId = \'{{Acct.Id}}\'';
    String result = DocIntentDataFetcher.resolveBindTokens(soql, data);
    System.assertEquals(
      'SELECT Id FROM Contact WHERE AccountId = NULL',
      result,
      'Missing alias should resolve to SOQL NULL (unquoted).'
    );
  }

  @IsTest
  static void resolveBindTokens_listAlias_usesFirstElement() {
    List<Object> contacts = new List<Object>{
      new Map<String, Object>{ 'AccountId' => 'ACC1' }
    };
    Map<String, Object> data = new Map<String, Object>{ 'Con' => contacts };
    String soql = 'SELECT Id FROM Task WHERE WhatId = \'{{Con.AccountId}}\'';
    String result = DocIntentDataFetcher.resolveBindTokens(soql, data);
    System.assertEquals(
      'SELECT Id FROM Task WHERE WhatId = \'ACC1\'',
      result,
      'List alias should use first element value.'
    );
  }

  @IsTest
  static void resolveBindTokens_stringEscapesSingleQuotes() {
    Map<String, Object> data = new Map<String, Object>{
      'Acct' => new Map<String, Object>{ 'Name' => 'O\'Reilly' }
    };
    String soql = 'SELECT Id FROM Account WHERE Name = {{Acct.Name}}';

    String result = DocIntentDataFetcher.resolveBindTokens(soql, data);

    System.assertEquals(
      'SELECT Id FROM Account WHERE Name = \'O\\\'Reilly\'',
      result,
      'Single quotes must be escaped in SOQL string literals.'
    );
  }

  @IsTest
  static void resolveBindTokens_numericAndBoolean_unquoted() {
    Map<String, Object> data = new Map<String, Object>{
      'Opp' => new Map<String, Object>{ 'Amount' => 5000, 'IsWon' => true }
    };
    String soql = 'SELECT Id FROM Opportunity WHERE Amount = {{Opp.Amount}} AND IsWon = {{Opp.IsWon}}';

    String result = DocIntentDataFetcher.resolveBindTokens(soql, data);

    System.assertEquals(
      'SELECT Id FROM Opportunity WHERE Amount = 5000 AND IsWon = TRUE',
      result,
      'Numbers and booleans should not be quoted.'
    );
  }

  @IsTest
  static void resolveBindTokens_nestedFieldPath_resolved() {
    Map<String, Object> data = new Map<String, Object>{
      'Opp' => new Map<String, Object>{
        'Account' => new Map<String, Object>{ 'Name' => 'Acme' }
      }
    };
    String soql = 'SELECT Id FROM Account WHERE Name = {{Opp.Account.Name}}';

    String result = DocIntentDataFetcher.resolveBindTokens(soql, data);

    System.assertEquals(
      'SELECT Id FROM Account WHERE Name = \'Acme\'',
      result,
      'Nested field paths should resolve from flattened nested maps.'
    );
  }

  @IsTest
  static void execute_nullPlan_throws() {
    Boolean threw = false;
    try {
      DocIntentDataFetcher.execute(
        null,
        'someId',
        new List<TemplateDataSource__c>()
      );
    } catch (DocIntentDataFetcher.DataFetcherException ex) {
      threw = true;
    }
    System.assert(threw, 'Null plan should throw DataFetcherException.');
  }

  @IsTest
  static void execute_blankRecordId_throws() {
    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Acct' => 'Primary' },
      new Map<String, String>()
    );

    Boolean threw = false;
    try {
      DocIntentDataFetcher.execute(plan, '', new List<TemplateDataSource__c>());
    } catch (DocIntentDataFetcher.DataFetcherException ex) {
      threw = true;
    }
    System.assert(threw, 'Blank recordId should throw DataFetcherException.');
  }

  @IsTest
  static void execute_recordNotFound_throws() {
    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Acct' => 'Primary' },
      new Map<String, String>()
    );

    Boolean threw = false;
    try {
      // Use a fake but valid-format Id that won't exist
      DocIntentDataFetcher.execute(
        plan,
        '001000000000000AAA',
        new List<TemplateDataSource__c>()
      );
    } catch (DocIntentDataFetcher.DataFetcherException ex) {
      threw = true;
    }
    System.assert(threw, 'Missing record should throw DataFetcherException.');
  }

  @IsTest
  static void execute_primaryOnly_returnsAliasKeyedMap() {
    Account acct = new Account(
      Name = 'DocIntentDataFetcher Test Acct',
      Industry = 'Technology'
    );
    insert acct;

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id, Name, Industry FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Acct' => 'Primary' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      acct.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    System.assertNotEquals(null, result, 'Result should not be null.');
    System.assert(
      result.containsKey('Acct'),
      'Result should contain Acct alias.'
    );
    Map<String, Object> acctData = (Map<String, Object>) result.get('Acct');
    System.assertEquals('DocIntentDataFetcher Test Acct', acctData.get('Name'));
    System.assertEquals('Technology', acctData.get('Industry'));
  }

  @IsTest
  static void execute_parentLookup_parentFieldsSeparatedByAlias() {
    Account acct = new Account(
      Name = 'Parent Acct',
      BillingCity = 'San Francisco'
    );
    insert acct;
    Opportunity opp = new Opportunity(
      Name = 'Test Opp',
      AccountId = acct.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    insert opp;

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Opp',
      'SELECT Id, Name, Account.Name, Account.BillingCity FROM Opportunity WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Opp' => 'Primary', 'Acct' => 'ParentLookup' },
      new Map<String, String>{ 'Acct' => 'Account' }
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      opp.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    System.assert(result.containsKey('Opp'), 'Result should have Opp alias.');
    System.assert(
      result.containsKey('Acct'),
      'Result should have Acct alias from ParentLookup.'
    );
    System.assert(
      result.containsKey('Account'),
      'Result should also expose relationship-name key for ParentLookup tokens.'
    );

    Map<String, Object> acctData = (Map<String, Object>) result.get('Acct');
    System.assertEquals(
      'Parent Acct',
      acctData.get('Name'),
      'Account Name should be populated.'
    );
    System.assertEquals(
      'San Francisco',
      acctData.get('BillingCity'),
      'BillingCity should be populated.'
    );

    Map<String, Object> accountByRelationship = (Map<String, Object>) result.get(
      'Account'
    );
    System.assertEquals(
      'Parent Acct',
      accountByRelationship.get('Name'),
      'Relationship-name key should map to same parent object data.'
    );
  }

  @IsTest
  static void execute_inlineParentSObject_nestedInPrimaryMap() {
    Account acct = new Account(
      Name = 'Inline Parent Acct',
      BillingCity = 'Austin'
    );
    insert acct;
    Opportunity opp = new Opportunity(
      Name = 'Inline Test Opp',
      AccountId = acct.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    insert opp;

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Opp',
      'SELECT Id, Name, Account.Name, Account.BillingCity FROM Opportunity WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    // No ParentLookup aliases — parent fields are accessed inline via Opp alias
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Opp' => 'Primary' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      opp.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    System.assert(
      result.containsKey('Opp'),
      'Result should contain Opp alias.'
    );
    Map<String, Object> oppData = (Map<String, Object>) result.get('Opp');

    System.assert(
      oppData.containsKey('Account'),
      'Opp data should contain nested Account map for cross-object token traversal.'
    );
    Map<String, Object> nestedAcct = (Map<String, Object>) oppData.get(
      'Account'
    );
    System.assertEquals(
      'Inline Parent Acct',
      nestedAcct.get('Name'),
      '{{Opp.Account.Name}} path should resolve to account name.'
    );
    System.assertEquals(
      'Austin',
      nestedAcct.get('BillingCity'),
      '{{Opp.Account.BillingCity}} path should resolve to billing city.'
    );
  }

  @IsTest
  static void execute_unrelated_bindTokenResolvedAndExecuted() {
    Account acct = new Account(Name = 'Unrelated Test Acct');
    insert acct;
    Contact con = new Contact(LastName = 'Smith', AccountId = acct.Id);
    insert con;

    // Plan: Account primary, Contact unrelated filtered by {{Acct.Id}}
    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id, Name FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryNode unrelated = new DocIntentQueryPlanner.QueryNode(
      'Con',
      'SELECT Id, LastName FROM Contact WHERE AccountId = {{Acct.Id}}',
      'Unrelated',
      new List<String>{ 'Acct.Id' }
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>{ unrelated },
      new Map<String, String>{ 'Acct' => 'Primary', 'Con' => 'Unrelated' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      acct.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    System.assert(result.containsKey('Acct'), 'Acct alias should be present.');
    System.assert(result.containsKey('Con'), 'Con alias should be present.');

    List<Object> contacts = (List<Object>) result.get('Con');
    System.assertEquals(1, contacts.size(), 'One contact should be returned.');
    Map<String, Object> conData = (Map<String, Object>) contacts[0];
    System.assertEquals(
      'Smith',
      conData.get('LastName'),
      'Contact LastName should match.'
    );
  }

  @IsTest
  static void execute_childQuery_returnedAsList() {
    Account acct = new Account(Name = 'Child Query Test Acct');
    insert acct;
    Contact con1 = new Contact(LastName = 'Alpha', AccountId = acct.Id);
    Contact con2 = new Contact(LastName = 'Beta', AccountId = acct.Id);
    insert new List<Contact>{ con1, con2 };

    // Plan: Account primary with Contacts child subquery
    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id, Name, (SELECT Id, LastName FROM Contacts) FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Acct' => 'Primary', 'Cons' => 'ChildQuery' },
      new Map<String, String>()
    );

    // Provide TemplateDataSource__c entries so DocIntentDataFetcher knows the child alias + relName
    Template__c t = new Template__c(
      Label__c = 'Child Test',
      TemplateKey__c = 'child_test_' + System.currentTimeMillis()
    );
    insert t;
    TemplateVersion__c tv = new TemplateVersion__c(
      Template__c = t.Id,
      IsActive__c = false
    );
    insert tv;
    TemplateDataSource__c childTds = new TemplateDataSource__c(
      TemplateVersion__c = tv.Id,
      Alias__c = 'Cons',
      Role__c = 'ChildQuery',
      PrimaryObject__c = 'Contact',
      RelationshipName__c = 'Contacts',
      ExecutionOrder__c = 2,
      IsActive__c = true
    );
    insert childTds;

    List<TemplateDataSource__c> dsList = [
      SELECT Id, Alias__c, Role__c, RelationshipName__c
      FROM TemplateDataSource__c
      WHERE Id = :childTds.Id
    ];

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      acct.Id,
      dsList
    );
    Test.stopTest();

    System.assert(result.containsKey('Acct'), 'Acct alias should be present.');
    System.assert(result.containsKey('Cons'), 'Cons alias should be present.');
    System.assert(
      result.containsKey('Contacts'),
      'Relationship-name key should be present for ChildQuery tokens.'
    );

    List<Object> childRows = (List<Object>) result.get('Cons');
    System.assertEquals(
      2,
      childRows.size(),
      'Two contacts should be returned.'
    );

    List<Object> childRowsByRelationship = (List<Object>) result.get(
      'Contacts'
    );
    System.assertEquals(
      2,
      childRowsByRelationship.size(),
      'Relationship-name key should expose the same child rows.'
    );
  }

  @IsTest
  static void executeList_nullPlan_throws() {
    Boolean threw = false;
    try {
      DocIntentDataFetcher.executeList(null, new List<TemplateDataSource__c>());
    } catch (DocIntentDataFetcher.DataFetcherException ex) {
      threw = true;
    }
    System.assert(threw, 'Null plan should throw DataFetcherException.');
  }

  @IsTest
  static void executeList_emptyResult_returnsEmptyMap() {
    // Use a real object with no existing records scoped via a non-matching filter
    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Accts',
      'SELECT Id, Name FROM Account WHERE Name = \'__no_match_executeList_test__\' LIMIT 200',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Accts' => 'Primary' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.executeList(
      plan,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    System.assertNotEquals(null, result);
    System.assert(
      result.isEmpty(),
      'Empty query result should return empty map.'
    );
  }

  @IsTest
  static void executeList_primaryOnly_returnsListUnderAlias() {
    Account a1 = new Account(Name = 'ExecList Alpha');
    Account a2 = new Account(Name = 'ExecList Beta');
    insert new List<Account>{ a1, a2 };

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Accts',
      'SELECT Id, Name FROM Account WHERE Name LIKE \'ExecList%\' LIMIT 200',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Accts' => 'Primary' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.executeList(
      plan,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    System.assert(result.containsKey('Accts'), 'Alias key should be present.');
    List<Object> rows = (List<Object>) result.get('Accts');
    System.assertEquals(2, rows.size(), 'Both accounts should be returned.');
    Map<String, Object> row0 = (Map<String, Object>) rows[0];
    System.assert(
      ((String) row0.get('Name')).startsWith('ExecList'),
      'Row Name should match.'
    );
  }

  @IsTest
  static void execute_dateField_injectsDateTypeMetadata() {
    // CloseDate is a DATE field — flattenSObjectScalars must tag it in __types__.
    Account acct = new Account(Name = 'Types Meta Date Parent');
    insert acct;
    Opportunity opp = new Opportunity(
      Name = 'Types Meta Date Test',
      StageName = 'Prospecting',
      CloseDate = Date.newInstance(2026, 6, 15),
      AccountId = acct.Id
    );
    insert opp;

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Opp',
      'SELECT Id, CloseDate FROM Opportunity WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Opp' => 'Primary' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      opp.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    Map<String, Object> oppData = (Map<String, Object>) result.get('Opp');
    System.assert(
      oppData.containsKey(DocIntentDataFetcher.META_FIELD_TYPES),
      '__types__ should be injected when a Date field is populated.'
    );
    Map<String, String> types = (Map<String, String>) oppData.get(
      DocIntentDataFetcher.META_FIELD_TYPES
    );
    System.assertEquals(
      'DATE',
      types.get('CloseDate'),
      'CloseDate should be tagged as DATE in __types__.'
    );
  }

  @IsTest
  static void execute_currencyField_injectsCurrencyTypeMetadata() {
    // Amount is a CURRENCY field — flattenSObjectScalars must tag it in __types__.
    Account acct = new Account(Name = 'Types Meta Currency Parent');
    insert acct;
    Opportunity opp = new Opportunity(
      Name = 'Types Meta Currency Test',
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30),
      Amount = 5000,
      AccountId = acct.Id
    );
    insert opp;

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Opp',
      'SELECT Id, Amount FROM Opportunity WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Opp' => 'Primary' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      opp.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    Map<String, Object> oppData = (Map<String, Object>) result.get('Opp');
    System.assert(
      oppData.containsKey(DocIntentDataFetcher.META_FIELD_TYPES),
      '__types__ should be injected when a Currency field is populated.'
    );
    Map<String, String> types = (Map<String, String>) oppData.get(
      DocIntentDataFetcher.META_FIELD_TYPES
    );
    System.assertEquals(
      'CURRENCY',
      types.get('Amount'),
      'Amount should be tagged as CURRENCY in __types__.'
    );
  }

  @IsTest
  static void execute_plainStringFields_typesMetadataAbsent() {
    // When only non-special fields (Name, Industry) are queried, __types__ must
    // NOT be injected — no unnecessary metadata noise on common-case records.
    Account acct = new Account(
      Name = 'No Types Meta Acct',
      Industry = 'Technology'
    );
    insert acct;

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id, Name, Industry FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Acct' => 'Primary' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      acct.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    Map<String, Object> acctData = (Map<String, Object>) result.get('Acct');
    System.assert(
      !acctData.containsKey(DocIntentDataFetcher.META_FIELD_TYPES),
      '__types__ should be absent when no Date/Currency/MultiPicklist fields are queried.'
    );
    System.assert(
      !acctData.containsKey(DocIntentDataFetcher.META_RECORD_CURRENCY),
      '__currency__ should be absent for records with no CurrencyIsoCode.'
    );
  }

  // ── NestedChild tests ────────────────────────────────────────────────────

  @IsTest
  static void execute_nestedChild_level1_attachedToPrimaryAndTopLevel() {
    Account acct = new Account(Name = 'NestedChild L1 Parent');
    insert acct;
    Contact c1 = new Contact(LastName = 'NC Alpha', AccountId = acct.Id);
    Contact c2 = new Contact(LastName = 'NC Beta', AccountId = acct.Id);
    insert new List<Contact>{ c1, c2 };

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id, Name FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.NestedChildNode childNode = new DocIntentQueryPlanner.NestedChildNode(
      'Cons',
      'Acct',
      'Contact',
      'AccountId',
      new List<String>{ 'LastName' },
      null,
      null,
      null
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new List<DocIntentQueryPlanner.NestedChildNode>{ childNode },
      new Map<String, String>{ 'Acct' => 'Primary', 'Cons' => 'NestedChild' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      acct.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    // Top-level flat aggregate
    System.assert(
      result.containsKey('Cons'),
      'Cons alias should be at top level.'
    );
    List<Object> topLevel = (List<Object>) result.get('Cons');
    System.assertEquals(
      2,
      topLevel.size(),
      'Two contacts should be in flat aggregate.'
    );

    // Per-parent attachment on primary record map
    Map<String, Object> acctData = (Map<String, Object>) result.get('Acct');
    System.assert(
      acctData.containsKey('Cons'),
      'Primary record map should have Cons nested under it.'
    );
    List<Object> perParent = (List<Object>) acctData.get('Cons');
    System.assertEquals(
      2,
      perParent.size(),
      'Primary record should have both contacts nested.'
    );
  }

  @IsTest
  static void execute_nestedChild_level2_attachedToLevel1Records() {
    Account acct = new Account(Name = 'NC L2 Account');
    insert acct;
    Opportunity opp1 = new Opportunity(
      Name = 'NC Opp 1',
      AccountId = acct.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    Opportunity opp2 = new Opportunity(
      Name = 'NC Opp 2',
      AccountId = acct.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(60)
    );
    insert new List<Opportunity>{ opp1, opp2 };

    // Contact linked to opp1's account — used as a stand-in for a level-2 child
    // Actual L2 test: Account → Opps → Tasks (Task.WhatId = Opp.Id)
    Task t1 = new Task(Subject = 'Call', WhatId = opp1.Id);
    Task t2 = new Task(Subject = 'Follow Up', WhatId = opp1.Id);
    Task t3 = new Task(Subject = 'Demo', WhatId = opp2.Id);
    insert new List<Task>{ t1, t2, t3 };

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id, Name FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.NestedChildNode oppsNode = new DocIntentQueryPlanner.NestedChildNode(
      'Opps',
      'Acct',
      'Opportunity',
      'AccountId',
      new List<String>{ 'Name' },
      null,
      null,
      null
    );
    DocIntentQueryPlanner.NestedChildNode tasksNode = new DocIntentQueryPlanner.NestedChildNode(
      'Tasks',
      'Opps',
      'Task',
      'WhatId',
      new List<String>{ 'Subject' },
      null,
      null,
      null
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new List<DocIntentQueryPlanner.NestedChildNode>{ oppsNode, tasksNode },
      new Map<String, String>{
        'Acct' => 'Primary',
        'Opps' => 'NestedChild',
        'Tasks' => 'NestedChild'
      },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      acct.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    // Flat aggregate at top level
    System.assert(result.containsKey('Opps'), 'Opps should be at top level.');
    System.assert(result.containsKey('Tasks'), 'Tasks should be at top level.');
    List<Object> allTasks = (List<Object>) result.get('Tasks');
    System.assertEquals(
      3,
      allTasks.size(),
      'All 3 tasks should be in flat aggregate.'
    );

    // Each Opp record should have its own Tasks nested
    List<Object> oppRows = (List<Object>) result.get('Opps');
    System.assertEquals(2, oppRows.size(), 'Two opps expected.');

    Map<String, Object> opp1Data = null;
    Map<String, Object> opp2Data = null;
    for (Object o : oppRows) {
      Map<String, Object> row = (Map<String, Object>) o;
      String nm = (String) row.get('Name');
      if (nm == 'NC Opp 1') {
        opp1Data = row;
      } else if (nm == 'NC Opp 2') {
        opp2Data = row;
      }
    }
    System.assertNotEquals(null, opp1Data, 'NC Opp 1 should be in result.');
    System.assertNotEquals(null, opp2Data, 'NC Opp 2 should be in result.');

    System.assert(
      opp1Data.containsKey('Tasks'),
      'Opp 1 should have Tasks nested.'
    );
    System.assert(
      opp2Data.containsKey('Tasks'),
      'Opp 2 should have Tasks nested.'
    );

    List<Object> opp1Tasks = (List<Object>) opp1Data.get('Tasks');
    List<Object> opp2Tasks = (List<Object>) opp2Data.get('Tasks');
    System.assertEquals(2, opp1Tasks.size(), 'Opp 1 should have 2 tasks.');
    System.assertEquals(1, opp2Tasks.size(), 'Opp 2 should have 1 task.');
  }

  @IsTest
  static void execute_nestedChild_noChildren_emptyListAttached() {
    Account acct = new Account(Name = 'NC Empty Parent');
    insert acct;

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Acct',
      'SELECT Id, Name FROM Account WHERE Id = :recordId LIMIT 1',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.NestedChildNode childNode = new DocIntentQueryPlanner.NestedChildNode(
      'Cons',
      'Acct',
      'Contact',
      'AccountId',
      new List<String>{ 'LastName' },
      null,
      null,
      null
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new List<DocIntentQueryPlanner.NestedChildNode>{ childNode },
      new Map<String, String>{ 'Acct' => 'Primary', 'Cons' => 'NestedChild' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.execute(
      plan,
      acct.Id,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    System.assert(
      result.containsKey('Cons'),
      'Cons should be present even with no rows.'
    );
    List<Object> topLevel = (List<Object>) result.get('Cons');
    System.assertEquals(
      0,
      topLevel.size(),
      'Empty parent should yield empty child list.'
    );

    Map<String, Object> acctData = (Map<String, Object>) result.get('Acct');
    System.assert(
      acctData.containsKey('Cons'),
      'Empty child list should still be nested on parent.'
    );
    List<Object> nested = (List<Object>) acctData.get('Cons');
    System.assertEquals(0, nested.size(), 'Nested empty list expected.');
  }

  @IsTest
  static void executeList_nestedChild_attachedToEachPrimaryRow() {
    Account a1 = new Account(Name = 'NC List A1');
    Account a2 = new Account(Name = 'NC List A2');
    insert new List<Account>{ a1, a2 };
    insert new List<Contact>{
      new Contact(LastName = 'X', AccountId = a1.Id),
      new Contact(LastName = 'Y', AccountId = a2.Id),
      new Contact(LastName = 'Z', AccountId = a2.Id)
    };

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Accts',
      'SELECT Id, Name FROM Account WHERE Name LIKE \'NC List%\' LIMIT 200',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.NestedChildNode childNode = new DocIntentQueryPlanner.NestedChildNode(
      'Cons',
      'Accts',
      'Contact',
      'AccountId',
      new List<String>{ 'LastName' },
      null,
      null,
      null
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new List<DocIntentQueryPlanner.NestedChildNode>{ childNode },
      new Map<String, String>{ 'Accts' => 'Primary', 'Cons' => 'NestedChild' },
      new Map<String, String>()
    );

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.executeList(
      plan,
      new List<TemplateDataSource__c>()
    );
    Test.stopTest();

    // Flat aggregate
    System.assert(
      result.containsKey('Cons'),
      'Cons flat aggregate should be present.'
    );
    List<Object> allCons = (List<Object>) result.get('Cons');
    System.assertEquals(
      3,
      allCons.size(),
      '3 contacts total in flat aggregate.'
    );

    // Per-parent nesting
    List<Object> acctRows = (List<Object>) result.get('Accts');
    Integer totalNested = 0;
    for (Object row : acctRows) {
      Map<String, Object> acctRow = (Map<String, Object>) row;
      System.assert(
        acctRow.containsKey('Cons'),
        'Each acct row should have Cons nested.'
      );
      totalNested += ((List<Object>) acctRow.get('Cons')).size();
    }
    System.assertEquals(
      3,
      totalNested,
      'Total nested contacts across all rows should be 3.'
    );
  }

  @IsTest
  static void executeList_childQuery_attachedPerRootRow() {
    Account acct = new Account(Name = 'ExecList Child Parent');
    insert acct;
    Contact c1 = new Contact(LastName = 'ChildOne', AccountId = acct.Id);
    Contact c2 = new Contact(LastName = 'ChildTwo', AccountId = acct.Id);
    insert new List<Contact>{ c1, c2 };

    DocIntentQueryPlanner.QueryNode root = new DocIntentQueryPlanner.QueryNode(
      'Accts',
      'SELECT Id, Name, (SELECT Id, LastName FROM Contacts) FROM Account WHERE Id = \'' +
        acct.Id +
        '\' LIMIT 200',
      'Primary',
      new List<String>()
    );
    DocIntentQueryPlanner.QueryPlan plan = new DocIntentQueryPlanner.QueryPlan(
      root,
      new List<DocIntentQueryPlanner.QueryNode>(),
      new Map<String, String>{ 'Accts' => 'Primary', 'Cons' => 'ChildQuery' },
      new Map<String, String>()
    );

    Template__c t = new Template__c(
      Label__c = 'ExecList Child Test',
      TemplateKey__c = 'execlist_child_' + System.currentTimeMillis()
    );
    insert t;
    TemplateVersion__c tv = new TemplateVersion__c(
      Template__c = t.Id,
      IsActive__c = false
    );
    insert tv;
    TemplateDataSource__c childTds = new TemplateDataSource__c(
      TemplateVersion__c = tv.Id,
      Alias__c = 'Cons',
      Role__c = 'ChildQuery',
      PrimaryObject__c = 'Contact',
      RelationshipName__c = 'Contacts',
      ExecutionOrder__c = 2,
      IsActive__c = true
    );
    insert childTds;
    List<TemplateDataSource__c> dsList = [
      SELECT Id, Alias__c, Role__c, RelationshipName__c
      FROM TemplateDataSource__c
      WHERE Id = :childTds.Id
    ];

    Test.startTest();
    Map<String, Object> result = DocIntentDataFetcher.executeList(plan, dsList);
    Test.stopTest();

    System.assert(
      result.containsKey('Accts'),
      'Accts alias should be present.'
    );
    List<Object> acctRows = (List<Object>) result.get('Accts');
    System.assertEquals(1, acctRows.size());

    Map<String, Object> acctRow = (Map<String, Object>) acctRows[0];
    System.assert(
      acctRow.containsKey('Cons'),
      'Each root row should have child alias key.'
    );
    List<Object> childRows = (List<Object>) acctRow.get('Cons');
    System.assertEquals(2, childRows.size(), 'Two child contacts expected.');
  }
}