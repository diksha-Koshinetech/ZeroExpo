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
}