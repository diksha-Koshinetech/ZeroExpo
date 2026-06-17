@isTest
private class ZeroExportTimeUtilTest {
  @isTest
  static void remainingReturnsHoursAndMinutes() {
    // Add extra seconds buffer so execution time does not drop us below the boundary
    DateTime future = System.now().addHours(2).addMinutes(30).addSeconds(5);
    String result = ZeroExportTimeUtil.remaining(future);
    System.assert(result.contains('2 hours'), 'Expected hours in: ' + result);
    System.assert(result.contains('minutes'), 'Expected minutes in: ' + result);
  }

  @isTest
  static void remainingReturnsSingularHour() {
    DateTime future = System.now().addHours(1).addSeconds(5);
    String result = ZeroExportTimeUtil.remaining(future);
    System.assert(result.contains('hour'), 'Expected hour in: ' + result);
  }

  @isTest
  static void remainingReturnsMinutesOnlyWhenUnderOneHour() {
    DateTime future = System.now().addMinutes(45).addSeconds(5);
    String result = ZeroExportTimeUtil.remaining(future);
    System.assert(result.contains('minutes'), 'Expected minutes in: ' + result);
    System.assert(!result.contains('hour'), 'Expected no hours in: ' + result);
  }

  @isTest
  static void remainingReturnsSingularMinute() {
    DateTime future = System.now().addMinutes(1).addSeconds(5);
    String result = ZeroExportTimeUtil.remaining(future);
    System.assert(result.contains('minute'), 'Expected minute in: ' + result);
  }

  @isTest
  static void remainingReturnsZeroMinutesForPastDateTime() {
    DateTime past = System.now().addMinutes(-5);
    String result = ZeroExportTimeUtil.remaining(past);
    System.assertEquals('0 minutes', result);
  }

  @isTest
  static void remainingReturnsFallbackWhenUnderOneMinute() {
    DateTime future = System.now().addSeconds(30);
    String result = ZeroExportTimeUtil.remaining(future);
    System.assertEquals('less than a minute', result);
  }
}