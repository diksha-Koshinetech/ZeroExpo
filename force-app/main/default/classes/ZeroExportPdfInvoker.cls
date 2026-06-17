global with sharing class ZeroExportPdfInvoker {
  global class InputWrapper {
    @InvocableVariable(required=true)
    global Id recordId;

    @InvocableVariable(required=true)
    global Id templateId;
  }

  global class OutputWrapper {
    @InvocableVariable
    global String fileLink;

    @InvocableVariable
    global String status;

    @InvocableVariable
    global String message;
  }

  private class PendingSave {
    public Integer outputIndex;
    public Id recordId;
    public String fileName;
    public ContentVersion contentVersion;
    public Id contentDocumentId;

    public PendingSave(
      Integer outputIndex,
      Id recordId,
      String fileName,
      ContentVersion contentVersion
    ) {
      this.outputIndex = outputIndex;
      this.recordId = recordId;
      this.fileName = fileName;
      this.contentVersion = contentVersion;
    }
  }

  @InvocableMethod(
    label='Generate ZeroExport PDF'
    description='Generates a PDF from an active template and record data, then links it to the record.'
  )
  global static List<OutputWrapper> generatePdf(List<InputWrapper> inputs) {
    if (inputs == null || inputs.isEmpty()) {
      return new List<OutputWrapper>();
    }

    String correlationId = ZeroExportLogger.generateCorrelationId();
    ZeroExportLogger.info(
      'generatePdf invoked, inputs=' + inputs.size(),
      'ZeroExportPdfInvoker'
    );

    List<OutputWrapper> outputs = initOutputs(inputs.size());
    Set<Id> templateIds = new Set<Id>();

    for (Integer i = 0; i < inputs.size(); i++) {
      InputWrapper input = inputs[i];
      if (input == null || input.recordId == null || input.templateId == null) {
        markFailed(outputs, i, 'recordId and templateId are required.');
        continue;
      }
      templateIds.add(input.templateId);
    }

    Map<Id, Id> activeVersionByTemplateId = getActiveVersionByTemplateId(
      templateIds
    );
    ZeroExportLogger.debug(
      'Active versions resolved: ' + activeVersionByTemplateId.size(),
      'ZeroExportPdfInvoker'
    );
    Set<Id> activeVersionIds = new Set<Id>(activeVersionByTemplateId.values());

    Map<Id, String> mergedTemplateByVersionId = new Map<Id, String>();
    for (Id versionId : activeVersionIds) {
      String mergedTemplate = ZeroExportTemplateService.getMergedTemplateBodyForVersion(
        versionId
      );
      if (!String.isBlank(mergedTemplate)) {
        mergedTemplateByVersionId.put(versionId, mergedTemplate);
      }
    }

    Map<Id, List<TemplateDataSource__c>> dataSourcesByVersionId = getDataSourcesByVersionId(
      activeVersionIds
    );
    Map<Id, DocIntentQueryPlanner.QueryPlan> planByVersionId = new Map<Id, DocIntentQueryPlanner.QueryPlan>();
    for (Id versionId : activeVersionIds) {
      List<TemplateDataSource__c> dataSources = dataSourcesByVersionId.get(
        versionId
      );
      if (dataSources != null && !dataSources.isEmpty()) {
        planByVersionId.put(
          versionId,
          DocIntentQueryPlanner.buildPlan(dataSources)
        );
      }
    }

    List<PendingSave> pendingSaves = new List<PendingSave>();

    for (Integer i = 0; i < inputs.size(); i++) {
      if (outputs[i].status == 'Failed') {
        continue;
      }

      InputWrapper input = inputs[i];
      Id versionId = activeVersionByTemplateId.get(input.templateId);
      if (versionId == null) {
        ZeroExportLogger.warn(
          'No active version for templateId=' + input.templateId,
          'ZeroExportPdfInvoker',
          input.templateId,
          input.recordId
        );
        markFailed(
          outputs,
          i,
          'No active template version found for templateId: ' +
          String.valueOf(input.templateId)
        );
        continue;
      }

      String mergedTemplateBody = mergedTemplateByVersionId.get(versionId);
      if (String.isBlank(mergedTemplateBody)) {
        ZeroExportLogger.warn(
          'Empty template body for templateId=' + input.templateId,
          'ZeroExportPdfInvoker',
          input.templateId,
          input.recordId
        );
        markFailed(
          outputs,
          i,
          'Template body is empty for templateId: ' +
          String.valueOf(input.templateId)
        );
        continue;
      }

      try {
        ZeroExportLogger.debug(
          'Data fetch starting, recordId=' + input.recordId,
          'ZeroExportPdfInvoker',
          input.templateId,
          input.recordId
        );
        String recordData = '{}';
        List<TemplateDataSource__c> dataSources = dataSourcesByVersionId.get(
          versionId
        );
        if (dataSources != null && !dataSources.isEmpty()) {
          DocIntentQueryPlanner.QueryPlan plan = planByVersionId.get(versionId);
          Map<String, Object> dataMap = DocIntentDataFetcher.execute(
            plan,
            String.valueOf(input.recordId),
            dataSources
          );
          recordData = JSON.serialize(dataMap);
        }
        ZeroExportLogger.debug(
          'Data fetch complete, recordId=' + input.recordId,
          'ZeroExportPdfInvoker',
          input.templateId,
          input.recordId
        );

        String mergedTemplate = DocIntentMergeController.mergeTemplate(
          mergedTemplateBody,
          recordData
        );
        ZeroExportLogger.debug(
          'Token merge complete, recordId=' + input.recordId,
          'ZeroExportPdfInvoker',
          input.templateId,
          input.recordId
        );

        Blob pdfBlob = DocIntentJsonParser.jsonToDocument(mergedTemplate)
          .toPdf();
        ZeroExportLogger.info(
          'PDF rendered, recordId=' + input.recordId,
          'ZeroExportPdfInvoker',
          input.templateId,
          input.recordId
        );
        String fileName = buildFileName(input.recordId);

        ContentVersion cv = new ContentVersion(
          Title = stripPdfExtension(fileName),
          PathOnClient = fileName,
          VersionData = pdfBlob,
          IsMajorVersion = true
        );

        pendingSaves.add(new PendingSave(i, input.recordId, fileName, cv));
      } catch (Exception ex) {
        ZeroExportLogger.error(
          'PDF generation failed, recordId=' +
            input.recordId +
            ': ' +
            ex.getMessage(),
          'ZeroExportPdfInvoker',
          input.templateId,
          input.recordId
        );
        markFailed(outputs, i, ex.getMessage());
      }
    }

    if (pendingSaves.isEmpty()) {
      ZeroExportLogger.flush(correlationId);
      return outputs;
    }

    List<ContentVersion> versionsToInsert = new List<ContentVersion>();
    for (PendingSave item : pendingSaves) {
      versionsToInsert.add(item.contentVersion);
    }

    Database.SaveResult[] cvResults = Database.insert(versionsToInsert, false);
    Set<Id> insertedVersionIds = new Set<Id>();

    for (Integer i = 0; i < cvResults.size(); i++) {
      PendingSave item = pendingSaves[i];
      if (cvResults[i].isSuccess()) {
        item.contentVersion.Id = cvResults[i].getId();
        insertedVersionIds.add(item.contentVersion.Id);
      } else {
        markFailed(
          outputs,
          item.outputIndex,
          joinErrors(cvResults[i].getErrors())
        );
      }
    }

    Map<Id, Id> contentDocumentIdByVersionId = new Map<Id, Id>();
    if (!insertedVersionIds.isEmpty()) {
      for (ContentVersion insertedVersion : [
        SELECT Id, ContentDocumentId
        FROM ContentVersion
        WHERE Id IN :insertedVersionIds
        WITH USER_MODE
      ]) {
        contentDocumentIdByVersionId.put(
          insertedVersion.Id,
          insertedVersion.ContentDocumentId
        );
      }
    }

    List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();
    List<PendingSave> linksPending = new List<PendingSave>();

    for (PendingSave item : pendingSaves) {
      if (outputs[item.outputIndex].status == 'Failed') {
        continue;
      }

      Id contentDocumentId = contentDocumentIdByVersionId.get(
        item.contentVersion.Id
      );
      if (contentDocumentId == null) {
        markFailed(
          outputs,
          item.outputIndex,
          'Failed to resolve ContentDocumentId.'
        );
        continue;
      }

      item.contentDocumentId = contentDocumentId;
      linksToInsert.add(
        new ContentDocumentLink(
          LinkedEntityId = item.recordId,
          ContentDocumentId = contentDocumentId,
          ShareType = 'V',
          Visibility = 'AllUsers'
        )
      );
      linksPending.add(item);
    }

    if (!linksToInsert.isEmpty()) {
      Database.SaveResult[] cdlResults = Database.insert(linksToInsert, false);
      for (Integer i = 0; i < cdlResults.size(); i++) {
        PendingSave item = linksPending[i];
        if (cdlResults[i].isSuccess()) {
          ZeroExportLogger.info(
            'PDF linked to record, recordId=' + item.recordId,
            'ZeroExportPdfInvoker'
          );
          markSuccess(
            outputs,
            item.outputIndex,
            buildContentDocumentViewUrl(item.contentDocumentId),
            'PDF generated and linked successfully.'
          );
        } else {
          ZeroExportLogger.error(
            'ContentDocumentLink insert failed, recordId=' +
              item.recordId +
              ': ' +
              joinErrors(cdlResults[i].getErrors()),
            'ZeroExportPdfInvoker'
          );
          markFailed(
            outputs,
            item.outputIndex,
            joinErrors(cdlResults[i].getErrors())
          );
        }
      }
    }

    ZeroExportLogger.flush(correlationId);
    return outputs;
  }

  private static Map<Id, Id> getActiveVersionByTemplateId(Set<Id> templateIds) {
    Map<Id, Id> result = new Map<Id, Id>();
    if (templateIds == null || templateIds.isEmpty()) {
      return result;
    }
    for (TemplateVersion__c version : [
      SELECT Id, Template__c
      FROM TemplateVersion__c
      WHERE Template__c IN :templateIds AND IsActive__c = TRUE
      WITH USER_MODE
      ORDER BY CreatedDate DESC
    ]) {
      if (!result.containsKey(version.Template__c)) {
        result.put(version.Template__c, version.Id);
      }
    }
    return result;
  }

  private static Map<Id, List<TemplateDataSource__c>> getDataSourcesByVersionId(
    Set<Id> versionIds
  ) {
    Map<Id, List<TemplateDataSource__c>> result = new Map<Id, List<TemplateDataSource__c>>();
    if (versionIds == null || versionIds.isEmpty()) {
      return result;
    }
    for (TemplateDataSource__c row : [
      SELECT
        Id,
        TemplateVersion__c,
        Alias__c,
        Role__c,
        RelationshipName__c,
        FilterClause__c,
        LimitClause__c,
        ExecutionOrder__c,
        PrimaryObject__c,
        Fields__c
      FROM TemplateDataSource__c
      WHERE TemplateVersion__c IN :versionIds AND IsActive__c = TRUE
      WITH USER_MODE
      ORDER BY ExecutionOrder__c ASC NULLS LAST
    ]) {
      if (!result.containsKey(row.TemplateVersion__c)) {
        result.put(row.TemplateVersion__c, new List<TemplateDataSource__c>());
      }
      result.get(row.TemplateVersion__c).add(row);
    }
    return result;
  }

  private static List<OutputWrapper> initOutputs(Integer size) {
    List<OutputWrapper> outputs = new List<OutputWrapper>();
    for (Integer i = 0; i < size; i++) {
      OutputWrapper output = new OutputWrapper();
      output.status = 'Pending';
      output.message = 'Not processed.';
      output.fileLink = null;
      outputs.add(output);
    }
    return outputs;
  }

  private static void markSuccess(
    List<OutputWrapper> outputs,
    Integer index,
    String fileLink,
    String message
  ) {
    OutputWrapper output = outputs[index];
    output.status = 'Success';
    output.message = message;
    output.fileLink = fileLink;
  }

  private static void markFailed(
    List<OutputWrapper> outputs,
    Integer index,
    String message
  ) {
    OutputWrapper output = outputs[index];
    output.status = 'Failed';
    output.message = String.isBlank(message) ? 'Operation failed.' : message;
    output.fileLink = null;
  }

  private static String joinErrors(Database.Error[] errors) {
    if (errors == null || errors.isEmpty()) {
      return 'Operation failed.';
    }
    List<String> messages = new List<String>();
    for (Database.Error err : errors) {
      messages.add(err.getMessage());
    }
    return String.join(messages, ' | ');
  }

  private static String buildFileName(Id recordId) {
    return 'Generated_PDF_' + String.valueOf(recordId) + '.pdf';
  }

  private static String stripPdfExtension(String fileName) {
    if (String.isBlank(fileName)) {
      return 'Generated_PDF';
    }
    String normalized = fileName.trim();
    Integer lastDot = normalized.lastIndexOf('.');
    if (lastDot > 0) {
      return normalized.substring(0, lastDot);
    }
    return normalized;
  }

  private static String buildContentDocumentViewUrl(Id contentDocumentId) {
    if (contentDocumentId == null) {
      return null;
    }
    String baseUrl = URL.getOrgDomainUrl().toExternalForm();
    return baseUrl +
      '/lightning/r/ContentDocument/' +
      contentDocumentId +
      '/view';
  }
}