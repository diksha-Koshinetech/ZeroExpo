trigger TemplateVersionTrigger on TemplateVersion__c(
  before insert,
  before update,
  before delete,
  after insert,
  after update,
  after delete
) {
  if (Trigger.isBefore) {
    if (Trigger.isInsert) {
      ZeroExportTemplateVersionTriggerHandler.handleBeforeInsert(Trigger.new);
    } else if (Trigger.isUpdate) {
      ZeroExportTemplateVersionTriggerHandler.handleBeforeUpdate(
        Trigger.new,
        Trigger.oldMap
      );
    } else if (Trigger.isDelete) {
      ZeroExportTemplateVersionTriggerHandler.handleBeforeDelete(Trigger.old);
    }
  } else if (Trigger.isAfter) {
    if (Trigger.isUpdate) {
      ZeroExportTemplateVersionTriggerHandler.handleAfterUpdate(
        Trigger.new,
        Trigger.oldMap
      );
    } else if (Trigger.isDelete) {
      ZeroExportTemplateVersionTriggerHandler.handleAfterDelete(Trigger.old);
    } else {
      ZeroExportTemplateVersionTriggerHandler.handleAfterDml(
        Trigger.new,
        Trigger.old
      );
    }
  }
}