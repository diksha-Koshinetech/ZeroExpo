@isTest
private class ZeroExportLoggerTest {
  @isTest
  static void flushInsertsOneRecordPerLogEntry() {
    insert new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      DebugEnabled__c = true
    );
    String correlationId = 'TEST-FLUSH-001234567890123';

    Test.startTest();
    ZeroExportLogger.info('Step one', 'ZeroExportLoggerTest');
    ZeroExportLogger.debug('Step two', 'ZeroExportLoggerTest');
    ZeroExportLogger.warn('Step three', 'ZeroExportLoggerTest');
    ZeroExportLogger.error('Step four', 'ZeroExportLoggerTest');
    ZeroExportLogger.flush(correlationId);
    Test.stopTest();

    List<ZeroExportDebugLog__c> logs = [
      SELECT Level__c, Message__c, Sequence__c
      FROM ZeroExportDebugLog__c
      WHERE CorrelationId__c = :correlationId
      ORDER BY Sequence__c ASC
    ];
    System.assertEquals(4, logs.size(), 'Expected one record per log call');
    System.assertEquals('INFO', logs[0].Level__c);
    System.assertEquals('Step one', logs[0].Message__c);
    System.assertEquals(0, logs[0].Sequence__c);
    System.assertEquals('ERROR', logs[3].Level__c);
    System.assertEquals(3, logs[3].Sequence__c);
  }

  @isTest
  static void flushWithTemplateAndRecordIds() {
    insert new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      DebugEnabled__c = true
    );
    Template__c tmpl = new Template__c(
      Label__c = 'Debug Test Template',
      TemplateKey__c = 'debug_test_key',
      IsActive__c = false
    );
    insert tmpl;
    String correlationId = 'TEST-IDS-0001234567890123';

    Test.startTest();
    ZeroExportLogger.info('With IDs', 'ZeroExportLoggerTest', tmpl.Id, tmpl.Id);
    ZeroExportLogger.flush(correlationId);
    Test.stopTest();

    ZeroExportDebugLog__c log = [
      SELECT TemplateId__c, RecordId__c
      FROM ZeroExportDebugLog__c
      WHERE CorrelationId__c = :correlationId
      LIMIT 1
    ];
    System.assertEquals(String.valueOf(tmpl.Id), log.TemplateId__c);
    System.assertEquals(String.valueOf(tmpl.Id), log.RecordId__c);
  }

  @isTest
  static void flushOnEmptyBufferIsNoOp() {
    insert new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      DebugEnabled__c = true
    );

    Test.startTest();
    ZeroExportLogger.flush('EMPTY-CORR-000000000000000');
    Test.stopTest();

    System.assertEquals(
      0,
      [SELECT COUNT() FROM ZeroExportDebugLog__c],
      'No records should be inserted for an empty buffer'
    );
  }

  @isTest
  static void resetClearsBufferBeforeFlush() {
    insert new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      DebugEnabled__c = true
    );
    String correlationId = 'TEST-RESET-00001234567890123';

    Test.startTest();
    ZeroExportLogger.info('Will be discarded', 'ZeroExportLoggerTest');
    ZeroExportLogger.reset();
    ZeroExportLogger.flush(correlationId);
    Test.stopTest();

    System.assertEquals(
      0,
      [
        SELECT COUNT()
        FROM ZeroExportDebugLog__c
        WHERE CorrelationId__c = :correlationId
      ],
      'Reset should discard buffered entries'
    );
  }

  @isTest
  static void logIsNoOpWhenDebugDisabled() {
    insert new ZeroExportRuntimeState__c(
      Name = 'DEFAULT',
      DebugEnabled__c = false
    );
    String correlationId = 'TEST-OFF-000001234567890123';

    Test.startTest();
    ZeroExportLogger.info('Should not persist', 'ZeroExportLoggerTest');
    ZeroExportLogger.flush(correlationId);
    Test.stopTest();

    System.assertEquals(
      0,
      [SELECT COUNT() FROM ZeroExportDebugLog__c],
      'No records should be written when debug is disabled'
    );
  }

  @isTest
  static void generateCorrelationIdReturns32CharHex() {
    String id = ZeroExportLogger.generateCorrelationId();
    System.assertEquals(32, id.length(), 'Correlation ID should be 32 chars');
    System.assert(
      id.containsOnly('0123456789abcdef'),
      'Correlation ID should be lowercase hex'
    );
  }
}