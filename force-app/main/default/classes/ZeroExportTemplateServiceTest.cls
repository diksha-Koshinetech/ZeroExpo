@IsTest
private class ZeroExportTemplateServiceTest {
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

  @IsTest
  static void testUploadAndResolveBody() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'Default Template',
        TemplateKey__c = 'Default_Template'
      );

      Map<String, Object> templateJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'section',
            'children' => new List<Object>{
              new Map<String, Object>{
                'type' => 'heading',
                'value' => 'Hello Template',
                'level' => 'H1',
                'style' => new Map<String, Object>()
              }
            }
          }
        }
      };
      String jsonContent = JSON.serialize(templateJson);

      Test.startTest();
      Id mappingId = ZeroExportTemplateService.uploadTemplate(
        'Default_Template',
        'default_template.html',
        jsonContent,
        'text/html',
        'Default template upload',
        'TEST'
      );
      String resolved = ZeroExportTemplateService.getActiveTemplateBody(
        'Default_Template'
      );
      Test.stopTest();

      System.assertNotEquals(
        null,
        mappingId,
        'Expected upserted TemplateVersion Id.'
      );

      Map<String, Object> resolvedJson = (Map<String, Object>) JSON.deserializeUntyped(
        resolved
      );
      System.assert(
        resolvedJson.containsKey('nodes'),
        'Resolved body should have nodes.'
      );

      TemplateVersion__c version = [
        SELECT
          Template__r.TemplateKey__c,
          ContentDocumentId__c,
          TemplateStructure__c,
          IsActive__c
        FROM TemplateVersion__c
        WHERE Id = :mappingId
        LIMIT 1
      ];

      System.assertEquals(
        'Default_Template',
        version.Template__r.TemplateKey__c
      );
      System.assertEquals(true, version.IsActive__c);
      System.assertNotEquals(null, version.ContentDocumentId__c);
      System.assertNotEquals(null, version.TemplateStructure__c);
    }
  }

  @IsTest
  static void testUploadRejectsInvalidType() {
    Boolean didThrow = false;

    try {
      ZeroExportTemplateService.uploadTemplate(
        'Default_Template',
        'template.pdf',
        'not-html',
        'application/pdf',
        'invalid upload',
        'TEST'
      );
    } catch (AuraHandledException e) {
      didThrow = true;
    }

    System.assertEquals(true, didThrow, 'Invalid content type should throw.');
  }

  @IsTest
  static void testImportExportRoundTrip() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'System Template',
        TemplateKey__c = 'System_Template',
        TemplateType__c = 'HTML'
      );

      Map<String, Object> templateJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'section',
            'children' => new List<Object>{
              new Map<String, Object>{
                'type' => 'paragraph',
                'value' => 'System template content',
                'style' => new Map<String, Object>()
              }
            }
          }
        }
      };
      String jsonContent = JSON.serialize(templateJson);

      String payload = JSON.serialize(
        new Map<String, Object>{
          'templateKey' => 'System_Template',
          'templateType' => 'HTML',
          'htmlContent' => jsonContent,
          'versionLabel' => 'System_v1'
        }
      );

      Test.startTest();
      Id mappingId = ZeroExportTemplateService.importTemplate(payload);
      String exported = ZeroExportTemplateService.exportTemplate(
        'System_Template'
      );
      Test.stopTest();

      System.assertNotEquals(
        null,
        mappingId,
        'Import should create/update mapping.'
      );

      Map<String, Object> exportedMap = (Map<String, Object>) JSON.deserializeUntyped(
        exported
      );

      System.assertEquals(
        'System_Template',
        (String) exportedMap.get('templateKey')
      );
      System.assertEquals('HTML', (String) exportedMap.get('templateType'));

      String exportedContent = (String) exportedMap.get('htmlContent');
      Map<String, Object> exportedContentJson = (Map<String, Object>) JSON.deserializeUntyped(
        exportedContent
      );
      System.assert(
        exportedContentJson.containsKey('nodes'),
        'Exported content should have nodes.'
      );
    }
  }

  @IsTest
  static void testInitializeDemoTemplates() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Test.startTest();
      ZeroExportTemplateContentLibrary.initializeDemoTemplates();
      Test.stopTest();

      List<TemplateVersion__c> versions = [
        SELECT Id, Template__r.TemplateKey__c
        FROM TemplateVersion__c
        WHERE
          Template__r.TemplateKey__c IN (
            'Default_Template',
            'Invoice_Template',
            'General_Service_Agreement',
            'Enterprise_Quote_Template',
            'Offer_Letter_Template'
          )
      ];
      System.assertEquals(
        5,
        versions.size(),
        'Expected one TemplateVersion__c per demo template.'
      );

      Set<Id> versionIds = new Set<Id>();
      for (TemplateVersion__c v : versions) {
        versionIds.add(v.Id);
      }
      List<TemplateDataSource__c> tdsRecords = [
        SELECT Id, Alias__c, Fields__c
        FROM TemplateDataSource__c
        WHERE TemplateVersion__c IN :versionIds
      ];
      // Default(1) + Invoice(2) + GSA(2) + Quote(4: primary + QuoteLineItems + Opportunity + Account) + OfferLetter(1) = 10
      System.assertEquals(
        10,
        tdsRecords.size(),
        'Expected 10 TemplateDataSource__c records across all 5 demo templates.'
      );

      Map<String, TemplateDataSource__c> tdsByAlias = new Map<String, TemplateDataSource__c>();
      for (TemplateDataSource__c tds : tdsRecords) {
        tdsByAlias.put(tds.Alias__c, tds);
      }
      System.assert(
        String.isNotBlank(tdsByAlias.get('Account')?.Fields__c),
        'Account TDS should have Fields__c set.'
      );
      System.assert(
        String.isNotBlank(tdsByAlias.get('Opportunity')?.Fields__c),
        'Opportunity TDS should have Fields__c set.'
      );
      System.assert(
        String.isNotBlank(tdsByAlias.get('OpportunityLineItems')?.Fields__c),
        'OpportunityLineItems TDS should have Fields__c set.'
      );
      System.assert(
        String.isNotBlank(tdsByAlias.get('Contract')?.Fields__c),
        'Contract TDS should have Fields__c set.'
      );
    }
  }

  @IsTest
  static void testGetMergedTemplateBodyForVersion_validAndNotFound() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'Merge Body Test',
        TemplateKey__c = 'Merge_Body_Test'
      );

      Map<String, Object> templateJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'paragraph',
            'value' => 'Name: {{Account.Name}}',
            'style' => new Map<String, Object>()
          }
        }
      };

      Id versionId = ZeroExportTemplateService.uploadTemplate(
        'Merge_Body_Test',
        'merge_body_test.html',
        JSON.serialize(templateJson),
        'text/html',
        'Merge body test',
        'TEST'
      );

      Test.startTest();
      String merged = ZeroExportTemplateService.getMergedTemplateBodyForVersion(
        versionId
      );
      String notFound = ZeroExportTemplateService.getMergedTemplateBodyForVersion(
        '0HO000000000001AAA'
      );
      Test.stopTest();

      System.assertNotEquals(
        null,
        merged,
        'Should return merged body for a valid version.'
      );
      Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
        merged
      );
      System.assert(
        body.containsKey('nodes'),
        'Merged body should have a nodes array.'
      );
      System.assert(
        merged.contains('{{Account.Name}}'),
        'Merged body must contain the real token text, not a contentRef key.'
      );

      System.assertEquals(
        null,
        notFound,
        'Non-existent version Id should return null.'
      );
    }
  }

  @IsTest
  static void testListTemplatesAndInvalidateCache() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new List<Template__c>{
        new Template__c(
          Label__c = 'Alpha',
          TemplateKey__c = 'Alpha_Tmpl',
          IsActive__c = true
        ),
        new Template__c(
          Label__c = 'Beta',
          TemplateKey__c = 'Beta_Tmpl',
          IsActive__c = false
        )
      };

      Test.startTest();
      List<ZeroExportTemplateService.TemplateSummary> summaries = ZeroExportTemplateService.listTemplates();
      ZeroExportTemplateService.invalidateTemplateCache('Alpha_Tmpl');
      ZeroExportTemplateService.invalidateAllTemplateCache();
      Test.stopTest();

      System.assert(summaries.size() >= 2, 'Expected at least 2 summaries.');
      ZeroExportTemplateService.TemplateSummary alpha = null;
      for (ZeroExportTemplateService.TemplateSummary s : summaries) {
        if (s.templateKey == 'Alpha_Tmpl') {
          alpha = s;
          break;
        }
      }
      System.assertNotEquals(null, alpha, 'Alpha_Tmpl summary expected.');
      System.assertEquals(
        null,
        alpha.versionId,
        'No active version, so versionId should be null.'
      );
      System.assertEquals(
        false,
        alpha.hasActiveContent,
        'No content uploaded yet.'
      );
    }
  }

  @IsTest
  static void testSaveTemplate_saveAndActivateSwitchesActiveOnly() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'Activate Mode Template',
        TemplateKey__c = 'Activate_Mode_Template',
        TemplateType__c = 'Account'
      );

      Map<String, Object> baseJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'paragraph',
            'value' => 'Original Active Content',
            'style' => new Map<String, Object>()
          }
        }
      };

      Id originalVersionId = ZeroExportTemplateService.uploadTemplate(
        'Activate_Mode_Template',
        'activate_mode_template_base.html',
        JSON.serialize(baseJson),
        'text/html',
        'original description',
        'TEST'
      );

      TemplateVersion__c originalBefore = [
        SELECT
          Id,
          IsActive__c,
          TemplateStructure__c,
          Description__c,
          ContentDocumentId__c
        FROM TemplateVersion__c
        WHERE Id = :originalVersionId
        LIMIT 1
      ];

      Map<String, Object> savePayload = buildSaveTemplatePayload(
        'Activated New Version',
        new List<String>{ 'Name', 'Industry' }
      );

      Test.startTest();
      Id newVersionId = ZeroExportTemplateService.saveTemplate(
        'Activate_Mode_Template',
        'Activate Mode Template',
        'Account',
        'Invoice',
        'activated description',
        'Single',
        JSON.serialize(savePayload),
        'LWC|CLONE_NEW_VERSION|ACTIVATE',
        null
      );
      Test.stopTest();

      TemplateVersion__c originalAfter = [
        SELECT
          Id,
          IsActive__c,
          TemplateStructure__c,
          Description__c,
          ContentDocumentId__c
        FROM TemplateVersion__c
        WHERE Id = :originalVersionId
        LIMIT 1
      ];
      TemplateVersion__c newVersion = [
        SELECT Id, IsActive__c, Description__c, EnvironmentTag__c
        FROM TemplateVersion__c
        WHERE Id = :newVersionId
        LIMIT 1
      ];

      Integer activeCount = [
        SELECT COUNT()
        FROM TemplateVersion__c
        WHERE
          Template__r.TemplateKey__c = 'Activate_Mode_Template'
          AND IsActive__c = TRUE
      ];

      System.assertEquals(false, originalAfter.IsActive__c);
      System.assertEquals(true, newVersion.IsActive__c);
      System.assertEquals(
        1,
        activeCount,
        'Exactly one version should be active after handoff.'
      );
      System.assertEquals(
        originalBefore.TemplateStructure__c,
        originalAfter.TemplateStructure__c,
        'Original active structure must not be modified while deactivating.'
      );
      System.assertEquals(
        originalBefore.Description__c,
        originalAfter.Description__c,
        'Original active description must remain unchanged.'
      );
      System.assertEquals(
        originalBefore.ContentDocumentId__c,
        originalAfter.ContentDocumentId__c,
        'Original active content document must remain unchanged.'
      );
      System.assertEquals('LWC', newVersion.EnvironmentTag__c);
    }
  }

  @IsTest
  static void testSaveTemplate_updateInactiveVersionThenActivate() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'Update Inactive Template',
        TemplateKey__c = 'Update_Inactive_Template',
        TemplateType__c = 'Account'
      );

      Map<String, Object> baseJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'paragraph',
            'value' => 'Seed Active',
            'style' => new Map<String, Object>()
          }
        }
      };

      Id activeVersionId = ZeroExportTemplateService.uploadTemplate(
        'Update_Inactive_Template',
        'update_inactive_seed.html',
        JSON.serialize(baseJson),
        'text/html',
        'seed active',
        'TEST'
      );

      Map<String, Object> inactivePayload = buildSaveTemplatePayload(
        'Inactive Draft',
        new List<String>{ 'Name' }
      );

      Id inactiveVersionId = ZeroExportTemplateService.saveTemplate(
        'Update_Inactive_Template',
        'Update Inactive Template',
        'Account',
        'Invoice',
        'inactive draft',
        'Single',
        JSON.serialize(inactivePayload),
        'LWC|CLONE_NEW_VERSION',
        null
      );

      Map<String, Object> editedInactivePayload = buildSaveTemplatePayload(
        'Edited Inactive Draft',
        new List<String>{ 'Name', 'Phone', 'Website' }
      );

      Test.startTest();
      Id returnedVersionId = ZeroExportTemplateService.saveTemplate(
        'Update_Inactive_Template',
        'Update Inactive Template',
        'Account',
        'Invoice',
        'activate edited inactive',
        'Single',
        JSON.serialize(editedInactivePayload),
        'LWC|UPDATE_CURRENT|ACTIVATE',
        inactiveVersionId
      );
      Test.stopTest();

      TemplateVersion__c activeVersionAfter = [
        SELECT Id, IsActive__c
        FROM TemplateVersion__c
        WHERE Id = :activeVersionId
        LIMIT 1
      ];
      TemplateVersion__c updatedInactiveAfter = [
        SELECT Id, IsActive__c, Description__c
        FROM TemplateVersion__c
        WHERE Id = :inactiveVersionId
        LIMIT 1
      ];

      Integer activeCount = [
        SELECT COUNT()
        FROM TemplateVersion__c
        WHERE
          Template__r.TemplateKey__c = 'Update_Inactive_Template'
          AND IsActive__c = TRUE
      ];

      System.assertEquals(inactiveVersionId, returnedVersionId);
      System.assertEquals(false, activeVersionAfter.IsActive__c);
      System.assertEquals(true, updatedInactiveAfter.IsActive__c);
      System.assertEquals(
        'activate edited inactive',
        updatedInactiveAfter.Description__c
      );
      System.assertEquals(
        1,
        activeCount,
        'Only updated inactive version should become active.'
      );
    }
  }

  @IsTest
  static void testSaveTemplate_cloneModeCreatesInactiveVersion() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'Clone Mode Template',
        TemplateKey__c = 'Clone_Mode_Template',
        TemplateType__c = 'Account'
      );

      Map<String, Object> baseJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'heading',
            'value' => 'Clone Base',
            'level' => 'H1',
            'style' => new Map<String, Object>()
          }
        }
      };

      Id originalVersionId = ZeroExportTemplateService.uploadTemplate(
        'Clone_Mode_Template',
        'clone_mode_template_base.html',
        JSON.serialize(baseJson),
        'text/html',
        'clone base description',
        'TEST'
      );

      Map<String, Object> savePayload = buildSaveTemplatePayload(
        'Clone Mode New Version',
        new List<String>{ 'Name', 'Owner.Name', 'Phone' }
      );

      Test.startTest();
      Id newVersionId = ZeroExportTemplateService.saveTemplate(
        'Clone_Mode_Template',
        'Clone Mode Template',
        'Account',
        'Invoice',
        'clone version description',
        'Single',
        JSON.serialize(savePayload),
        'LWC|CLONE_NEW_VERSION',
        null
      );
      Test.stopTest();

      TemplateVersion__c originalVersion = [
        SELECT Id, IsActive__c
        FROM TemplateVersion__c
        WHERE Id = :originalVersionId
        LIMIT 1
      ];
      TemplateVersion__c newVersion = [
        SELECT Id, IsActive__c, EnvironmentTag__c
        FROM TemplateVersion__c
        WHERE Id = :newVersionId
        LIMIT 1
      ];

      System.assertEquals(true, originalVersion.IsActive__c);
      System.assertEquals(false, newVersion.IsActive__c);
      System.assertEquals('LWC', newVersion.EnvironmentTag__c);
    }
  }

  @IsTest
  static void testSaveTemplate_firstCreateStaysInactive() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Map<String, Object> savePayload = buildSaveTemplatePayload(
        'Fresh Template First Save',
        new List<String>{ 'Name', 'Phone' }
      );

      Test.startTest();
      Id newVersionId = ZeroExportTemplateService.saveTemplate(
        'First_Create_Inactive_Template',
        'First Create Inactive Template',
        'Account',
        'Invoice',
        'first create should be inactive',
        'Single',
        JSON.serialize(savePayload),
        'LWC|CLONE_NEW_VERSION',
        null
      );
      Test.stopTest();

      TemplateVersion__c newVersion = [
        SELECT Id, IsActive__c, EnvironmentTag__c
        FROM TemplateVersion__c
        WHERE Id = :newVersionId
        LIMIT 1
      ];

      Integer activeCount = [
        SELECT COUNT()
        FROM TemplateVersion__c
        WHERE
          Template__r.TemplateKey__c = 'First_Create_Inactive_Template'
          AND IsActive__c = TRUE
      ];

      System.assertEquals(false, newVersion.IsActive__c);
      System.assertEquals('LWC', newVersion.EnvironmentTag__c);
      System.assertEquals(
        0,
        activeCount,
        'No active version should exist after first save.'
      );
    }
  }

  @IsTest
  static void testDeleteVersion_deletesInactiveVersion() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'Delete Version Template',
        TemplateKey__c = 'Delete_Version_Template',
        TemplateType__c = 'Account'
      );

      Id activeVersionId = ZeroExportTemplateService.uploadTemplate(
        'Delete_Version_Template',
        'delete_version_seed.html',
        JSON.serialize(
          buildSaveTemplatePayload('Active Seed', new List<String>{ 'Name' })
        ),
        'text/html',
        'seed active version',
        'TEST'
      );

      Id inactiveVersionId = ZeroExportTemplateService.saveTemplate(
        'Delete_Version_Template',
        'Delete Version Template',
        'Account',
        'Invoice',
        'inactive draft',
        'Single',
        JSON.serialize(
          buildSaveTemplatePayload(
            'Inactive Draft',
            new List<String>{ 'Name', 'Phone' }
          )
        ),
        'LWC|CLONE_NEW_VERSION',
        null
      );

      Test.startTest();
      ZeroExportTemplateService.deleteVersion(inactiveVersionId);
      Test.stopTest();

      Integer deletedCount = [
        SELECT COUNT()
        FROM TemplateVersion__c
        WHERE Id = :inactiveVersionId
      ];

      Integer activeCount = [
        SELECT COUNT()
        FROM TemplateVersion__c
        WHERE Id = :activeVersionId AND IsActive__c = TRUE
      ];

      System.assertEquals(
        0,
        deletedCount,
        'Inactive version should be deleted.'
      );
      System.assertEquals(
        1,
        activeCount,
        'Deleting an inactive version must not affect the active version.'
      );
    }
  }

  @IsTest
  static void testDeleteVersion_rejectsActiveVersion() {
    User adminUser = makeAdminUser();
    Boolean didThrow = false;
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'Delete Active Guard Template',
        TemplateKey__c = 'Delete_Active_Guard_Template',
        TemplateType__c = 'Account'
      );

      Id activeVersionId = ZeroExportTemplateService.uploadTemplate(
        'Delete_Active_Guard_Template',
        'delete_active_guard.html',
        JSON.serialize(
          buildSaveTemplatePayload('Active Only', new List<String>{ 'Name' })
        ),
        'text/html',
        'active version',
        'TEST'
      );

      Test.startTest();
      try {
        ZeroExportTemplateService.deleteVersion(activeVersionId);
      } catch (AuraHandledException ex) {
        didThrow = true;
      }
      Test.stopTest();
    }

    System.assertEquals(
      true,
      didThrow,
      'Active version delete must be rejected.'
    );
  }

  @IsTest
  static void testExtractContentFromNodes_precomputesCssForStyleNodes() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      insert new Template__c(
        Label__c = 'CSS Precompute Template',
        TemplateKey__c = 'CSS_Precompute_Template'
      );

      Map<String, Object> templateJson = new Map<String, Object>{
        'nodes' => new List<Object>{
          new Map<String, Object>{
            'type' => 'section',
            'children' => new List<Object>{
              new Map<String, Object>{
                'type' => 'paragraph',
                'value' => 'Bold text',
                'style' => new Map<String, Object>{
                  'font-size' => '18px',
                  'bold' => true,
                  'italic' => true
                }
              },
              new Map<String, Object>{
                'type' => 'paragraph',
                'value' => 'No style'
              },
              new Map<String, Object>{
                'type' => 'paragraph',
                'value' => 'Spacing only',
                'style' => new Map<String, Object>{
                  'spacing' => new Map<String, Object>{ 'marginTop' => '10px' }
                }
              }
            }
          }
        }
      };

      Test.startTest();
      Id versionId = ZeroExportTemplateService.uploadTemplate(
        'CSS_Precompute_Template',
        'css_precompute.html',
        JSON.serialize(templateJson),
        'text/html',
        'css precompute test',
        'TEST'
      );
      Test.stopTest();

      TemplateVersion__c version = [
        SELECT TemplateStructure__c
        FROM TemplateVersion__c
        WHERE Id = :versionId
        LIMIT 1
      ];

      Map<String, Object> structure = (Map<String, Object>) JSON.deserializeUntyped(
        version.TemplateStructure__c
      );
      List<Object> topNodes = (List<Object>) structure.get('nodes');
      Map<String, Object> section = (Map<String, Object>) topNodes[0];
      List<Object> children = (List<Object>) section.get('children');

      Map<String, Object> boldNode = (Map<String, Object>) children[0];
      Map<String, Object> noStyleNode = (Map<String, Object>) children[1];
      Map<String, Object> spacingNode = (Map<String, Object>) children[2];

      // Bold/italic flags must be converted to CSS; font-size passes through
      String css = (String) boldNode.get('_css');
      System.assertNotEquals(
        null,
        css,
        'Styled node must have _css pre-computed'
      );
      System.assert(
        css.contains('font-size:18px'),
        'font-size must be in _css: ' + css
      );
      System.assert(
        css.contains('font-weight:bold'),
        'bold flag must become font-weight:bold: ' + css
      );
      System.assert(
        css.contains('font-style:italic'),
        'italic flag must become font-style:italic: ' + css
      );

      // Nodes without style must not get _css
      System.assertEquals(
        null,
        noStyleNode.get('_css'),
        'Node without style must not have _css'
      );

      // Nodes with only spacing must not get _css (spacing requires parseSpacing())
      System.assertEquals(
        null,
        spacingNode.get('_css'),
        'Node with only spacing must not have _css'
      );
    }
  }

  private static Map<String, Object> buildSaveTemplatePayload(
    String heading,
    List<String> primaryFieldPaths
  ) {
    List<Object> primaryFields = new List<Object>();
    for (String path : primaryFieldPaths) {
      primaryFields.add(
        new Map<String, Object>{ 'path' => path, 'alias' => path }
      );
    }

    return new Map<String, Object>{
      'nodes' => new List<Object>{
        new Map<String, Object>{
          'type' => 'section',
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'heading',
              'value' => heading,
              'level' => 'H2',
              'style' => new Map<String, Object>()
            }
          }
        }
      },
      'dataSource' => new Map<String, Object>{
        'primaryObject' => 'Account',
        'primaryFields' => primaryFields,
        'relatedSources' => new List<Object>()
      }
    };
  }
}