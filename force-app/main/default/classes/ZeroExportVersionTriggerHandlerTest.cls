@isTest
private class ZeroExportVersionTriggerHandlerTest {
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

  private static Template__c makeTemplate() {
    Template__c t = new Template__c(
      Label__c = 'Test ' + Math.random(),
      TemplateKey__c = 'test_' +
        String.valueOf(Math.random()).replace('.', '_'),
      IsActive__c = true
    );
    insert t;
    return t;
  }

  private static TemplateVersion__c makeVersion(
    Id templateId,
    Boolean isActive
  ) {
    TemplateVersion__c v = new TemplateVersion__c(
      Template__c = templateId,
      IsActive__c = isActive,
      TemplateStructure__c = '{}'
    );
    insert v;
    return v;
  }

  @isTest
  static void activatingVersionBlockedWhenAnotherAlreadyActive() {
    Template__c template = makeTemplate();
    TemplateVersion__c activeVer = makeVersion(template.Id, true);
    TemplateVersion__c inactiveVer = makeVersion(template.Id, false);

    Map<Id, TemplateVersion__c> oldMap = new Map<Id, TemplateVersion__c>{
      inactiveVer.Id => new TemplateVersion__c(
        Id = inactiveVer.Id,
        Template__c = template.Id,
        IsActive__c = false
      )
    };
    inactiveVer.IsActive__c = true;

    Test.startTest();
    ZeroExportTemplateVersionTriggerHandler.handleBeforeUpdate(
      new List<TemplateVersion__c>{ inactiveVer },
      oldMap
    );
    Test.stopTest();

    System.assert(
      inactiveVer.hasErrors(),
      'Expected error: only one active version allowed per template'
    );
  }

  @isTest
  static void activatingVersionAllowedWhenNoOtherActive() {
    Template__c template = makeTemplate();
    TemplateVersion__c inactiveVer = makeVersion(template.Id, false);

    // Deactivate any version that may have been set active by autoActivateParentTemplates
    List<TemplateVersion__c> others = [
      SELECT Id, IsActive__c
      FROM TemplateVersion__c
      WHERE Template__c = :template.Id AND Id != :inactiveVer.Id
    ];
    for (TemplateVersion__c v : others) {
      v.IsActive__c = false;
    }
    if (!others.isEmpty()) {
      update as system others;
    }

    Map<Id, TemplateVersion__c> oldMap = new Map<Id, TemplateVersion__c>{
      inactiveVer.Id => new TemplateVersion__c(
        Id = inactiveVer.Id,
        Template__c = template.Id,
        IsActive__c = false
      )
    };
    inactiveVer.IsActive__c = true;

    Test.startTest();
    ZeroExportTemplateVersionTriggerHandler.handleBeforeUpdate(
      new List<TemplateVersion__c>{ inactiveVer },
      oldMap
    );
    Test.stopTest();

    System.assert(
      !inactiveVer.hasErrors(),
      'Activation should be allowed when no other active version exists'
    );
  }

  @isTest
  static void deletingVersionOnLockedTemplateIsBlocked() {
    Template__c template = new Template__c(
      Label__c = 'Locked ' + Math.random(),
      TemplateKey__c = 'locked_' +
        String.valueOf(Math.random()).replace('.', '_'),
      IsActive__c = false,
      IsLocked__c = false
    );
    insert as system template;

    TemplateVersion__c ver = new TemplateVersion__c(
      Template__c = template.Id,
      IsActive__c = false,
      TemplateStructure__c = '{}'
    );
    insert as system ver;

    template.IsLocked__c = true;
    update as system template;

    Test.startTest();
    ZeroExportTemplateVersionTriggerHandler.handleBeforeDelete(
      new List<TemplateVersion__c>{ ver }
    );
    Test.stopTest();

    System.assert(
      ver.hasErrors(),
      'Expected delete blocked on locked template'
    );
  }

  @isTest
  static void afterDeleteInvalidatesTemplateCache() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c template = makeTemplate();
      TemplateVersion__c activeVer = makeVersion(template.Id, true);
      TemplateVersion__c deletedVer = makeVersion(template.Id, false);
      String templateKey = template.TemplateKey__c;

      Test.startTest();
      Integer beforeFirstFetch = Limits.getQueries();
      String resolvedBefore = ZeroExportTemplateService.getActiveTemplateBody(
        templateKey
      );
      Integer afterFirstFetch = Limits.getQueries();

      ZeroExportTemplateVersionTriggerHandler.handleAfterDelete(
        new List<TemplateVersion__c>{ deletedVer }
      );

      Integer beforeSecondFetch = Limits.getQueries();
      String resolvedAfter = ZeroExportTemplateService.getActiveTemplateBody(
        templateKey
      );
      Integer afterSecondFetch = Limits.getQueries();
      Test.stopTest();

      System.assertNotEquals(null, resolvedBefore);
      System.assertNotEquals(null, resolvedAfter);
      System.assert(
        afterFirstFetch > beforeFirstFetch,
        'Initial fetch should perform queries'
      );
      System.assert(
        afterSecondFetch > beforeSecondFetch,
        'Fetch after delete should re-query after cache invalidation'
      );
    }
  }
}