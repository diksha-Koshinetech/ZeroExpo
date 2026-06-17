@IsTest
private class ZeroExportPostInstallHandlerTest {
  @IsTest
  static void testFirstInstallCreatesDemoTemplates() {
    ZeroExportPostInstallHandler postinstall = new ZeroExportPostInstallHandler();

    Test.testInstall(postinstall, null);

    List<Template__c> templates = [
      SELECT TemplateKey__c
      FROM Template__c
      WHERE
        TemplateKey__c IN (
          'Default_Template',
          'Invoice_Template',
          'General_Service_Agreement',
          'Enterprise_Quote_Template',
          'Offer_Letter_Template'
        )
      WITH SYSTEM_MODE
    ];
    System.assertEquals(
      5,
      templates.size(),
      'All 5 demo templates should be inserted on first install'
    );
  }

  @IsTest
  static void testUpgradeSkipsDemoTemplates() {
    ZeroExportPostInstallHandler postinstall = new ZeroExportPostInstallHandler();

    // Upgrade from a prior version — demo templates must not be re-inserted.
    Test.testInstall(postinstall, new Version(0, 4, 0), true);

    List<Template__c> templates = [
      SELECT TemplateKey__c
      FROM Template__c
      WHERE
        TemplateKey__c IN (
          'Default_Template',
          'Invoice_Template',
          'General_Service_Agreement',
          'Enterprise_Quote_Template',
          'Offer_Letter_Template'
        )
      WITH SYSTEM_MODE
    ];
    System.assertEquals(
      0,
      templates.size(),
      'Demo templates must not be inserted on package upgrade'
    );
  }
}