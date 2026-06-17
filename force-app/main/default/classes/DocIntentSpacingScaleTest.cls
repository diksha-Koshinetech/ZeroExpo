@IsTest
private class DocIntentSpacingScaleTest {
  // px formula: 4 * n, clamped to [1..12], so range is 4px to 48px.

  // ===== Padding =====

  @IsTest
  static void testP_1_Returns4px() {
    DocIntentSpacing s = DocIntentSpacingScale.p(1);
    System.assertEquals(
      '4px',
      s.properties().get('padding'),
      'p(1) must be 4px'
    );
  }

  @IsTest
  static void testP_3_Returns12px() {
    DocIntentSpacing s = DocIntentSpacingScale.p(3);
    System.assertEquals(
      '12px',
      s.properties().get('padding'),
      'p(3) must be 12px'
    );
  }

  @IsTest
  static void testP_12_Returns48px() {
    DocIntentSpacing s = DocIntentSpacingScale.p(12);
    System.assertEquals(
      '48px',
      s.properties().get('padding'),
      'p(12) must be 48px'
    );
  }

  @IsTest
  static void testP_0_ClampsTo4px() {
    DocIntentSpacing s = DocIntentSpacingScale.p(0);
    System.assertEquals(
      '4px',
      s.properties().get('padding'),
      'p(0) must clamp to p(1) = 4px'
    );
  }

  @IsTest
  static void testP_13_ClampsTo48px() {
    DocIntentSpacing s = DocIntentSpacingScale.p(13);
    System.assertEquals(
      '48px',
      s.properties().get('padding'),
      'p(13) must clamp to p(12) = 48px'
    );
  }

  @IsTest
  static void testPx_SetsBothHorizontalPaddings() {
    DocIntentSpacing s = DocIntentSpacingScale.px(2);
    System.assertEquals(
      '8px',
      s.properties().get('padding-left'),
      'px(2) must set padding-left to 8px'
    );
    System.assertEquals(
      '8px',
      s.properties().get('padding-right'),
      'px(2) must set padding-right to 8px'
    );
  }

  @IsTest
  static void testPy_SetsBothVerticalPaddings() {
    DocIntentSpacing s = DocIntentSpacingScale.py(3);
    System.assertEquals(
      '12px',
      s.properties().get('padding-top'),
      'py(3) must set padding-top to 12px'
    );
    System.assertEquals(
      '12px',
      s.properties().get('padding-bottom'),
      'py(3) must set padding-bottom to 12px'
    );
  }

  @IsTest
  static void testPt_SetsPaddingTop() {
    DocIntentSpacing s = DocIntentSpacingScale.pt(4);
    System.assertEquals(
      '16px',
      s.properties().get('padding-top'),
      'pt(4) must be 16px'
    );
  }

  @IsTest
  static void testPb_SetsPaddingBottom() {
    DocIntentSpacing s = DocIntentSpacingScale.pb(4);
    System.assertEquals(
      '16px',
      s.properties().get('padding-bottom'),
      'pb(4) must be 16px'
    );
  }

  @IsTest
  static void testPl_SetsPaddingLeft() {
    DocIntentSpacing s = DocIntentSpacingScale.pl(5);
    System.assertEquals(
      '20px',
      s.properties().get('padding-left'),
      'pl(5) must be 20px'
    );
  }

  @IsTest
  static void testPr_SetsPaddingRight() {
    DocIntentSpacing s = DocIntentSpacingScale.pr(5);
    System.assertEquals(
      '20px',
      s.properties().get('padding-right'),
      'pr(5) must be 20px'
    );
  }

  // ===== Margin =====

  @IsTest
  static void testM_1_Returns4px() {
    DocIntentSpacing s = DocIntentSpacingScale.m(1);
    System.assertEquals(
      '4px',
      s.properties().get('margin'),
      'm(1) must be 4px'
    );
  }

  @IsTest
  static void testM_12_Returns48px() {
    DocIntentSpacing s = DocIntentSpacingScale.m(12);
    System.assertEquals(
      '48px',
      s.properties().get('margin'),
      'm(12) must be 48px'
    );
  }

  @IsTest
  static void testM_0_ClampsTo4px() {
    DocIntentSpacing s = DocIntentSpacingScale.m(0);
    System.assertEquals(
      '4px',
      s.properties().get('margin'),
      'm(0) must clamp to m(1) = 4px'
    );
  }

  @IsTest
  static void testM_13_ClampsTo48px() {
    DocIntentSpacing s = DocIntentSpacingScale.m(13);
    System.assertEquals(
      '48px',
      s.properties().get('margin'),
      'm(13) must clamp to m(12) = 48px'
    );
  }

  @IsTest
  static void testMx_SetsBothHorizontalMargins() {
    DocIntentSpacing s = DocIntentSpacingScale.mx(2);
    System.assertEquals(
      '8px',
      s.properties().get('margin-left'),
      'mx(2) must set margin-left to 8px'
    );
    System.assertEquals(
      '8px',
      s.properties().get('margin-right'),
      'mx(2) must set margin-right to 8px'
    );
  }

  @IsTest
  static void testMy_SetsBothVerticalMargins() {
    DocIntentSpacing s = DocIntentSpacingScale.my(3);
    System.assertEquals(
      '12px',
      s.properties().get('margin-top'),
      'my(3) must set margin-top to 12px'
    );
    System.assertEquals(
      '12px',
      s.properties().get('margin-bottom'),
      'my(3) must set margin-bottom to 12px'
    );
  }

  @IsTest
  static void testMt_SetsMarginTop() {
    DocIntentSpacing s = DocIntentSpacingScale.mt(4);
    System.assertEquals(
      '16px',
      s.properties().get('margin-top'),
      'mt(4) must be 16px'
    );
  }

  @IsTest
  static void testMb_SetsMarginBottom() {
    DocIntentSpacing s = DocIntentSpacingScale.mb(4);
    System.assertEquals(
      '16px',
      s.properties().get('margin-bottom'),
      'mb(4) must be 16px'
    );
  }

  @IsTest
  static void testMl_SetsMarginLeft() {
    DocIntentSpacing s = DocIntentSpacingScale.ml(5);
    System.assertEquals(
      '20px',
      s.properties().get('margin-left'),
      'ml(5) must be 20px'
    );
  }

  @IsTest
  static void testMr_SetsMarginRight() {
    DocIntentSpacing s = DocIntentSpacingScale.mr(5);
    System.assertEquals(
      '20px',
      s.properties().get('margin-right'),
      'mr(5) must be 20px'
    );
  }

  // ===== Scale consistency =====

  @IsTest
  static void testPaddingScale_IsMonotonicFor1To12() {
    Integer prevPx = 0;
    for (Integer i = 1; i <= 12; i++) {
      DocIntentSpacing s = DocIntentSpacingScale.p(i);
      Integer px = Integer.valueOf(
        s.properties().get('padding').replace('px', '')
      );
      System.assert(
        px >= prevPx,
        'p(' + i + ') must produce >= p(' + (i - 1) + ')'
      );
      prevPx = px;
    }
  }

  @IsTest
  static void testMarginScale_IsMonotonicFor1To12() {
    Integer prevPx = 0;
    for (Integer i = 1; i <= 12; i++) {
      DocIntentSpacing s = DocIntentSpacingScale.m(i);
      Integer px = Integer.valueOf(
        s.properties().get('margin').replace('px', '')
      );
      System.assert(
        px >= prevPx,
        'm(' + i + ') must produce >= m(' + (i - 1) + ')'
      );
      prevPx = px;
    }
  }
}