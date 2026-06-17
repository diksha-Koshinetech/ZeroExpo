@IsTest
private class DocIntentFontScaleTest {
  // ===== size(n) =====

  @IsTest
  static void testSize_ReturnsStyleWithFontSize() {
    DocIntentStyle s = DocIntentFontScale.size(6);
    System.assertNotEquals(null, s, 'size() must return non-null style');
    System.assert(
      s.properties().containsKey('font-size'),
      'size() must set font-size property'
    );
  }

  @IsTest
  static void testSize_1_Returns10px() {
    DocIntentStyle s = DocIntentFontScale.size(1);
    System.assertEquals(
      '10px',
      s.properties().get('font-size'),
      'size(1) must be 10px'
    );
  }

  @IsTest
  static void testSize_2_Returns11px() {
    DocIntentStyle s = DocIntentFontScale.size(2);
    System.assertEquals(
      '11px',
      s.properties().get('font-size'),
      'size(2) must be 11px'
    );
  }

  @IsTest
  static void testSize_6_Returns16px() {
    DocIntentStyle s = DocIntentFontScale.size(6);
    System.assertEquals(
      '16px',
      s.properties().get('font-size'),
      'size(6) must be 16px'
    );
  }

  @IsTest
  static void testSize_8_Returns20px() {
    DocIntentStyle s = DocIntentFontScale.size(8);
    System.assertEquals(
      '20px',
      s.properties().get('font-size'),
      'size(8) must be 20px'
    );
  }

  @IsTest
  static void testSize_10_Returns24px() {
    DocIntentStyle s = DocIntentFontScale.size(10);
    System.assertEquals(
      '24px',
      s.properties().get('font-size'),
      'size(10) must be 24px'
    );
  }

  @IsTest
  static void testSize_12_Returns28px() {
    DocIntentStyle s = DocIntentFontScale.size(12);
    System.assertEquals(
      '28px',
      s.properties().get('font-size'),
      'size(12) must be 28px'
    );
  }

  // ===== Boundary / clamping =====

  @IsTest
  static void testSize_0_ClampsTo1() {
    DocIntentStyle s = DocIntentFontScale.size(0);
    System.assertEquals(
      '10px',
      s.properties().get('font-size'),
      'size(0) must clamp to size(1) = 10px'
    );
  }

  @IsTest
  static void testSize_Null_ClampsTo1() {
    DocIntentStyle s = DocIntentFontScale.size(null);
    System.assertEquals(
      '10px',
      s.properties().get('font-size'),
      'size(null) must clamp to size(1) = 10px'
    );
  }

  @IsTest
  static void testSize_Negative_ClampsTo1() {
    DocIntentStyle s = DocIntentFontScale.size(-5);
    System.assertEquals(
      '10px',
      s.properties().get('font-size'),
      'size(-5) must clamp to size(1) = 10px'
    );
  }

  @IsTest
  static void testSize_13_ClampsTo12() {
    DocIntentStyle s = DocIntentFontScale.size(13);
    System.assertEquals(
      '28px',
      s.properties().get('font-size'),
      'size(13) must clamp to size(12) = 28px'
    );
  }

  @IsTest
  static void testAllSizes_ProduceNonDecreasingFontSize() {
    Integer prevPx = 0;
    for (Integer i = 1; i <= 12; i++) {
      DocIntentStyle s = DocIntentFontScale.size(i);
      Integer px = Integer.valueOf(
        s.properties().get('font-size').replace('px', '')
      );
      System.assert(
        px >= prevPx,
        'size(' + i + ') must produce >= size(' + (i - 1) + ')'
      );
      prevPx = px;
    }
  }

  // ===== Aliases =====

  @IsTest
  static void testXs_IsSize2() {
    DocIntentStyle alias = DocIntentFontScale.xs();
    DocIntentStyle direct = DocIntentFontScale.size(2);
    System.assertEquals(
      direct.properties().get('font-size'),
      alias.properties().get('font-size'),
      'xs() must equal size(2)'
    );
  }

  @IsTest
  static void testSm_IsSize4() {
    DocIntentStyle alias = DocIntentFontScale.sm();
    DocIntentStyle direct = DocIntentFontScale.size(4);
    System.assertEquals(
      direct.properties().get('font-size'),
      alias.properties().get('font-size'),
      'sm() must equal size(4)'
    );
  }

  @IsTest
  static void testMd_IsSize6() {
    DocIntentStyle alias = DocIntentFontScale.md();
    DocIntentStyle direct = DocIntentFontScale.size(6);
    System.assertEquals(
      direct.properties().get('font-size'),
      alias.properties().get('font-size'),
      'md() must equal size(6)'
    );
  }

  @IsTest
  static void testLg_IsSize8() {
    DocIntentStyle alias = DocIntentFontScale.lg();
    DocIntentStyle direct = DocIntentFontScale.size(8);
    System.assertEquals(
      direct.properties().get('font-size'),
      alias.properties().get('font-size'),
      'lg() must equal size(8)'
    );
  }

  @IsTest
  static void testXl_IsSize10() {
    DocIntentStyle alias = DocIntentFontScale.xl();
    DocIntentStyle direct = DocIntentFontScale.size(10);
    System.assertEquals(
      direct.properties().get('font-size'),
      alias.properties().get('font-size'),
      'xl() must equal size(10)'
    );
  }
}