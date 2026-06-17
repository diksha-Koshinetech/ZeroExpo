public with sharing class ZeroExportImageService {
  private static AuraHandledException buildAuraHandledException(
    String message
  ) {
    AuraHandledException error = new AuraHandledException(message);
    error.setMessage(message);
    return error;
  }

  public class ImageRecord {
    @AuraEnabled
    public String contentDocumentId;
    @AuraEnabled
    public String label;
    @AuraEnabled
    public String imageUrl;
  }

  public class UploadResult {
    @AuraEnabled
    public String contentDocumentId;
    @AuraEnabled
    public String imageUrl;
    @AuraEnabled
    public Boolean isDuplicate;
  }

  public class ImagePlacement {
    @AuraEnabled
    public String contentDocumentId;
    @AuraEnabled
    public String placementId;
    @AuraEnabled
    public String label;
  }

  /**
   * Upload an image and attach it to the Template record (Files).
   * Deduplicates by SHA-256 hash. Does NOT create TemplateImage__c.
   * TemplateImage__c records are created only at Template Version save time.
   */
  @AuraEnabled
  public static UploadResult uploadImage(
    Id templateId,
    String label,
    String base64Data,
    String fileName,
    String contentType
  ) {
    if (templateId == null) {
      throw buildAuraHandledException('templateId is required');
    }
    if (String.isBlank(base64Data) || String.isBlank(fileName)) {
      throw buildAuraHandledException('base64Data and fileName are required');
    }
    // ~2 MB ceiling: base64 overhead is 4/3, so 2 MB decoded ≈ 2,700,000 base64 chars
    if (base64Data.length() > 2700000) {
      throw buildAuraHandledException('Image exceeds the 2 MB upload limit.');
    }

    Blob fileBlob = EncodingUtil.base64Decode(base64Data);
    String hash = computeHash(fileBlob);
    String existingDocId = findExistingDocument(hash, templateId);

    String contentDocumentId;
    Boolean isDuplicate = false;

    if (existingDocId != null) {
      contentDocumentId = existingDocId;
      isDuplicate = true;
    } else {
      String rawLabel = String.isBlank(label) ? fileName : label;
      String safeLabel = rawLabel.replaceAll('[^a-zA-Z0-9_]', '_');
      String rawTitle = 'ZeroExport_Image_' + templateId + '_' + safeLabel;
      String docTitle = rawTitle.length() > 255
        ? rawTitle.substring(0, 255)
        : rawTitle;

      ContentVersion cv = new ContentVersion();
      cv.Title = docTitle;
      cv.PathOnClient = fileName;
      cv.VersionData = fileBlob;
      cv.IsMajorVersion = true;
      cv.ImageHash__c = hash;
      insert as user cv;

      cv = [
        SELECT ContentDocumentId
        FROM ContentVersion
        WHERE Id = :cv.Id
        WITH USER_MODE
        LIMIT 1
      ];
      contentDocumentId = cv.ContentDocumentId;

      ContentDocumentLink cdl = new ContentDocumentLink();
      cdl.ContentDocumentId = contentDocumentId;
      cdl.LinkedEntityId = templateId;
      cdl.ShareType = 'V';
      cdl.Visibility = 'AllUsers';
      insert as user cdl;
    }

    UploadResult result = new UploadResult();
    result.contentDocumentId = contentDocumentId;
    result.imageUrl = buildImageUrl(contentDocumentId);
    result.isDuplicate = isDuplicate;
    return result;
  }

  /**
   * Returns all images attached to the Template (via ContentDocumentLink).
   * Used to populate the "Select Existing Image" dropdown immediately after upload.
   */
  @AuraEnabled
  public static List<ImageRecord> getImagesForTemplate(Id templateId) {
    if (templateId == null)
      return new List<ImageRecord>();

    List<ImageRecord> records = new List<ImageRecord>();
    String prefix = 'ZeroExport_Image_' + templateId + '_';

    for (ContentDocumentLink cdl : [
      SELECT ContentDocumentId, ContentDocument.Title
      FROM ContentDocumentLink
      WHERE
        LinkedEntityId = :templateId
        AND ContentDocument.Title LIKE 'ZeroExport_Image_%'
      WITH USER_MODE
      ORDER BY ContentDocument.CreatedDate DESC
      LIMIT 200
    ]) {
      ImageRecord rec = new ImageRecord();
      rec.contentDocumentId = cdl.ContentDocumentId;
      String title = cdl.ContentDocument.Title;
      rec.label = title.startsWith(prefix)
        ? title.substring(prefix.length())
        : title;
      rec.imageUrl = buildImageUrl(cdl.ContentDocumentId);
      records.add(rec);
    }
    return records;
  }

  /**
   * Called when the user saves the Template Version.
   * Smart-syncs TemplateImage__c records:
   *   - Insert records for new placements
   *   - Update records where the image changed for an existing placement
   *   - Delete records for placements no longer present in the document
   * placements is a JSON array: [{contentDocumentId, placementId, label}, ...]
   */
  @AuraEnabled
  public static void saveTemplateImages(Id versionId, String placementsJson) {
    if (versionId == null)
      return;

    // Load existing records keyed by placementId
    Map<String, TemplateImage__c> existingByPlacement = new Map<String, TemplateImage__c>();
    for (TemplateImage__c img : [
      SELECT Id, PlacementId__c, ContentDocumentId__c, Label__c, ImageUrl__c
      FROM TemplateImage__c
      WHERE TemplateVersion__c = :versionId
      WITH USER_MODE
    ]) {
      existingByPlacement.put(img.PlacementId__c, img);
    }

    List<Object> rawList;
    if (String.isBlank(placementsJson)) {
      rawList = new List<Object>();
    } else {
      try {
        rawList = (List<Object>) JSON.deserializeUntyped(placementsJson);
      } catch (System.JSONException e) {
        throw buildAuraHandledException(
          'Invalid placements data: ' + e.getMessage()
        );
      }
    }

    Set<String> incomingPlacementIds = new Set<String>();
    List<TemplateImage__c> toInsert = new List<TemplateImage__c>();
    List<TemplateImage__c> toUpdate = new List<TemplateImage__c>();

    for (Object item : rawList) {
      Map<String, Object> m = (Map<String, Object>) item;
      String docId = (String) m.get('contentDocumentId');
      String placementId = (String) m.get('placementId');
      String label = (String) m.get('label');
      if (String.isBlank(docId) || String.isBlank(placementId))
        continue;

      incomingPlacementIds.add(placementId);

      if (existingByPlacement.containsKey(placementId)) {
        // Update only if something changed
        TemplateImage__c existing = existingByPlacement.get(placementId);
        if (
          existing.ContentDocumentId__c != docId ||
          existing.Label__c != label
        ) {
          existing.ContentDocumentId__c = docId;
          existing.Label__c = label;
          existing.ImageUrl__c = buildImageUrl(docId);
          toUpdate.add(existing);
        }
      } else {
        TemplateImage__c img = new TemplateImage__c();
        img.TemplateVersion__c = versionId;
        img.ContentDocumentId__c = docId;
        img.PlacementId__c = placementId;
        img.Label__c = label;
        img.ImageUrl__c = buildImageUrl(docId);
        toInsert.add(img);
      }
    }

    // Delete only the records whose placements were removed from the document
    List<TemplateImage__c> toDelete = new List<TemplateImage__c>();
    for (String placementId : existingByPlacement.keySet()) {
      if (!incomingPlacementIds.contains(placementId)) {
        toDelete.add(existingByPlacement.get(placementId));
      }
    }

    if (!toDelete.isEmpty())
      delete as user toDelete;
    if (!toUpdate.isEmpty())
      update as user toUpdate;
    if (!toInsert.isEmpty())
      insert as user toInsert;
  }

  // ── Private helpers ──────────────────────────────────────────────────────

  private static String computeHash(Blob data) {
    return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', data));
  }

  private static String findExistingDocument(String hash, Id templateId) {
    for (ContentDocumentLink cdl : [
      SELECT ContentDocumentId
      FROM ContentDocumentLink
      WHERE
        LinkedEntityId = :templateId
        AND ContentDocument.LatestPublishedVersion.ImageHash__c = :hash
      WITH USER_MODE
      LIMIT 1
    ]) {
      return cdl.ContentDocumentId;
    }
    return null;
  }

  private static String buildImageUrl(String contentDocumentId) {
    return '/sfc/servlet.shepherd/document/download/' + contentDocumentId;
  }
}