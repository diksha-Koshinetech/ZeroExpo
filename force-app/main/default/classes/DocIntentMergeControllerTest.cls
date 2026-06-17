/**
 * Test class for DocIntentMergeController
 */
@IsTest
private class DocIntentMergeControllerTest {
  private static User makeAdminUser() {
    User u = new User(
      LastName = 'ZEAdminTest',
      Username = 'zeadmin_' +
        System.currentTimeMillis() +
        '@docintent.test.invalid',
      Email = 'zeadmin.test@docintent.test.invalid',
      Alias = 'zeadm',
      TimeZoneSidKey = 'America/Los_Angeles',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      ProfileId = UserInfo.getProfileId()
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert u;
      PermissionSet ps = [
        SELECT Id
        FROM PermissionSet
        WHERE Name = 'Zero_Export_Admin'
        LIMIT 1
      ];
      insert new PermissionSetAssignment(
        AssigneeId = u.Id,
        PermissionSetId = ps.Id
      );
    }
    return u;
  }

  @TestSetup
  static void setupTestData() {
    // Create test Account
    Account testAccount = new Account(
      Name = 'Test Account Inc',
      Industry = 'Technology',
      Type = 'Customer',
      Rating = 'Hot',
      AnnualRevenue = 1000000,
      NumberOfEmployees = 50,
      BillingStreet = '123 Main St',
      BillingCity = 'San Francisco',
      BillingState = 'CA',
      BillingPostalCode = '94105',
      BillingCountry = 'USA'
    );
    insert testAccount;

    // Create test Contact
    Contact testContact = new Contact(
      FirstName = 'John',
      LastName = 'Doe',
      Title = 'CEO',
      Email = 'john@test.com',
      Phone = '555-1234',
      AccountId = testAccount.Id,
      MailingStreet = '456 Oak Ave',
      MailingCity = 'Oakland',
      MailingState = 'CA',
      MailingPostalCode = '94601',
      MailingCountry = 'USA'
    );
    insert testContact;
  }

  @IsTest
  static void testSearchAccounts() {
    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchAccounts(
      'Test'
    );
    Test.stopTest();

    System.assertEquals(1, results.size(), 'Should find one account');
    System.assertEquals('Account', results[0].objectType);
    System.assert(results[0].label.contains('Test'));
  }

  @IsTest
  static void testSearchContacts() {
    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchContacts(
      'John'
    );
    Test.stopTest();

    System.assertEquals(1, results.size(), 'Should find one contact');
    System.assertEquals('Contact', results[0].objectType);
    System.assert(results[0].label.contains('John'));
  }

  @IsTest
  static void testSearchRecords_account_delegatesToSearchAccounts() {
    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchRecords(
      'Account',
      'Test'
    );
    Test.stopTest();

    System.assertEquals(1, results.size(), 'Should find one account.');
    System.assertEquals('Account', results[0].objectType);
  }

  @IsTest
  static void testSearchRecords_contact_delegatesToSearchContacts() {
    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchRecords(
      'Contact',
      'John'
    );
    Test.stopTest();

    System.assertEquals(1, results.size(), 'Should find one contact.');
    System.assertEquals('Contact', results[0].objectType);
  }

  @IsTest
  static void testSearchRecords_opportunity_usesGenericSearch() {
    Opportunity opp = new Opportunity(
      Name = 'Test Opp Search',
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30),
      AccountId = [SELECT Id FROM Account LIMIT 1]
      .Id
    );
    insert opp;

    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchRecords(
      'Opportunity',
      'Test Opp'
    );
    Test.stopTest();

    System.assertEquals(1, results.size(), 'Should find the opportunity.');
    System.assertEquals('Opportunity', results[0].objectType);
  }

  @IsTest
  static void testSearchRecords_task_usesNameFieldInsteadOfHardcodedName() {
    Task taskRecord = new Task(
      Subject = 'Test Task Search',
      Status = 'Not Started',
      Priority = 'Normal'
    );
    insert taskRecord;

    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchRecords(
      'Task',
      'Test Task'
    );
    Test.stopTest();

    System.assertEquals(1, results.size(), 'Should find the task.');
    System.assertEquals('Task', results[0].objectType);
    System.assert(results[0].label.contains('Test Task'));
  }

  @IsTest
  static void testSearchRecords_invalidObject_throws() {
    Boolean threw = false;

    try {
      DocIntentMergeController.searchRecords('DefinitelyNotAnObject', 'Test');
    } catch (AuraHandledException ex) {
      threw = true;
    }

    System.assert(threw, 'Unsupported objects should fail closed.');
  }

  @IsTest
  static void testGetRecordDataByVersion_blankVersionId_throws() {
    Boolean threw = false;
    try {
      DocIntentMergeController.getRecordDataByVersion('', '001000000000001AAA');
    } catch (AuraHandledException ex) {
      threw = true;
    }
    System.assert(
      threw,
      'Blank templateVersionId should throw AuraHandledException.'
    );
  }

  @IsTest
  static void testGetRecordDataByVersion_blankRecordId_throws() {
    Boolean threw = false;
    try {
      DocIntentMergeController.getRecordDataByVersion('0HO000000000001AAA', '');
    } catch (AuraHandledException ex) {
      threw = true;
    }
    System.assert(threw, 'Blank recordId should throw AuraHandledException.');
  }

  @IsTest
  static void testGetRecordDataByVersion_versionNotFound_throws() {
    Boolean threw = false;
    try {
      DocIntentMergeController.getRecordDataByVersion(
        '0HO000000000001AAA',
        '001000000000001AAA'
      );
    } catch (AuraHandledException ex) {
      threw = true;
    }
    System.assert(
      threw,
      'Non-existent templateVersionId should throw AuraHandledException.'
    );
  }

  @IsTest
  static void testGetRecordDataByVersion_noTDS_returnsEmptyJson() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'No TDS Test',
        TemplateKey__c = 'No_TDS_Test_Tmpl',
        IsActive__c = true
      );
      Map<String, Object> templateJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'paragraph',
            'value' => 'Hello',
            'style' => new Map<String, Object>()
          }
        }
      };
      Id versionId = ZeroExportTemplateService.uploadTemplate(
        'No_TDS_Test_Tmpl',
        'no_tds.html',
        JSON.serialize(templateJson),
        'text/html',
        'No TDS test',
        'TEST'
      );

      Account acct = new Account(Name = 'ZE No TDS Test Acct');
      insert acct;

      Test.startTest();
      String result = DocIntentMergeController.getRecordDataByVersion(
        versionId,
        acct.Id
      );
      Test.stopTest();

      System.assertEquals(
        '{}',
        result,
        'Version with no active TDS records should return empty JSON object.'
      );
    }
  }

  @IsTest
  static void testMergeTemplate() {
    String templateJson =
      '{' +
      '"nodes": [' +
      '{' +
      '"type": "heading",' +
      '"value": "{{Account.Name}}",' +
      '"level": "H1"' +
      '},' +
      '{' +
      '"type": "paragraph",' +
      '"value": "Industry: {{Account.Industry}}"' +
      '}' +
      ']' +
      '}';

    Map<String, Object> mergeData = new Map<String, Object>{
      'Account' => new Map<String, Object>{
        'Name' => 'Test Account Inc',
        'Industry' => 'Technology'
      }
    };

    Test.startTest();
    String mergedJson = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      mergedJson.contains('Test Account Inc'),
      'Should replace Account.Name token'
    );
    System.assert(
      mergedJson.contains('Industry: Technology'),
      'Should replace Account.Industry token'
    );
    System.assert(
      !mergedJson.contains('{{'),
      'Should not have remaining tokens'
    );
  }

  @IsTest
  static void testMergeTemplateWithNestedData() {
    String templateJson =
      '{' +
      '"nodes": [' +
      '{' +
      '"type": "paragraph",' +
      '"value": "Owner: {{Account.Owner.Name}}"' +
      '}' +
      ']' +
      '}';

    Map<String, Object> mergeData = new Map<String, Object>{
      'Account' => new Map<String, Object>{
        'Owner' => new Map<String, Object>{ 'Name' => 'Jane Smith' }
      }
    };

    Test.startTest();
    String mergedJson = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      !mergedJson.contains('{{Account.Owner.Name}}'),
      'Should replace nested token'
    );
    System.assert(
      mergedJson.contains('Jane Smith'),
      'Should resolve nested Owner.Name'
    );
  }

  @IsTest
  static void testMergeTemplateWithMissingField() {
    String templateJson =
      '{' +
      '"nodes": [' +
      '{' +
      '"type": "paragraph",' +
      '"value": "Field: {{Account.NonExistentField}}"' +
      '}' +
      ']' +
      '}';

    Map<String, Object> mergeData = new Map<String, Object>{
      'Account' => new Map<String, Object>{ 'Name' => 'Test' }
    };

    Test.startTest();
    String mergedJson = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    // Should replace with empty string
    System.assert(mergedJson.contains('Field: '));
    System.assert(!mergedJson.contains('NonExistentField'));
  }

  @IsTest
  static void testMergeTemplateWithRelatedListIteration() {
    Account acct = [SELECT Id FROM Account LIMIT 1];

    // Create multiple contacts to act as related list
    List<Contact> contacts = new List<Contact>{
      new Contact(FirstName = 'Alice', LastName = 'Smith', AccountId = acct.Id),
      new Contact(FirstName = 'Bob', LastName = 'Jones', AccountId = acct.Id)
    };
    insert contacts;

    // Build record data with Account and Contacts list
    Map<String, Object> accountData = new Map<String, Object>{
      'Name' => 'Test Account Inc'
    };
    List<Map<String, Object>> contactList = new List<Map<String, Object>>();
    for (Contact c : [
      SELECT FirstName, LastName, Email
      FROM Contact
      WHERE AccountId = :acct.Id
      ORDER BY CreatedDate ASC
    ]) {
      Map<String, Object> cm = new Map<String, Object>();
      cm.put('FirstName', c.FirstName);
      cm.put('LastName', c.LastName);
      cm.put('Email', c.Email);
      contactList.add(cm);
    }

    Map<String, Object> mergeData = new Map<String, Object>();
    mergeData.put('Account', accountData);
    mergeData.put('Contacts', contactList);

    // Template with a single row that references the Contacts list
    String templateJson =
      '{"nodes": [' +
      '{"type":"table", "children": [' +
      '{"type":"row", "children": [' +
      '{"type":"cell", "value":"Contact"},' +
      '{"type":"cell", "value":"{{Contacts.FirstName}} {{Contacts.LastName}}"}' +
      ']' +
      '}' +
      ']},' +
      '{"type":"paragraph","value":"End"}' +
      ']}';

    Test.startTest();
    String mergedJson = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    // Ensure both contact names appear and tokens were replaced
    System.assert(mergedJson.contains('Alice') || mergedJson.contains('Smith'));
    System.assert(mergedJson.contains('Bob') || mergedJson.contains('Jones'));
    System.assert(!mergedJson.contains('{{Contacts.FirstName}}'));
  }

  @IsTest
  static void testMergeTemplateWithRelatedListIteration_resolvesItemScopedText() {
    Map<String, Object> mergeData = new Map<String, Object>{
      'Contacts' => new List<Object>{
        new Map<String, Object>{
          'FirstName' => 'Alice',
          'LastName' => 'Smith'
        },
        new Map<String, Object>{ 'FirstName' => 'Bob', 'LastName' => 'Jones' }
      }
    };

    String templateJson =
      '{"nodes": [' +
      '{"type":"table", "children": [' +
      '{"type":"row", "children": [' +
      '{"type":"cell", "value":"{{Contacts.FirstName}} {{Contacts.LastName}}"}' +
      ']' +
      '}' +
      ']}' +
      ']}';

    Test.startTest();
    String mergedJson = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      mergedJson.contains('Alice Smith'),
      'First list item should resolve inside its own item context.'
    );
    System.assert(
      mergedJson.contains('Bob Jones'),
      'Second list item should resolve inside its own item context.'
    );
    System.assert(
      !mergedJson.contains('{{Contacts.FirstName}}'),
      'Tokens should be fully resolved for repeated nodes.'
    );
  }

  @IsTest
  static void testMergeTemplateVisibilityAndOrAndFailClosed() {
    String templateJson =
      '{"nodes":[' +
      '{"type":"paragraph","value":"Visible AND","visibility":{"label":"AND Rule","type":"AND","conditions":[{"id":"1","field":"Account.Name","operator":"is not null","value":true},{"id":"2","field":"Account.Industry","operator":"=","value":"Technology"}] }},' +
      '{"type":"paragraph","value":"Visible OR","visibility":{"label":"OR Rule","type":"OR","conditions":[{"id":"1","field":"Account.Name","operator":"=","value":"Missing"},{"id":"2","field":"Account.Industry","operator":"=","value":"Technology"}] }},' +
      '{"type":"paragraph","value":"Custom Visible","visibility":{"label":"Custom Rule","type":"CUSTOM","logic":"1 AND (2 OR 3)","conditions":[{"id":"1","field":"Account.Name","operator":"is not null","value":true},{"id":"2","field":"Account.Industry","operator":"=","value":"Finance"},{"id":"3","field":"Account.Type","operator":"=","value":"Customer"}] }},' +
      '{"type":"paragraph","value":"Hidden Missing Field","visibility":{"label":"Missing","type":"AND","conditions":[{"id":"1","field":"Account.DoesNotExist","operator":"=","value":"Anything"}]}}' +
      ']}';

    Map<String, Object> mergeData = new Map<String, Object>{
      'Account' => new Map<String, Object>{
        'Name' => 'Test Account Inc',
        'Industry' => 'Technology',
        'Type' => 'Customer'
      }
    };

    Test.startTest();
    String mergedJson = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(mergedJson.contains('Visible AND'));
    System.assert(mergedJson.contains('Visible OR'));
    System.assert(mergedJson.contains('Custom Visible'));
    System.assert(!mergedJson.contains('Hidden Missing Field'));
  }

  // ===== Header / footer merging tests =====

  @IsTest
  static void testMergeTemplate_mergesHeaderTokens() {
    Map<String, Object> data = new Map<String, Object>{
      'Company' => new Map<String, Object>{ 'Name' => 'Acme Corp' }
    };
    String templateJson =
      '{"nodes":[],' +
      '"header":[{"type":"paragraph","value":"{{Company.Name}}"}]}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(data)
    );
    Test.stopTest();

    System.assert(
      result.contains('Acme Corp'),
      'Header token should be resolved.'
    );
    System.assert(
      !result.contains('{{Company.Name}}'),
      'Header token placeholder should be removed.'
    );
  }

  @IsTest
  static void testMergeTemplate_mergesFooterTokens() {
    Map<String, Object> data = new Map<String, Object>{
      'Company' => new Map<String, Object>{ 'Name' => 'Acme Corp' }
    };
    String templateJson =
      '{"nodes":[],' +
      '"footer":[{"type":"paragraph","value":"{{Company.Name}} — Confidential"}]}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(data)
    );
    Test.stopTest();

    System.assert(
      result.contains('Acme Corp — Confidential') ||
      result.contains('Acme Corp \u2014 Confidential'),
      'Footer token should be resolved.'
    );
    System.assert(
      !result.contains('{{Company.Name}}'),
      'Footer token placeholder should be removed.'
    );
  }

  @IsTest
  static void testMergeTemplate_multiPicklistWithTypes_semicolonsReplacedWithCommas() {
    // Verifies that __types__ metadata is consumed by resolveToken:
    // without it, 'Java;Python;Apex' passes through unchanged.
    // With __types__={'Skills':'MULTIPICKLIST'}, it should become 'Java, Python, Apex'.
    // This assertion is locale-independent.
    Map<String, Object> leadData = new Map<String, Object>{
      'Skills' => 'Java;Python;Apex',
      DocIntentDataFetcher.META_FIELD_TYPES => new Map<String, Object>{
        'Skills' => 'MULTIPICKLIST'
      }
    };
    Map<String, Object> mergeData = new Map<String, Object>{
      'Lead' => leadData
    };
    String templateJson = '{"nodes":[{"type":"paragraph","value":"Skills: {{Lead.Skills}}"}]}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      !result.contains('{{Lead.Skills}}'),
      'Token should be fully resolved.'
    );
    System.assert(
      result.contains('Java, Python, Apex'),
      'Semicolons should be replaced with commas via MULTIPICKLIST type: ' +
      result
    );
    System.assert(
      !result.contains('Java;Python;Apex'),
      'Raw semicolon-separated string should not appear in output: ' + result
    );
  }

  @IsTest
  static void testMergeTemplate_isoDateStringWithTypes_notReturnedRaw() {
    // After JSON round-trip, a Date field arrives as an ISO string '2026-06-15'.
    // With __types__={'CloseDate':'DATE'}, resolveToken must locale-format it —
    // the raw ISO string should NOT appear verbatim in the output.
    Map<String, Object> oppData = new Map<String, Object>{
      'CloseDate' => '2026-06-15',
      DocIntentDataFetcher.META_FIELD_TYPES => new Map<String, Object>{
        'CloseDate' => 'DATE'
      }
    };
    Map<String, Object> mergeData = new Map<String, Object>{ 'Opp' => oppData };
    String templateJson = '{"nodes":[{"type":"paragraph","value":"Close: {{Opp.CloseDate}}"}]}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      !result.contains('{{Opp.CloseDate}}'),
      'Token should be fully resolved.'
    );
    System.assert(
      !result.contains('2026-06-15'),
      'Raw ISO date string should not appear — locale formatting should have transformed it: ' +
      result
    );
    System.assert(
      result.contains('2026'),
      'Formatted date should still contain the year: ' + result
    );
  }

  @IsTest
  static void testMergeTemplate_currencyFieldWithTypes_formatsWithSymbol() {
    // With __types__={'Amount':'CURRENCY'}, resolveToken must call formatCurrency
    // and produce a symbol-prefixed/suffixed value instead of a raw decimal string.
    // Digit check is locale-neutral: 1234.50 always produces digits 123450.
    Map<String, Object> oppData = new Map<String, Object>{
      'Amount' => 1234.50,
      DocIntentDataFetcher.META_FIELD_TYPES => new Map<String, Object>{
        'Amount' => 'CURRENCY'
      }
    };
    Map<String, Object> mergeData = new Map<String, Object>{ 'Opp' => oppData };
    String templateJson = '{"nodes":[{"type":"paragraph","value":"Total: {{Opp.Amount}}"}]}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      !result.contains('{{Opp.Amount}}'),
      'Token should be fully resolved.'
    );
    // Currency formatting adds grouping separators and a symbol — the raw
    // JSON-round-tripped decimal '1234.5' should never appear verbatim.
    System.assert(
      !result.contains('Total: 1234.5'),
      'Raw decimal string should not appear in currency-formatted output: ' +
      result
    );
    String digitsOnly = result.replaceAll('[^0-9]', '');
    System.assert(
      digitsOnly.contains('123450'),
      'Formatted amount should contain digit sequence 123450 (1234.50): ' +
      result
    );
  }

  @IsTest
  static void testMergeTemplate_recordCurrencyOverride_usesRecordCurrencySymbol() {
    // When __currency__='AED' is present, formatCurrency must use 'AED ' as the
    // symbol prefix (not the running user's default currency symbol).
    // 'AED ' is a deterministic prefix regardless of org locale.
    Map<String, Object> oppData = new Map<String, Object>{
      'Amount' => 100.0,
      DocIntentDataFetcher.META_FIELD_TYPES => new Map<String, Object>{
        'Amount' => 'CURRENCY'
      },
      DocIntentDataFetcher.META_RECORD_CURRENCY => 'AED'
    };
    Map<String, Object> mergeData = new Map<String, Object>{ 'Opp' => oppData };
    String templateJson = '{"nodes":[{"type":"paragraph","value":"{{Opp.Amount}}"}]}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      !result.contains('{{Opp.Amount}}'),
      'Token should be fully resolved.'
    );
    System.assert(
      result.contains('AED '),
      'AED currency prefix should appear when __currency__=AED: ' + result
    );
  }

  @IsTest
  static void testMergeTemplate_nestedTokenWithTypesInSubmap_formatsCorrectly() {
    // Verifies parentMap/lastKey tracking survives 3-level traversal:
    // {{Opp.Account.AnnualRevenue}} — parentMap at resolution time must be the
    // Account sub-map (not the Opp map) so __types__ inside Account is found.
    Map<String, Object> accountData = new Map<String, Object>{
      'AnnualRevenue' => 50000.0,
      DocIntentDataFetcher.META_FIELD_TYPES => new Map<String, Object>{
        'AnnualRevenue' => 'CURRENCY'
      }
    };
    Map<String, Object> oppData = new Map<String, Object>{
      'Account' => accountData
    };
    Map<String, Object> mergeData = new Map<String, Object>{ 'Opp' => oppData };
    String templateJson = '{"nodes":[{"type":"paragraph","value":"Revenue: {{Opp.Account.AnnualRevenue}}"}]}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      !result.contains('{{Opp.Account.AnnualRevenue}}'),
      'Nested token should be fully resolved.'
    );
    // If __types__ in the Account sub-map was NOT found, the old code path would
    // have produced String.valueOf(50000.0) = '50000.0'. Currency formatting
    // produces a grouped, symbol-prefixed string — no bare '50000.0' should appear.
    System.assert(
      !result.contains('Revenue: 50000.0'),
      'Raw decimal should not appear — nested __types__ should have triggered currency formatting: ' +
      result
    );
    String digitsOnly = result.replaceAll('[^0-9]', '');
    System.assert(
      digitsOnly.contains('5000000'),
      'Digit sequence 5000000 (50000.00) should appear in currency-formatted output: ' +
      result
    );
  }

  @IsTest
  static void testSearchRecords_searchByRecordId_returnsResult() {
    Account acct = [SELECT Id FROM Account LIMIT 1];
    String recordId = acct.Id; // 18-char ID

    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchRecords(
      'Opportunity',
      recordId
    );
    Test.stopTest();

    // The ID fallback path runs for non-Account/Contact objects when the term
    // looks like a Salesforce ID. No opportunity has this Account's ID, so
    // results may be empty — but the key assertion is that no exception is thrown.
    System.assertNotEquals(
      null,
      results,
      'Should return a list (possibly empty) instead of throwing when searching by ID.'
    );
  }

  @IsTest
  static void testSearchRecords_contractByRecordId_returnsResult() {
    Account acct = [SELECT Id FROM Account LIMIT 1];
    Contract c = new Contract(
      AccountId = acct.Id,
      StartDate = Date.today(),
      ContractTerm = 12
    );
    insert c;

    Test.startTest();
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchRecords(
      'Contract',
      c.Id
    );
    Test.stopTest();

    System.assertEquals(
      1,
      results.size(),
      'Should find Contract by pasting its Record ID.'
    );
    System.assertEquals(
      c.Id,
      results[0].id,
      'Returned record Id should match.'
    );
  }

  @IsTest
  static void testSearchRecords_deduplicationWhenBothPathsHitSameRecord() {
    Opportunity opp = new Opportunity(
      Name = 'Dedup Test Opp',
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30),
      AccountId = [SELECT Id FROM Account LIMIT 1]
      .Id
    );
    insert opp;

    Test.startTest();
    // Passing the record ID triggers both the name-field LIKE path (no match
    // because the ID string won't match the Name) and the ID fallback path.
    // seenIds must deduplicate so only one LookupResult is returned.
    List<DocIntentMergeController.LookupResult> results = DocIntentMergeController.searchRecords(
      'Opportunity',
      opp.Id
    );
    Test.stopTest();

    System.assertEquals(
      1,
      results.size(),
      'seenIds deduplication should prevent the same record appearing twice.'
    );
    System.assertEquals(
      opp.Id,
      results[0].id,
      'Returned record should be the opportunity searched by ID.'
    );
  }

  @IsTest
  static void testMergeTemplate_visibilityOnRepeatedItem_perItemContext() {
    // Visibility condition references Contacts.IsPrimary which only exists after
    // the item context is bound. Without the fix, the condition is evaluated
    // against the parent context where Contacts is a list → field resolves null
    // → condition fails → all items are hidden.
    Map<String, Object> primary = new Map<String, Object>{
      'Name' => 'Alice',
      'IsPrimary' => 'true'
    };
    Map<String, Object> secondary = new Map<String, Object>{
      'Name' => 'Bob',
      'IsPrimary' => 'false'
    };

    Map<String, Object> mergeData = new Map<String, Object>{
      'Contacts' => new List<Object>{ primary, secondary }
    };

    String templateJson =
      '{"nodes":[' +
      '{"type":"paragraph","value":"{{Contacts.Name}}",' +
      '"visibility":{"type":"AND","conditions":[{"id":"1","field":"Contacts.IsPrimary","operator":"=","value":"true"}]}}' +
      ']}';

    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      result.contains('Alice'),
      'Primary contact should be visible when IsPrimary = true.'
    );
    System.assert(
      !result.contains('Bob'),
      'Secondary contact should be hidden when IsPrimary != true.'
    );
  }

  @IsTest
  static void testTableGroupExpansion_multilevelHierarchy() {
    // Two opportunities, each with its own line items nested inside.
    Map<String, Object> opp1 = new Map<String, Object>{
      'Id' => '006000000000001AAA',
      'Name' => 'Deal Alpha',
      'StageName' => 'Prospecting',
      'OpportunityLineItem' => new List<Object>{
        new Map<String, Object>{ 'Name' => 'Alpha Widget' },
        new Map<String, Object>{ 'Name' => 'Alpha Gadget' }
      }
    };
    Map<String, Object> opp2 = new Map<String, Object>{
      'Id' => '006000000000002AAA',
      'Name' => 'Deal Beta',
      'StageName' => 'Closed Won',
      'OpportunityLineItem' => new List<Object>{
        new Map<String, Object>{ 'Name' => 'Beta Service' }
      }
    };

    Map<String, Object> mergeData = new Map<String, Object>{
      'Opportunities' => new List<Object>{ opp1, opp2 },
      // Flat aggregate (simulates what DataFetcher puts at top-level)
      'OpportunityLineItem' => new List<Object>{
        new Map<String, Object>{ 'Name' => 'Alpha Widget' },
        new Map<String, Object>{ 'Name' => 'Alpha Gadget' },
        new Map<String, Object>{ 'Name' => 'Beta Service' }
      }
    };

    // Table: header row + opp row + static "Items" row + line-item row
    String templateJson =
      '{"nodes": [{"type":"table","children": [' +
      '{"type":"row","children":[{"type":"cell","value":"Opportunity"},{"type":"cell","value":"Stage"}]},' +
      '{"type":"row","children":[{"type":"cell","value":"{{Opportunities.Name}}"},{"type":"cell","value":"{{Opportunities.StageName}}"}]},' +
      '{"type":"row","children":[{"type":"cell","value":""},{"type":"cell","value":"Items"}]},' +
      '{"type":"row","children":[{"type":"cell","value":""},{"type":"cell","value":"{{OpportunityLineItem.Name}}"}]}' +
      ']}]}';

    Test.startTest();
    String mergedJson = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    // Both opportunity names must appear
    System.assert(
      mergedJson.contains('Deal Alpha'),
      'Opp 1 name should appear.'
    );
    System.assert(
      mergedJson.contains('Deal Beta'),
      'Opp 2 name should appear.'
    );

    // Line items should be grouped: Alpha items before Beta item
    Integer alphaWidgetIdx = mergedJson.indexOf('Alpha Widget');
    Integer alphaGadgetIdx = mergedJson.indexOf('Alpha Gadget');
    Integer betaIdx = mergedJson.indexOf('Beta Service');
    Integer dealBetaIdx = mergedJson.indexOf('Deal Beta');

    System.assert(alphaWidgetIdx > 0, 'Alpha Widget line item should appear.');
    System.assert(alphaGadgetIdx > 0, 'Alpha Gadget line item should appear.');
    System.assert(betaIdx > 0, 'Beta Service line item should appear.');

    // Alpha items should come before Beta item (grouped under Deal Alpha)
    System.assert(
      alphaWidgetIdx < betaIdx && alphaGadgetIdx < betaIdx,
      'Deal Alpha line items should appear before Deal Beta line items.'
    );
    // Deal Beta header row should appear before Beta line item
    System.assert(
      dealBetaIdx < betaIdx,
      'Deal Beta opportunity row should precede its line item row.'
    );

    System.assert(
      !mergedJson.contains('{{Opportunities.Name}}'),
      'Opportunities token should be fully resolved.'
    );
    System.assert(
      !mergedJson.contains('{{OpportunityLineItem.Name}}'),
      'OpportunityLineItem token should be fully resolved.'
    );
  }

  // ── Aggregation tests ──────────────────────────────────────────────────────

  @IsTest
  static void testAgg_count_global() {
    Map<String, Object> data = new Map<String, Object>{
      'Contacts' => new List<Object>{
        new Map<String, Object>{ 'Name' => 'Alice' },
        new Map<String, Object>{ 'Name' => 'Bob' },
        new Map<String, Object>{ 'Name' => 'Carol' }
      }
    };
    String tmpl = '{"nodes":[{"type":"paragraph","value":"Total: {{Contacts.count}}"}]}';
    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      tmpl,
      JSON.serialize(data)
    );
    Test.stopTest();
    System.assert(result.contains('Total: 3'), 'count should resolve to 3.');
    System.assert(
      !result.contains('{{Contacts.count}}'),
      'Token should be resolved.'
    );
  }

  @IsTest
  static void testAgg_sum_global() {
    Map<String, Object> data = new Map<String, Object>{
      'Lines' => new List<Object>{
        new Map<String, Object>{ 'Amount' => 100 },
        new Map<String, Object>{ 'Amount' => 250 },
        new Map<String, Object>{ 'Amount' => 50 }
      }
    };
    String tmpl = '{"nodes":[{"type":"paragraph","value":"Total: {{Lines.sum(Amount)}}"}]}';
    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      tmpl,
      JSON.serialize(data)
    );
    Test.stopTest();
    System.assert(result.contains('Total: 400'), 'sum should be 400.');
  }

  @IsTest
  static void testAgg_minMaxAvg_global() {
    Map<String, Object> data = new Map<String, Object>{
      'Lines' => new List<Object>{
        new Map<String, Object>{ 'Price' => 10 },
        new Map<String, Object>{ 'Price' => 30 },
        new Map<String, Object>{ 'Price' => 20 }
      }
    };
    String tmpl = '{"nodes":[{"type":"paragraph","value":"Min:{{Lines.min(Price)}} Max:{{Lines.max(Price)}} Avg:{{Lines.avg(Price)}}"}]}';
    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      tmpl,
      JSON.serialize(data)
    );
    Test.stopTest();
    System.assert(result.contains('Min:10'), 'min should be 10.');
    System.assert(result.contains('Max:30'), 'max should be 30.');
    System.assert(result.contains('Avg:20'), 'avg of 10+30+20 / 3 = 20.');
  }

  @IsTest
  static void testAgg_countDoesNotTriggerListExpansion() {
    // A paragraph with only {{Contacts.count}} must render ONCE (not repeated per contact).
    Map<String, Object> data = new Map<String, Object>{
      'Contacts' => new List<Object>{
        new Map<String, Object>{ 'Name' => 'Alice' },
        new Map<String, Object>{ 'Name' => 'Bob' }
      }
    };
    String tmpl = '{"nodes":[{"type":"paragraph","value":"Contacts: {{Contacts.count}}"}]}';
    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      tmpl,
      JSON.serialize(data)
    );
    Test.stopTest();
    // The paragraph should appear exactly once (not duplicated per contact).
    System.assertEquals(
      1,
      result.countMatches('"value":"Contacts: 2"'),
      'Paragraph should appear once with resolved count, not repeated per item.'
    );
  }

  @IsTest
  static void testAgg_crossLevelRollup() {
    // {{Opps.sum(Lines.Amount)}} — sum nested child field across parent list
    Map<String, Object> data = new Map<String, Object>{
      'Opps' => new List<Object>{
        new Map<String, Object>{
          'Name' => 'Deal A',
          'Lines' => new List<Object>{
            new Map<String, Object>{ 'Amount' => 100 },
            new Map<String, Object>{ 'Amount' => 200 }
          }
        },
        new Map<String, Object>{
          'Name' => 'Deal B',
          'Lines' => new List<Object>{
            new Map<String, Object>{ 'Amount' => 50 }
          }
        }
      }
    };
    String tmpl = '{"nodes":[{"type":"paragraph","value":"Grand total: {{Opps.sum(Lines.Amount)}}"}]}';
    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      tmpl,
      JSON.serialize(data)
    );
    Test.stopTest();
    System.assert(
      result.contains('Grand total: 350'),
      'Cross-level sum should be 350.'
    );
  }

  @IsTest
  static void testAgg_perItemCountInTableGroup() {
    // Inside a multi-level table, {{Lines.count}} should show per-parent count.
    Map<String, Object> opp1 = new Map<String, Object>{
      'Id' => '006000000000001AAA',
      'Name' => 'Opp One',
      'Lines' => new List<Object>{
        new Map<String, Object>{ 'Name' => 'L1' },
        new Map<String, Object>{ 'Name' => 'L2' }
      }
    };
    Map<String, Object> opp2 = new Map<String, Object>{
      'Id' => '006000000000002AAA',
      'Name' => 'Opp Two',
      'Lines' => new List<Object>{ new Map<String, Object>{ 'Name' => 'L3' } }
    };
    Map<String, Object> data = new Map<String, Object>{
      'Opps' => new List<Object>{ opp1, opp2 },
      'Lines' => new List<Object>{
        new Map<String, Object>{ 'Name' => 'L1' },
        new Map<String, Object>{ 'Name' => 'L2' },
        new Map<String, Object>{ 'Name' => 'L3' }
      }
    };
    // Table: header + opp row (with per-opp line count) + lines row
    String tmpl =
      '{"nodes":[{"type":"table","children":[' +
      '{"type":"row","children":[{"type":"cell","value":"Opp"},{"type":"cell","value":"# Lines"}]},' +
      '{"type":"row","children":[{"type":"cell","value":"{{Opps.Name}}"},{"type":"cell","value":"{{Lines.count}}"}]},' +
      '{"type":"row","children":[{"type":"cell","value":""},{"type":"cell","value":"{{Lines.Name}}"}]}' +
      ']}]}';
    Test.startTest();
    String result = DocIntentMergeController.mergeTemplate(
      tmpl,
      JSON.serialize(data)
    );
    Test.stopTest();
    // Opp One has 2 lines → count = 2; Opp Two has 1 line → count = 1
    System.assert(
      result.contains('"value":"2"'),
      'Opp One should show count=2.'
    );
    System.assert(
      result.contains('"value":"1"'),
      'Opp Two should show count=1.'
    );
  }

  @IsTest
  static void testListItemsExpandPerRecord() {
    // A single template item referencing a list alias should produce one output
    // item per record — the same expansion semantics as table rows.
    String templateJson =
      '{' +
      '"nodes": [{' +
      '"type": "list",' +
      '"listType": "ul",' +
      '"items": [' +
      '{"text": "{{Contacts.LastName}}", "children": [' +
      '{"text": "{{Notes.Body}}", "children": []}' +
      ']}' +
      ']' +
      '}]}';

    Map<String, Object> note1 = new Map<String, Object>{ 'Body' => 'Note A' };
    Map<String, Object> note2 = new Map<String, Object>{ 'Body' => 'Note B' };
    Map<String, Object> contact1 = new Map<String, Object>{
      'LastName' => 'Smith',
      'Notes' => new List<Object>{ note1 }
    };
    Map<String, Object> contact2 = new Map<String, Object>{
      'LastName' => 'Jones',
      'Notes' => new List<Object>{ note2 }
    };
    Map<String, Object> mergeData = new Map<String, Object>{
      'Contacts' => new List<Object>{ contact1, contact2 }
    };

    Test.startTest();
    String merged = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(merged.contains('Smith'), 'First contact should appear');
    System.assert(merged.contains('Jones'), 'Second contact should appear');
    System.assert(
      merged.contains('Note A'),
      'Nested child item for first contact should appear'
    );
    System.assert(
      merged.contains('Note B'),
      'Nested child item for second contact should appear'
    );
    System.assert(!merged.contains('{{'), 'No unresolved tokens should remain');
  }

  @IsTest
  static void testMergeTokensInListItems() {
    String templateJson =
      '{' +
      '"nodes": [{' +
      '"type": "list",' +
      '"listType": "ul",' +
      '"items": [' +
      '{"text": "Name: {{Account.Name}}", "children": []},' +
      '{"text": "Industry: {{Account.Industry}}", "children": [' +
      '{"text": "Sub: {{Account.Name}}", "children": []}' +
      ']}' +
      ']' +
      '}]}';

    Map<String, Object> mergeData = new Map<String, Object>{
      'Account' => new Map<String, Object>{
        'Name' => 'Acme Corp',
        'Industry' => 'Technology'
      }
    };

    Test.startTest();
    String merged = DocIntentMergeController.mergeTemplate(
      templateJson,
      JSON.serialize(mergeData)
    );
    Test.stopTest();

    System.assert(
      merged.contains('Name: Acme Corp'),
      'Top-level list item text token should be resolved'
    );
    System.assert(
      merged.contains('Industry: Technology'),
      'Second list item text token should be resolved'
    );
    System.assert(
      merged.contains('Sub: Acme Corp'),
      'Nested child list item token should be resolved'
    );
    System.assert(!merged.contains('{{'), 'No unresolved tokens should remain');
  }
}