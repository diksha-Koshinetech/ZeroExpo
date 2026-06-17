@IsTest
private class DocIntentLayoutScaleTest {
  @IsTest
  static void testSpan_MapsToPercent() {
    System.assertEquals('50.00%', DocIntentLayoutScale.span(6));
    System.assertEquals('100.00%', DocIntentLayoutScale.span(12));
  }

  @IsTest
  static void testSpan_FailsOutsideBounds() {
    try {
      DocIntentLayoutScale.span(0);
      System.assert(false, 'Expected span lower bound failure');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('between 1 and 12'));
    }

    try {
      DocIntentLayoutScale.span(99);
      System.assert(false, 'Expected span upper bound failure');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('between 1 and 12'));
    }
  }

  @IsTest
  static void testIsValidPercent() {
    System.assert(DocIntentLayoutScale.isValidPercent('40%'));
    System.assert(DocIntentLayoutScale.isValidPercent('100%'));
    System.assert(!DocIntentLayoutScale.isValidPercent('0%'));
    System.assert(!DocIntentLayoutScale.isValidPercent('120%'));
    System.assert(!DocIntentLayoutScale.isValidPercent('40px'));
    System.assert(!DocIntentLayoutScale.isValidPercent(null));
  }
}