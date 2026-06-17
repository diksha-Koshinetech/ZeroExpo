trigger TemplateTrigger on Template__c(before insert, before update) {
  if (Trigger.isInsert) {
    ZeroExportTemplateActivationHandler.validateBeforeInsert(Trigger.new);
  } else if (Trigger.isUpdate) {
    ZeroExportTemplateActivationHandler.validateBeforeUpdate(
      Trigger.new,
      Trigger.oldMap
    );
  }
}