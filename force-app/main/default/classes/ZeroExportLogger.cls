public with sharing class ZeroExportLogger {
  private static final Integer MAX_BUFFER = 500;

  private static List<Entry> buffer = new List<Entry>();
  private static Boolean cachedEnabled = null;

  private class Entry {
    String level;
    String message;
    String context;
    Id templateId;
    Id recordId;
    Integer sequence;
  }

  public static Boolean isEnabled() {
    if (cachedEnabled == null) {
      cachedEnabled = ZeroExportRuntimeStateService.isDebugEnabled();
    }
    return cachedEnabled;
  }

  public static void debug(String message, String context) {
    log('DEBUG', message, context, null, null);
  }

  public static void info(String message, String context) {
    log('INFO', message, context, null, null);
  }

  public static void warn(String message, String context) {
    log('WARN', message, context, null, null);
  }

  public static void error(String message, String context) {
    log('ERROR', message, context, null, null);
  }

  public static void debug(
    String message,
    String context,
    Id templateId,
    Id recordId
  ) {
    log('DEBUG', message, context, templateId, recordId);
  }

  public static void info(
    String message,
    String context,
    Id templateId,
    Id recordId
  ) {
    log('INFO', message, context, templateId, recordId);
  }

  public static void warn(
    String message,
    String context,
    Id templateId,
    Id recordId
  ) {
    log('WARN', message, context, templateId, recordId);
  }

  public static void error(
    String message,
    String context,
    Id templateId,
    Id recordId
  ) {
    log('ERROR', message, context, templateId, recordId);
  }

  private static void log(
    String level,
    String message,
    String context,
    Id templateId,
    Id recordId
  ) {
    if (!isEnabled() || buffer.size() >= MAX_BUFFER) {
      return;
    }
    Entry e = new Entry();
    e.level = level;
    e.message = message;
    e.context = context;
    e.templateId = templateId;
    e.recordId = recordId;
    e.sequence = buffer.size();
    buffer.add(e);
  }

  // Bulk-inserts all buffered entries as ZeroExportDebugLog__c records, then clears the buffer.
  // Uses Database.insert with allOrNone=false so a logging failure never breaks the calling transaction.
  public static void flush(String correlationId) {
    if (buffer.isEmpty()) {
      return;
    }
    List<ZeroExportDebugLog__c> records = new List<ZeroExportDebugLog__c>();
    for (Entry e : buffer) {
      records.add(
        new ZeroExportDebugLog__c(
          Level__c = e.level,
          Message__c = e.message,
          Context__c = e.context,
          CorrelationId__c = correlationId,
          TemplateId__c = e.templateId != null
            ? String.valueOf(e.templateId)
            : null,
          RecordId__c = e.recordId != null ? String.valueOf(e.recordId) : null,
          Sequence__c = e.sequence
        )
      );
    }
    Database.insert(records, false);
    buffer.clear();
  }

  public static void reset() {
    buffer.clear();
  }

  public static String generateCorrelationId() {
    return EncodingUtil.convertToHex(Crypto.generateAesKey(128))
      .substring(0, 32);
  }
}