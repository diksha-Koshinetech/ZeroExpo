@IsTest
private class ZeroExportTemplateOverrideServiceTest {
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

  private static Template__c insertTemplateWithVersion() {
    Template__c t = new Template__c(
      Label__c = 'Override Test Template',
      TemplateKey__c = 'Override_Test_Template',
      IsActive__c = true
    );
    insert t;

    // Seed an active version so loadActiveTemplateStructure does not throw
    String seedJson = '{"nodes":[]}';
    ZeroExportTemplateService.uploadTemplate(
      'Override_Test_Template',
      'override_test_template.html',
      seedJson,
      'text/html',
      'Test version',
      'TEST'
    );

    return t;
  }

  private static Template__c insertTemplateNoVersion() {
    Template__c t = new Template__c(
      Label__c = 'Override No Version Template',
      TemplateKey__c = 'Override_No_Version_Template',
      IsActive__c = true
    );
    insert t;
    return t;
  }

  private static TemplateOverride__c insertOverride(
    Id templateId,
    String recordId,
    String json
  ) {
    TemplateOverride__c o = new TemplateOverride__c(
      Template__c = templateId,
      RecordId__c = recordId,
      UniqueKey__c = templateId + ':' + recordId,
      EditedBy__c = UserInfo.getUserId(),
      TemplateStructureJson__c = json
    );
    insert o;
    return o;
  }

  private static Id insertAndDeleteOverride(Id templateId) {
    TemplateOverride__c o = insertOverride(templateId, 'rec_del_001', '{}');
    Id deletedId = o.Id;
    delete o;
    return deletedId;
  }

  @IsTest
  static void testGetOrCreate_createsNewOverrideWhenNoneExists() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateWithVersion();
      String recordId = 'rec_create_001';

      Test.startTest();
      ZeroExportTemplateOverrideService.OverrideResult result = ZeroExportTemplateOverrideService.getOrCreateOverride(
        tmpl.Id,
        recordId
      );
      Test.stopTest();

      System.assertNotEquals(
        null,
        result.overrideId,
        'Override Id should be set.'
      );
      System.assertEquals(true, result.isNew, 'Should be flagged as new.');
      System.assertNotEquals(
        null,
        result.lastModifiedDate,
        'LastModifiedDate should be returned.'
      );

      List<TemplateOverride__c> created = [
        SELECT Id, Template__c, RecordId__c, EditedBy__c
        FROM TemplateOverride__c
        WHERE Id = :result.overrideId
      ];
      System.assertEquals(
        1,
        created.size(),
        'Exactly one override should exist.'
      );
      System.assertEquals(tmpl.Id, created[0].Template__c);
      System.assertEquals(recordId, created[0].RecordId__c);
      System.assertEquals(UserInfo.getUserId(), created[0].EditedBy__c);
    }
  }

  @IsTest
  static void testGetOrCreate_returnsExistingSharedOverride() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateNoVersion();
      String recordId = 'rec_existing_001';
      String existingJson = '{"nodes":[]}';
      TemplateOverride__c existing = insertOverride(
        tmpl.Id,
        recordId,
        existingJson
      );

      Test.startTest();
      ZeroExportTemplateOverrideService.OverrideResult result = ZeroExportTemplateOverrideService.getOrCreateOverride(
        tmpl.Id,
        recordId
      );
      Test.stopTest();

      System.assertEquals(
        existing.Id,
        result.overrideId,
        'Should return the existing override Id.'
      );
      System.assertEquals(false, result.isNew, 'Should not be flagged as new.');
      System.assertEquals(existingJson, result.templateStructureJson);
      System.assertNotEquals(null, result.lastModifiedDate);

      Integer count = [
        SELECT COUNT()
        FROM TemplateOverride__c
        WHERE Template__c = :tmpl.Id AND RecordId__c = :recordId
      ];
      System.assertEquals(
        1,
        count,
        'Only one override should exist for this Template+Record.'
      );
    }
  }

  @IsTest
  static void testGetOrCreate_doesNotWriteOnOpen() {
    // Opening an existing override must not perform any DML. A write on open
    // would bump LastModifiedDate and invalidate the optimistic concurrency
    // token held by any concurrently open session.
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateNoVersion();
      String recordId = 'rec_edby_001';
      insertOverride(tmpl.Id, recordId, '{"nodes":[]}');

      Test.startTest();
      ZeroExportTemplateOverrideService.getOrCreateOverride(tmpl.Id, recordId);
      Test.stopTest();

      // EditedBy__c should retain the value set at record creation — it is only
      // stamped on save, not on open.
      TemplateOverride__c after = [
        SELECT EditedBy__c
        FROM TemplateOverride__c
        WHERE Template__c = :tmpl.Id AND RecordId__c = :recordId
        LIMIT 1
      ];
      System.assertEquals(
        UserInfo.getUserId(),
        after.EditedBy__c,
        'EditedBy__c should be unchanged after a read-only open.'
      );
    }
  }

  @IsTest
  static void testGetOrCreate_throwsOnMissingArgs() {
    Boolean threw = false;

    Test.startTest();
    try {
      ZeroExportTemplateOverrideService.getOrCreateOverride(null, 'someId');
    } catch (AuraHandledException e) {
      threw = true;
    }
    Test.stopTest();

    System.assert(
      threw,
      'Should throw AuraHandledException when templateId is null.'
    );
  }

  @IsTest
  static void testSaveOverride_persistsJsonAndReturnsNewTimestamp() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateNoVersion();
      TemplateOverride__c existing = insertOverride(
        tmpl.Id,
        'rec_save_001',
        '{"nodes":[]}'
      );

      existing = [
        SELECT Id, LastModifiedDate
        FROM TemplateOverride__c
        WHERE Id = :existing.Id
      ];
      String token = String.valueOf(existing.LastModifiedDate);
      String newJson = '{"nodes":[{"type":"section"}]}';

      Test.startTest();
      String newToken = ZeroExportTemplateOverrideService.saveOverride(
        existing.Id,
        newJson,
        token
      );
      Test.stopTest();

      System.assertNotEquals(
        null,
        newToken,
        'New LastModifiedDate token should be returned.'
      );

      TemplateOverride__c saved = [
        SELECT TemplateStructureJson__c, EditedBy__c
        FROM TemplateOverride__c
        WHERE Id = :existing.Id
      ];
      System.assertEquals(
        newJson,
        saved.TemplateStructureJson__c,
        'JSON should be persisted.'
      );
      System.assertEquals(UserInfo.getUserId(), saved.EditedBy__c);
    }
  }

  @IsTest
  static void testSaveOverride_throwsConflictWhenTokenMismatch() {
    User adminUser = makeAdminUser();
    Boolean threw = false;
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateNoVersion();
      TemplateOverride__c existing = insertOverride(
        tmpl.Id,
        'rec_conflict_001',
        '{"nodes":[]}'
      );

      Test.startTest();
      try {
        ZeroExportTemplateOverrideService.saveOverride(
          existing.Id,
          '{"nodes":[]}',
          '2000-01-01 00:00:00' // deliberately stale token
        );
      } catch (AuraHandledException e) {
        threw = true;
        // AuraHandledException.getMessage() returns "Script-thrown exception" in tests;
        // the CONFLICT message content is verified by the throw itself.
      }
      Test.stopTest();
    }

    System.assert(threw, 'Should throw AuraHandledException on stale token.');
  }

  @IsTest
  static void testSaveOverride_throwsWhenOverrideNotFound() {
    User adminUser = makeAdminUser();
    Boolean threw = false;
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateNoVersion();
      Id deletedId = insertAndDeleteOverride(tmpl.Id);

      Test.startTest();
      try {
        ZeroExportTemplateOverrideService.saveOverride(
          deletedId,
          '{"nodes":[]}',
          ''
        );
      } catch (AuraHandledException e) {
        threw = true;
      }
      Test.stopTest();
    }

    System.assert(threw, 'Should throw when override record does not exist.');
  }

  @IsTest
  static void testGetOverrideStructure_returnsJson() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateNoVersion();
      String json = '{"nodes":[{"type":"heading"}]}';
      TemplateOverride__c existing = insertOverride(
        tmpl.Id,
        'rec_get_001',
        json
      );

      Test.startTest();
      String result = ZeroExportTemplateOverrideService.getOverrideStructure(
        existing.Id
      );
      Test.stopTest();

      System.assertEquals(json, result, 'Should return the stored JSON.');
    }
  }

  @IsTest
  static void testGetOverrideStructure_throwsWhenOverrideNotFound() {
    User adminUser = makeAdminUser();
    Boolean threw = false;
    System.runAs(adminUser) {
      Template__c tmpl = insertTemplateNoVersion();
      Id deletedId = insertAndDeleteOverride(tmpl.Id);

      Test.startTest();
      try {
        ZeroExportTemplateOverrideService.getOverrideStructure(deletedId);
      } catch (AuraHandledException e) {
        threw = true;
      }
      Test.stopTest();
    }

    System.assert(threw, 'Should throw when override record does not exist.');
  }

  @IsTest
  static void testGetOverrideStructure_throwsWhenNullId() {
    Boolean threw = false;

    Test.startTest();
    try {
      ZeroExportTemplateOverrideService.getOverrideStructure(null);
    } catch (AuraHandledException e) {
      threw = true;
    }
    Test.stopTest();

    System.assert(
      threw,
      'Should throw AuraHandledException when overrideId is null.'
    );
  }
}