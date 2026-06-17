@isTest
private class ZeroExportRuntimeStateServiceTest {
  private static Template__c makeTemplate() {
    return new Template__c(
      Label__c = 'Test Template ' + Math.random(),
      TemplateKey__c = 'test_key_' +
        String.valueOf(Math.random()).replace('.', '_'),
      IsActive__c = false
    );
  }

  @isTest
  static void getStateForUpdateCreatesDefaultRowWhenAbsent() {
    Test.startTest();
    ZeroExportRuntimeState__c state = ZeroExportRuntimeStateService.getStateForUpdate();
    Test.stopTest();

    System.assertNotEquals(
      null,
      state.Id,
      'State row should have been created'
    );
    System.assertEquals('DEFAULT', state.Name);
  }

  @isTest
  static void getStateForUpdateReturnsExistingRow() {
    ZeroExportRuntimeState__c existing = new ZeroExportRuntimeState__c(
      Name = 'DEFAULT'
    );
    insert existing;

    Test.startTest();
    ZeroExportRuntimeState__c state = ZeroExportRuntimeStateService.getStateForUpdate();
    Test.stopTest();

    System.assertEquals(existing.Id, state.Id);
  }

  @isTest
  static void mutationMethodsAreNoOpsForCompatibility() {
    DateTime beforeMutation = System.now();
    ZeroExportRuntimeState__c state = new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      ActiveTemplateId__c = 'a01234567890123AAA',
      ActiveTemplateVersionId__c = 'a02234567890123AAA',
      LastTemplateActivatedAt__c = System.now().addHours(-2),
      LastVersionActivatedAt__c = System.now().addMinutes(-30)
    );
    insert state;

    Template__c template = makeTemplate();
    insert template;

    TemplateVersion__c version = new TemplateVersion__c(
      Template__c = template.Id
    );
    insert version;

    Test.startTest();
    ZeroExportRuntimeState__c locked = ZeroExportRuntimeStateService.getStateForUpdate();
    ZeroExportRuntimeStateService.templateActivated(template.Id, locked);
    ZeroExportRuntimeStateService.templateDeactivated(template.Id, locked);
    ZeroExportRuntimeStateService.templateVersionActivated(version.Id, locked);
    ZeroExportRuntimeStateService.templateVersionDeactivated(
      version.Id,
      locked
    );
    ZeroExportRuntimeStateService.templateDeactivatedBulk(
      new Set<Id>{ template.Id },
      locked
    );
    ZeroExportRuntimeStateService.templateDeletedBulk(
      new Set<Id>{ template.Id },
      locked
    );
    ZeroExportRuntimeStateService.templateVersionDeactivatedBulk(
      new Set<Id>{ version.Id },
      locked
    );
    ZeroExportRuntimeStateService.templateVersionDeletedBulk(
      new Set<Id>{ version.Id },
      locked
    );
    Test.stopTest();

    ZeroExportRuntimeState__c result = [
      SELECT
        ActiveTemplateId__c,
        ActiveTemplateVersionId__c,
        LastTemplateActivatedAt__c,
        LastVersionActivatedAt__c
      FROM ZeroExportRuntimeState__c
      WHERE Name = 'DEFAULT'
      LIMIT 1
    ];
    System.assertEquals('a01234567890123AAA', result.ActiveTemplateId__c);
    System.assertEquals(
      'a02234567890123AAA',
      result.ActiveTemplateVersionId__c
    );
    System.assert(
      result.LastTemplateActivatedAt__c < beforeMutation,
      'Template activation timestamp should remain unchanged'
    );
    System.assert(
      result.LastVersionActivatedAt__c < beforeMutation,
      'Version activation timestamp should remain unchanged'
    );
  }

  @isTest
  static void cooldownRemainingApisReturnNull() {
    insert new ZeroExportRuntimeState__c(Name = 'DEFAULT');

    Test.startTest();
    String templateResult = ZeroExportRuntimeStateService.getTemplateCooldownRemaining();
    String versionResult = ZeroExportRuntimeStateService.getVersionCooldownRemaining();
    Test.stopTest();

    System.assertEquals(null, templateResult);
    System.assertEquals(null, versionResult);
  }

  @isTest
  static void isDebugEnabledReturnsFalseWhenNoState() {
    Test.startTest();
    Boolean result = ZeroExportRuntimeStateService.isDebugEnabled();
    Test.stopTest();

    System.assertEquals(
      false,
      result,
      'Should be false when no state row exists'
    );
  }

  @isTest
  static void isDebugEnabledReturnsFalseWhenFlagOff() {
    insert new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      DebugEnabled__c = false
    );

    Test.startTest();
    Boolean result = ZeroExportRuntimeStateService.isDebugEnabled();
    Test.stopTest();

    System.assertEquals(false, result);
  }

  @isTest
  static void isDebugEnabledReturnsTrueWhenFlagOn() {
    insert new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      DebugEnabled__c = true
    );

    Test.startTest();
    Boolean result = ZeroExportRuntimeStateService.isDebugEnabled();
    Test.stopTest();

    System.assertEquals(true, result);
  }
}