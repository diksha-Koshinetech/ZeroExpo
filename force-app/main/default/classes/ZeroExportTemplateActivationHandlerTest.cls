@isTest
private class ZeroExportTemplateActivationHandlerTest {
  private static void setFreePlan() {
    FeatureManagement.setPackageIntegerValue('PlanTier', 1);
    FeatureManagement.setPackageIntegerValue('MaxActiveTemplates', 1);
    FeatureManagement.setPackageBooleanValue('HasUnlimitedTemplates', false);
    FeatureManagement.setPackageBooleanValue('IsSpecialCustomer', false);
  }

  private static void setStarterPlan() {
    FeatureManagement.setPackageIntegerValue('PlanTier', 2);
    FeatureManagement.setPackageIntegerValue('MaxActiveTemplates', 10);
    FeatureManagement.setPackageBooleanValue('HasUnlimitedTemplates', false);
    FeatureManagement.setPackageBooleanValue('IsSpecialCustomer', false);
  }

  private static void setSpecialCustomer(Integer maxTemplates) {
    FeatureManagement.setPackageIntegerValue('PlanTier', 1);
    FeatureManagement.setPackageIntegerValue(
      'MaxActiveTemplates',
      maxTemplates
    );
    FeatureManagement.setPackageBooleanValue('HasUnlimitedTemplates', false);
    FeatureManagement.setPackageBooleanValue('IsSpecialCustomer', true);
  }

  private static Template__c makeTemplate(Boolean isActive) {
    return new Template__c(
      Label__c = 'Test Template ' + Math.random(),
      TemplateKey__c = 'test_key_' +
        String.valueOf(Math.random()).replace('.', '_'),
      IsActive__c = isActive
    );
  }

  @isTest
  static void validateBeforeUpdateAllowsFirstActivationOnFreePlan() {
    User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(u) {
      setFreePlan();
    }

    Template__c template = makeTemplate(false);
    insert template;

    Map<Id, Template__c> oldMap = new Map<Id, Template__c>{
      template.Id => new Template__c(Id = template.Id, IsActive__c = false)
    };
    template.IsActive__c = true;

    Test.startTest();
    ZeroExportTemplateActivationHandler.validateBeforeUpdate(
      new List<Template__c>{ template },
      oldMap
    );
    Test.stopTest();

    System.assert(
      !template.hasErrors(),
      'Expected no error for first activation'
    );
  }

  @isTest
  static void validateBeforeUpdateBlocksWhenQuotaExceeded() {
    User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(u) {
      setFreePlan();
    }

    Template__c existing = makeTemplate(true);
    insert existing;

    Template__c newTemplate = makeTemplate(false);
    insert newTemplate;

    Map<Id, Template__c> oldMap = new Map<Id, Template__c>{
      newTemplate.Id => new Template__c(
        Id = newTemplate.Id,
        IsActive__c = false
      )
    };
    newTemplate.IsActive__c = true;

    Test.startTest();
    ZeroExportTemplateActivationHandler.validateBeforeUpdate(
      new List<Template__c>{ newTemplate },
      oldMap
    );
    Test.stopTest();

    System.assert(
      newTemplate.hasErrors(),
      'Expected quota error on newTemplate'
    );
  }

  @isTest
  static void validateBeforeUpdateIgnoresNonActivationChanges() {
    User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(u) {
      setFreePlan();
    }

    Template__c template = makeTemplate(false);
    insert template;

    Map<Id, Template__c> oldMap = new Map<Id, Template__c>{
      template.Id => new Template__c(Id = template.Id, IsActive__c = true)
    };
    template.IsActive__c = false;

    Test.startTest();
    ZeroExportTemplateActivationHandler.validateBeforeUpdate(
      new List<Template__c>{ template },
      oldMap
    );
    Test.stopTest();

    System.assert(
      !template.hasErrors(),
      'Deactivation should not trigger quota check'
    );
  }

  @isTest
  static void validateBeforeUpdateAllowsSpecialCustomerExtraTemplates() {
    User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(u) {
      setSpecialCustomer(3);
    }

    Template__c t1 = makeTemplate(true);
    insert t1;
    Template__c t2 = makeTemplate(true);
    insert t2;
    Template__c t3 = makeTemplate(false);
    insert t3;

    Map<Id, Template__c> oldMap = new Map<Id, Template__c>{
      t3.Id => new Template__c(Id = t3.Id, IsActive__c = false)
    };
    t3.IsActive__c = true;

    Test.startTest();
    ZeroExportTemplateActivationHandler.validateBeforeUpdate(
      new List<Template__c>{ t3 },
      oldMap
    );
    Test.stopTest();

    System.assert(
      !t3.hasErrors(),
      'Third slot should be allowed for special customer'
    );
  }

  @isTest
  static void validateBeforeInsertBlocksWhenQuotaExceeded() {
    User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(u) {
      setFreePlan();
    }

    Template__c existing = makeTemplate(true);
    insert existing;

    Template__c newTemplate = makeTemplate(true);

    Test.startTest();
    ZeroExportTemplateActivationHandler.validateBeforeInsert(
      new List<Template__c>{ newTemplate }
    );
    Test.stopTest();

    System.assert(newTemplate.hasErrors(), 'Expected quota error on insert');
  }

  @isTest
  static void enforceQuotaSkippedWhenUnlimitedPlan() {
    User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(u) {
      FeatureManagement.setPackageIntegerValue('PlanTier', 1);
      FeatureManagement.setPackageIntegerValue('MaxActiveTemplates', 1);
      FeatureManagement.setPackageBooleanValue('HasUnlimitedTemplates', true);
      FeatureManagement.setPackageBooleanValue('IsSpecialCustomer', false);
    }

    Template__c existing = makeTemplate(true);
    insert existing;

    Template__c newTemplate = makeTemplate(false);
    insert newTemplate;

    Map<Id, Template__c> oldMap = new Map<Id, Template__c>{
      newTemplate.Id => new Template__c(
        Id = newTemplate.Id,
        IsActive__c = false
      )
    };
    newTemplate.IsActive__c = true;

    Test.startTest();
    ZeroExportTemplateActivationHandler.validateBeforeUpdate(
      new List<Template__c>{ newTemplate },
      oldMap
    );
    Test.stopTest();

    System.assert(
      !newTemplate.hasErrors(),
      'Unlimited plan must bypass quota regardless of active template count'
    );
  }

  @isTest
  static void validateBeforeUpdateAllowsAtomicDeactivateAndActivate() {
    User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    System.runAs(u) {
      setFreePlan();
    }

    Template__c activeTemplate = makeTemplate(true);
    insert activeTemplate;
    Template__c inactiveTemplate = makeTemplate(false);
    insert inactiveTemplate;

    List<Template__c> batch = new List<Template__c>{
      activeTemplate,
      inactiveTemplate
    };
    Map<Id, Template__c> oldMap = new Map<Id, Template__c>{
      activeTemplate.Id => new Template__c(
        Id = activeTemplate.Id,
        IsActive__c = true
      ),
      inactiveTemplate.Id => new Template__c(
        Id = inactiveTemplate.Id,
        IsActive__c = false
      )
    };
    activeTemplate.IsActive__c = false;
    inactiveTemplate.IsActive__c = true;

    Test.startTest();
    ZeroExportTemplateActivationHandler.validateBeforeUpdate(batch, oldMap);
    Test.stopTest();

    System.assert(
      !inactiveTemplate.hasErrors(),
      'Atomic swap should be allowed within quota'
    );
  }
}