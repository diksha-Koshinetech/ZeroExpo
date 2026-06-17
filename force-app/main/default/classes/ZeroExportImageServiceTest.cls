@IsTest
private class ZeroExportImageServiceTest {
  // ── Shared test helpers ───────────────────────────────────────────────────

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

  private static Template__c makeTemplate(String key) {
    Template__c t = new Template__c(
      Label__c = key,
      TemplateKey__c = key,
      IsActive__c = true
    );
    insert t;
    return t;
  }

  private static TemplateVersion__c makeVersion(Id templateId) {
    TemplateVersion__c v = new TemplateVersion__c(
      Template__c = templateId,
      IsActive__c = false
    );
    insert v;
    return v;
  }

  // Small deterministic payload — well under 2 MB
  private static String smallBase64() {
    return EncodingUtil.base64Encode(Blob.valueOf('fake-image-bytes'));
  }

  // ── uploadImage guards ────────────────────────────────────────────────────

  @IsTest
  static void uploadImage_nullTemplateId_throws() {
    Boolean threw = false;
    try {
      ZeroExportImageService.uploadImage(
        null,
        'label',
        smallBase64(),
        'img.png',
        'image/png'
      );
    } catch (AuraHandledException e) {
      threw = true;
    }
    System.assertEquals(
      true,
      threw,
      'Null templateId must throw AuraHandledException.'
    );
  }

  @IsTest
  static void uploadImage_blankBase64_throws() {
    Template__c t = makeTemplate('Blank_B64_Test');
    Boolean threw = false;
    try {
      ZeroExportImageService.uploadImage(
        t.Id,
        'label',
        '',
        'img.png',
        'image/png'
      );
    } catch (AuraHandledException e) {
      threw = true;
    }
    System.assertEquals(
      true,
      threw,
      'Blank base64Data must throw AuraHandledException.'
    );
  }

  @IsTest
  static void uploadImage_oversizedBase64_throws() {
    Template__c t = makeTemplate('Oversize_Test');
    // Build a string longer than the 2,700,000 char limit without allocating a real blob
    String oversized = 'A'.repeat(2700001);
    Boolean threw = false;
    try {
      ZeroExportImageService.uploadImage(
        t.Id,
        'label',
        oversized,
        'big.png',
        'image/png'
      );
    } catch (AuraHandledException e) {
      threw = true;
      System.assert(
        e.getMessage().contains('2 MB'),
        'Error should mention the 2 MB limit.'
      );
    }
    System.assertEquals(
      true,
      threw,
      'Oversized base64 must throw AuraHandledException.'
    );
  }

  // ── uploadImage happy path ────────────────────────────────────────────────

  @IsTest
  static void uploadImage_happyPath_createsFilesAndReturnsUrl() {
    Template__c t = makeTemplate('Happy_Upload_Test');

    Test.startTest();
    ZeroExportImageService.UploadResult result = ZeroExportImageService.uploadImage(
      t.Id,
      'My Logo',
      smallBase64(),
      'logo.png',
      'image/png'
    );
    Test.stopTest();

    System.assertNotEquals(null, result, 'Result must not be null.');
    System.assertNotEquals(
      null,
      result.contentDocumentId,
      'contentDocumentId must be set.'
    );
    System.assertEquals(
      false,
      result.isDuplicate,
      'First upload must not be a duplicate.'
    );
    System.assert(
      result.imageUrl.startsWith('/sfc/servlet.shepherd/document/download/'),
      'imageUrl must use the expected Salesforce file path.'
    );

    // Verify ContentDocumentLink was created for the template
    Integer cdlCount = [
      SELECT COUNT()
      FROM ContentDocumentLink
      WHERE
        LinkedEntityId = :t.Id
        AND ContentDocumentId = :result.contentDocumentId
    ];
    System.assertEquals(
      1,
      cdlCount,
      'ContentDocumentLink must exist for the template.'
    );
  }

  // ── uploadImage duplicate detection ──────────────────────────────────────

  @IsTest
  static void uploadImage_sameContent_isDuplicate() {
    Template__c t = makeTemplate('Dup_Detection_Test');

    // First upload
    ZeroExportImageService.UploadResult first = ZeroExportImageService.uploadImage(
      t.Id,
      'Logo',
      smallBase64(),
      'logo.png',
      'image/png'
    );

    Test.startTest();
    // Second upload with identical bytes
    ZeroExportImageService.UploadResult second = ZeroExportImageService.uploadImage(
      t.Id,
      'Logo Copy',
      smallBase64(),
      'logo.png',
      'image/png'
    );
    Test.stopTest();

    System.assertEquals(
      true,
      second.isDuplicate,
      'Same content must be flagged as duplicate.'
    );
    System.assertEquals(
      first.contentDocumentId,
      second.contentDocumentId,
      'Duplicate must return the original ContentDocumentId.'
    );
  }

  // ── saveTemplateImages ────────────────────────────────────────────────────

  @IsTest
  static void saveTemplateImages_nullVersionId_noOp() {
    // Should return without throwing or performing DML
    Test.startTest();
    ZeroExportImageService.saveTemplateImages(null, '[]');
    Test.stopTest();
    // No exception = pass
  }

  @IsTest
  static void saveTemplateImages_malformedJson_throws() {
    User adminUser = makeAdminUser();
    Boolean threw = false;
    System.runAs(adminUser) {
      Template__c t = makeTemplate('Bad_JSON_Test');
      TemplateVersion__c v = makeVersion(t.Id);
      try {
        ZeroExportImageService.saveTemplateImages(v.Id, '{not valid json');
      } catch (AuraHandledException e) {
        threw = true;
        System.assert(
          e.getMessage().contains('Invalid placements data'),
          'Error must describe the JSON failure.'
        );
      }
    }
    System.assertEquals(
      true,
      threw,
      'Malformed JSON must throw AuraHandledException.'
    );
  }

  @IsTest
  static void saveTemplateImages_insertsNewPlacements() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c t = makeTemplate('Insert_Placements_Test');
      TemplateVersion__c v = makeVersion(t.Id);

      String placementsJson = JSON.serialize(
        new List<Object>{
          new Map<String, Object>{
            'contentDocumentId' => 'fakeDocId001',
            'placementId' => 'node_img_1',
            'label' => 'Header Logo'
          },
          new Map<String, Object>{
            'contentDocumentId' => 'fakeDocId002',
            'placementId' => 'node_img_2',
            'label' => 'Footer Logo'
          }
        }
      );

      Test.startTest();
      ZeroExportImageService.saveTemplateImages(v.Id, placementsJson);
      Test.stopTest();

      List<TemplateImage__c> imgs = [
        SELECT PlacementId__c, ContentDocumentId__c, Label__c, ImageUrl__c
        FROM TemplateImage__c
        WHERE TemplateVersion__c = :v.Id
        ORDER BY PlacementId__c
      ];
      System.assertEquals(
        2,
        imgs.size(),
        'Two TemplateImage__c records must be created.'
      );
      System.assertEquals('node_img_1', imgs[0].PlacementId__c);
      System.assertEquals('fakeDocId001', imgs[0].ContentDocumentId__c);
      System.assertEquals('Header Logo', imgs[0].Label__c);
      System.assert(
        imgs[0].ImageUrl__c.contains('fakeDocId001'),
        'ImageUrl__c must embed the ContentDocumentId.'
      );
    }
  }

  @IsTest
  static void saveTemplateImages_updatesChangedPlacement() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c t = makeTemplate('Update_Placement_Test');
      TemplateVersion__c v = makeVersion(t.Id);

      // Seed an existing TemplateImage__c
      insert new TemplateImage__c(
        TemplateVersion__c = v.Id,
        PlacementId__c = 'node_img_1',
        ContentDocumentId__c = 'originalDocId',
        Label__c = 'Old Label',
        ImageUrl__c = '/sfc/servlet.shepherd/document/download/originalDocId'
      );

      String placementsJson = JSON.serialize(
        new List<Object>{
          new Map<String, Object>{
            'contentDocumentId' => 'newDocId999',
            'placementId' => 'node_img_1',
            'label' => 'New Label'
          }
        }
      );

      Test.startTest();
      ZeroExportImageService.saveTemplateImages(v.Id, placementsJson);
      Test.stopTest();

      TemplateImage__c updated = [
        SELECT ContentDocumentId__c, Label__c, ImageUrl__c
        FROM TemplateImage__c
        WHERE TemplateVersion__c = :v.Id AND PlacementId__c = 'node_img_1'
        LIMIT 1
      ];
      System.assertEquals(
        'newDocId999',
        updated.ContentDocumentId__c,
        'ContentDocumentId must be updated.'
      );
      System.assertEquals(
        'New Label',
        updated.Label__c,
        'Label must be updated.'
      );
      System.assert(
        updated.ImageUrl__c.contains('newDocId999'),
        'ImageUrl must reflect new doc.'
      );
    }
  }

  @IsTest
  static void saveTemplateImages_deletesRemovedPlacements() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c t = makeTemplate('Delete_Placement_Test');
      TemplateVersion__c v = makeVersion(t.Id);

      // Seed two placements
      insert new List<TemplateImage__c>{
        new TemplateImage__c(
          TemplateVersion__c = v.Id,
          PlacementId__c = 'node_img_keep',
          ContentDocumentId__c = 'docKeep',
          Label__c = 'Keep'
        ),
        new TemplateImage__c(
          TemplateVersion__c = v.Id,
          PlacementId__c = 'node_img_remove',
          ContentDocumentId__c = 'docRemove',
          Label__c = 'Remove'
        )
      };

      // Re-save with only the "keep" placement
      String placementsJson = JSON.serialize(
        new List<Object>{
          new Map<String, Object>{
            'contentDocumentId' => 'docKeep',
            'placementId' => 'node_img_keep',
            'label' => 'Keep'
          }
        }
      );

      Test.startTest();
      ZeroExportImageService.saveTemplateImages(v.Id, placementsJson);
      Test.stopTest();

      List<TemplateImage__c> remaining = [
        SELECT PlacementId__c
        FROM TemplateImage__c
        WHERE TemplateVersion__c = :v.Id
      ];
      System.assertEquals(
        1,
        remaining.size(),
        'Only the kept placement must survive.'
      );
      System.assertEquals('node_img_keep', remaining[0].PlacementId__c);
    }
  }

  @IsTest
  static void saveTemplateImages_emptyList_deletesAll() {
    User adminUser = makeAdminUser();
    System.runAs(adminUser) {
      Template__c t = makeTemplate('Empty_List_Delete_Test');
      TemplateVersion__c v = makeVersion(t.Id);

      insert new TemplateImage__c(
        TemplateVersion__c = v.Id,
        PlacementId__c = 'node_img_1',
        ContentDocumentId__c = 'doc1',
        Label__c = 'Stale'
      );

      Test.startTest();
      ZeroExportImageService.saveTemplateImages(v.Id, '[]');
      Test.stopTest();

      Integer remaining = [
        SELECT COUNT()
        FROM TemplateImage__c
        WHERE TemplateVersion__c = :v.Id
      ];
      System.assertEquals(
        0,
        remaining,
        'Empty placements list must delete all existing records.'
      );
    }
  }
}