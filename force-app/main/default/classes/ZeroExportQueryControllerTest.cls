@IsTest
private class ZeroExportQueryControllerTest {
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

  private static Template__c insertTemplate() {
    Template__c t = new Template__c(
      Label__c = 'ZEQController Test',
      TemplateKey__c = 'zeq_test_' + System.currentTimeMillis()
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

  @IsTest
  static void getDataByQueryPlan_blankId_throwsAuraHandledException() {
    Boolean threw = false;
    try {
      ZeroExportQueryController.getDataByQueryPlan('');
    } catch (AuraHandledException ex) {
      threw = true;
    }
    System.assert(
      threw,
      'Blank templateVersionId should throw AuraHandledException.'
    );
  }

  @IsTest
  static void getDataByQueryPlan_nullId_throwsAuraHandledException() {
    Boolean threw = false;
    try {
      ZeroExportQueryController.getDataByQueryPlan(null);
    } catch (AuraHandledException ex) {
      threw = true;
    }
    System.assert(
      threw,
      'Null templateVersionId should throw AuraHandledException.'
    );
  }

  @IsTest
  static void getDataByQueryPlan_noDataSources_returnsEmptyJson() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c t = insertTemplate();
      TemplateVersion__c tv = insertVersion(t.Id);

      Test.startTest();
      String result = ZeroExportQueryController.getDataByQueryPlan(tv.Id);
      Test.stopTest();

      System.assertEquals(
        '{}',
        result,
        'No data sources should return empty JSON object.'
      );
    }
  }

  @IsTest
  static void getDataByQueryPlan_noPrimarySource_returnsEmptyJson() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c t = insertTemplate();
      TemplateVersion__c tv = insertVersion(t.Id);
      insert new TemplateDataSource__c(
        TemplateVersion__c = tv.Id,
        Alias__c = 'Acct',
        Role__c = 'Unrelated',
        PrimaryObject__c = 'Account',
        IsActive__c = true,
        ExecutionOrder__c = 1
      );

      Test.startTest();
      String result = ZeroExportQueryController.getDataByQueryPlan(tv.Id);
      Test.stopTest();

      System.assertEquals(
        '{}',
        result,
        'No Primary TDS should return empty JSON object.'
      );
    }
  }

  @IsTest
  static void getDataByQueryPlan_validPlan_returnsJsonWithAliasKey() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Account a = new Account(Name = 'ZEQController Test Acct');
      insert a;

      Template__c t = insertTemplate();
      TemplateVersion__c tv = insertVersion(t.Id);
      insert new TemplateDataSource__c(
        TemplateVersion__c = tv.Id,
        Alias__c = 'Accts',
        Role__c = 'Primary',
        PrimaryObject__c = 'Account',
        Fields__c = 'Name',
        FilterClause__c = 'Name = \'ZEQController Test Acct\'',
        LimitClause__c = 10,
        IsActive__c = true,
        ExecutionOrder__c = 1
      );

      Test.startTest();
      String result = ZeroExportQueryController.getDataByQueryPlan(tv.Id);
      Test.stopTest();

      System.assertNotEquals(null, result);
      Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(
        result
      );
      System.assert(
        parsed.containsKey('Accts'),
        'Result JSON should contain the Primary alias key.'
      );
      List<Object> rows = (List<Object>) parsed.get('Accts');
      System.assert(rows.size() >= 1, 'At least one account row expected.');
      Map<String, Object> row = (Map<String, Object>) rows[0];
      System.assertEquals('ZEQController Test Acct', row.get('Name'));
    }
  }
}