@IsTest
private class DocIntentSpacingTest {
  // ===== Core API =====

  @IsTest
  static void testSet_AndProperties_Roundtrip() {
    DocIntentSpacing s = new DocIntentSpacing().set('margin', '8px');
    System.assertEquals('8px', s.properties().get('margin'));
  }

  @IsTest
  static void testProperties_ReturnsDefensiveCopy() {
    DocIntentSpacing s = new DocIntentSpacing().margin('4px');
    Map<String, String> copy = s.properties();
    copy.put('injected', 'value');

    System.assert(
      !s.properties().containsKey('injected'),
      'Mutation of returned map must not affect original spacing'
    );
  }

  // ===== Margin =====

  @IsTest
  static void testMargin() {
    DocIntentSpacing s = new DocIntentSpacing().margin('16px');
    System.assertEquals('16px', s.properties().get('margin'));
  }

  @IsTest
  static void testMarginTop() {
    DocIntentSpacing s = new DocIntentSpacing().marginTop('4px');
    System.assertEquals('4px', s.properties().get('margin-top'));
  }

  @IsTest
  static void testMarginBottom() {
    DocIntentSpacing s = new DocIntentSpacing().marginBottom('4px');
    System.assertEquals('4px', s.properties().get('margin-bottom'));
  }

  @IsTest
  static void testMarginLeft() {
    DocIntentSpacing s = new DocIntentSpacing().marginLeft('4px');
    System.assertEquals('4px', s.properties().get('margin-left'));
  }

  @IsTest
  static void testMarginRight() {
    DocIntentSpacing s = new DocIntentSpacing().marginRight('4px');
    System.assertEquals('4px', s.properties().get('margin-right'));
  }

  @IsTest
  static void testMarginX_SetsBothSides() {
    DocIntentSpacing s = new DocIntentSpacing().marginX('8px');
    System.assertEquals(
      '8px',
      s.properties().get('margin-left'),
      'marginX must set margin-left'
    );
    System.assertEquals(
      '8px',
      s.properties().get('margin-right'),
      'marginX must set margin-right'
    );
  }

  @IsTest
  static void testMarginY_SetsBothSides() {
    DocIntentSpacing s = new DocIntentSpacing().marginY('6px');
    System.assertEquals(
      '6px',
      s.properties().get('margin-top'),
      'marginY must set margin-top'
    );
    System.assertEquals(
      '6px',
      s.properties().get('margin-bottom'),
      'marginY must set margin-bottom'
    );
  }

  // ===== Padding =====

  @IsTest
  static void testPadding() {
    DocIntentSpacing s = new DocIntentSpacing().padding('12px');
    System.assertEquals('12px', s.properties().get('padding'));
  }

  @IsTest
  static void testPaddingTop() {
    DocIntentSpacing s = new DocIntentSpacing().paddingTop('2px');
    System.assertEquals('2px', s.properties().get('padding-top'));
  }

  @IsTest
  static void testPaddingBottom() {
    DocIntentSpacing s = new DocIntentSpacing().paddingBottom('2px');
    System.assertEquals('2px', s.properties().get('padding-bottom'));
  }

  @IsTest
  static void testPaddingLeft() {
    DocIntentSpacing s = new DocIntentSpacing().paddingLeft('2px');
    System.assertEquals('2px', s.properties().get('padding-left'));
  }

  @IsTest
  static void testPaddingRight() {
    DocIntentSpacing s = new DocIntentSpacing().paddingRight('2px');
    System.assertEquals('2px', s.properties().get('padding-right'));
  }

  @IsTest
  static void testPaddingX_SetsBothSides() {
    DocIntentSpacing s = new DocIntentSpacing().paddingX('10px');
    System.assertEquals(
      '10px',
      s.properties().get('padding-left'),
      'paddingX must set padding-left'
    );
    System.assertEquals(
      '10px',
      s.properties().get('padding-right'),
      'paddingX must set padding-right'
    );
  }

  @IsTest
  static void testPaddingY_SetsBothSides() {
    DocIntentSpacing s = new DocIntentSpacing().paddingY('10px');
    System.assertEquals(
      '10px',
      s.properties().get('padding-top'),
      'paddingY must set padding-top'
    );
    System.assertEquals(
      '10px',
      s.properties().get('padding-bottom'),
      'paddingY must set padding-bottom'
    );
  }

  // ===== mergeWith =====

  @IsTest
  static void testMergeWith_OtherOverridesBase() {
    DocIntentSpacing base = new DocIntentSpacing().margin('8px').padding('4px');
    DocIntentSpacing other = new DocIntentSpacing().margin('16px');
    DocIntentSpacing merged = base.mergeWith(other);

    System.assertEquals(
      '16px',
      merged.properties().get('margin'),
      'Other must override base margin'
    );
    System.assertEquals(
      '4px',
      merged.properties().get('padding'),
      'Base property not in other must be preserved'
    );
  }

  @IsTest
  static void testMergeWith_Null_ReturnsCopyOfBase() {
    DocIntentSpacing base = new DocIntentSpacing().padding('8px');
    DocIntentSpacing merged = base.mergeWith(null);

    System.assertEquals(
      '8px',
      merged.properties().get('padding'),
      'Merge with null must copy base properties'
    );
  }

  @IsTest
  static void testMergeWith_DoesNotMutateBase() {
    DocIntentSpacing base = new DocIntentSpacing().margin('4px');
    DocIntentSpacing other = new DocIntentSpacing().padding('8px');
    base.mergeWith(other);

    System.assert(
      !base.properties().containsKey('padding'),
      'base must not be mutated by merge'
    );
  }

  @IsTest
  static void testMergeWith_DoesNotMutateOther() {
    DocIntentSpacing base = new DocIntentSpacing().margin('4px');
    DocIntentSpacing other = new DocIntentSpacing().padding('8px');
    base.mergeWith(other);

    System.assert(
      !other.properties().containsKey('margin'),
      'other must not be mutated by merge'
    );
  }

  // ===== Method chaining =====

  @IsTest
  static void testMethodChaining_ReturnsSameInstance() {
    DocIntentSpacing s = new DocIntentSpacing();
    DocIntentSpacing returned = s.margin('4px');

    System.assertEquals(
      s,
      returned,
      'margin() must return the same instance for fluent chaining'
    );
  }
}