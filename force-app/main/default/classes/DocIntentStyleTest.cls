@IsTest
private class DocIntentStyleTest {
  // ===== Core API =====

  @IsTest
  static void testSet_AndProperties_Roundtrip() {
    DocIntentStyle s = new DocIntentStyle()
      .set('color', 'red')
      .set('font-size', '12px');
    Map<String, String> props = s.properties();

    System.assertEquals('red', props.get('color'), 'color must be red');
    System.assertEquals(
      '12px',
      props.get('font-size'),
      'font-size must be 12px'
    );
  }

  @IsTest
  static void testProperties_ReturnsDefensiveCopy() {
    DocIntentStyle s = new DocIntentStyle().set('color', 'red');
    Map<String, String> copy = s.properties();
    copy.put('injected', 'value');

    System.assert(
      !s.properties().containsKey('injected'),
      'Mutation of returned map must not affect original style'
    );
  }

  // ===== Typography =====

  @IsTest
  static void testFontFamily() {
    DocIntentStyle s = new DocIntentStyle().fontFamily('Arial');
    System.assertEquals(
      'Arial',
      s.properties().get('font-family'),
      'fontFamily must set font-family'
    );
  }

  @IsTest
  static void testFontSize() {
    DocIntentStyle s = new DocIntentStyle().fontSize('16px');
    System.assertEquals(
      '16px',
      s.properties().get('font-size'),
      'fontSize must set font-size'
    );
  }

  @IsTest
  static void testFontWeight() {
    DocIntentStyle s = new DocIntentStyle().fontWeight('600');
    System.assertEquals(
      '600',
      s.properties().get('font-weight'),
      'fontWeight must set font-weight'
    );
  }

  @IsTest
  static void testLineHeight() {
    DocIntentStyle s = new DocIntentStyle().lineHeight('1.5');
    System.assertEquals(
      '1.5',
      s.properties().get('line-height'),
      'lineHeight must set line-height'
    );
  }

  @IsTest
  static void testTextAlign() {
    DocIntentStyle s = new DocIntentStyle().textAlign('center');
    System.assertEquals(
      'center',
      s.properties().get('text-align'),
      'textAlign must set text-align'
    );
  }

  // ===== Text decorations =====

  @IsTest
  static void testBold() {
    DocIntentStyle s = new DocIntentStyle().bold();
    System.assertEquals(
      'bold',
      s.properties().get('font-weight'),
      'bold() must set font-weight to bold'
    );
  }

  @IsTest
  static void testItalic() {
    DocIntentStyle s = new DocIntentStyle().italic();
    System.assertEquals(
      'italic',
      s.properties().get('font-style'),
      'italic() must set font-style to italic'
    );
  }

  @IsTest
  static void testUnderline() {
    DocIntentStyle s = new DocIntentStyle().underline();
    System.assert(
      s.properties().get('text-decoration').contains('underline'),
      'underline() must include underline in text-decoration'
    );
  }

  @IsTest
  static void testStrike() {
    DocIntentStyle s = new DocIntentStyle().strike();
    System.assert(
      s.properties().get('text-decoration').contains('line-through'),
      'strike() must include line-through in text-decoration'
    );
  }

  @IsTest
  static void testUnderlineAndStrike_CombineDecorations() {
    DocIntentStyle s = new DocIntentStyle().underline().strike();
    String decoration = s.properties().get('text-decoration');

    System.assert(
      decoration.contains('underline'),
      'Combined decoration must contain underline'
    );
    System.assert(
      decoration.contains('line-through'),
      'Combined decoration must contain line-through'
    );
  }

  @IsTest
  static void testStrike_CalledTwice_NoDuplicates() {
    DocIntentStyle s = new DocIntentStyle().strike().strike();
    String decoration = s.properties().get('text-decoration');
    Integer count = decoration.split('line-through', -1).size() - 1;

    System.assertEquals(
      1,
      count,
      'Calling strike() twice must not duplicate line-through'
    );
  }

  @IsTest
  static void testUnderline_CalledTwice_NoDuplicates() {
    DocIntentStyle s = new DocIntentStyle().underline().underline();
    String decoration = s.properties().get('text-decoration');
    Integer count = decoration.split('underline', -1).size() - 1;

    System.assertEquals(
      1,
      count,
      'Calling underline() twice must not duplicate underline'
    );
  }

  // ===== Color =====

  @IsTest
  static void testColor() {
    DocIntentStyle s = new DocIntentStyle().color('#333');
    System.assertEquals(
      '#333',
      s.properties().get('color'),
      'color() must set color'
    );
  }

  @IsTest
  static void testBackgroundColor() {
    DocIntentStyle s = new DocIntentStyle().backgroundColor('#fff');
    System.assertEquals(
      '#fff',
      s.properties().get('background-color'),
      'backgroundColor() must set background-color'
    );
  }

  // ===== Margin =====

  @IsTest
  static void testMargin() {
    DocIntentStyle s = new DocIntentStyle().margin('8px');
    System.assertEquals('8px', s.properties().get('margin'));
  }

  @IsTest
  static void testMarginTop() {
    DocIntentStyle s = new DocIntentStyle().marginTop('4px');
    System.assertEquals('4px', s.properties().get('margin-top'));
  }

  @IsTest
  static void testMarginBottom() {
    DocIntentStyle s = new DocIntentStyle().marginBottom('4px');
    System.assertEquals('4px', s.properties().get('margin-bottom'));
  }

  @IsTest
  static void testMarginLeft() {
    DocIntentStyle s = new DocIntentStyle().marginLeft('4px');
    System.assertEquals('4px', s.properties().get('margin-left'));
  }

  @IsTest
  static void testMarginRight() {
    DocIntentStyle s = new DocIntentStyle().marginRight('4px');
    System.assertEquals('4px', s.properties().get('margin-right'));
  }

  // ===== Padding =====

  @IsTest
  static void testPadding() {
    DocIntentStyle s = new DocIntentStyle().padding('12px');
    System.assertEquals('12px', s.properties().get('padding'));
  }

  @IsTest
  static void testPaddingTop() {
    DocIntentStyle s = new DocIntentStyle().paddingTop('2px');
    System.assertEquals('2px', s.properties().get('padding-top'));
  }

  @IsTest
  static void testPaddingBottom() {
    DocIntentStyle s = new DocIntentStyle().paddingBottom('2px');
    System.assertEquals('2px', s.properties().get('padding-bottom'));
  }

  @IsTest
  static void testPaddingLeft() {
    DocIntentStyle s = new DocIntentStyle().paddingLeft('2px');
    System.assertEquals('2px', s.properties().get('padding-left'));
  }

  @IsTest
  static void testPaddingRight() {
    DocIntentStyle s = new DocIntentStyle().paddingRight('2px');
    System.assertEquals('2px', s.properties().get('padding-right'));
  }

  // ===== Border =====

  @IsTest
  static void testBorder() {
    DocIntentStyle s = new DocIntentStyle().border('1px solid black');
    System.assertEquals('1px solid black', s.properties().get('border'));
  }

  @IsTest
  static void testBorderTop() {
    DocIntentStyle s = new DocIntentStyle().borderTop('1px solid red');
    System.assertEquals('1px solid red', s.properties().get('border-top'));
  }

  @IsTest
  static void testBorderBottom() {
    DocIntentStyle s = new DocIntentStyle().borderBottom('2px dashed blue');
    System.assertEquals('2px dashed blue', s.properties().get('border-bottom'));
  }

  @IsTest
  static void testBorderColor() {
    DocIntentStyle s = new DocIntentStyle().borderColor('#ccc');
    System.assertEquals('#ccc', s.properties().get('border-color'));
  }

  @IsTest
  static void testBorderWidth() {
    DocIntentStyle s = new DocIntentStyle().borderWidth('2px');
    System.assertEquals('2px', s.properties().get('border-width'));
  }

  @IsTest
  static void testBorderStyle() {
    DocIntentStyle s = new DocIntentStyle().borderStyle('solid');
    System.assertEquals('solid', s.properties().get('border-style'));
  }

  // ===== Layout =====

  @IsTest
  static void testWidth() {
    DocIntentStyle s = new DocIntentStyle().width('100%');
    System.assertEquals('100%', s.properties().get('width'));
  }

  @IsTest
  static void testHeight() {
    DocIntentStyle s = new DocIntentStyle().height('200px');
    System.assertEquals('200px', s.properties().get('height'));
  }

  @IsTest
  static void testVerticalAlign() {
    DocIntentStyle s = new DocIntentStyle().verticalAlign('middle');
    System.assertEquals('middle', s.properties().get('vertical-align'));
  }

  @IsTest
  static void testWhiteSpace() {
    DocIntentStyle s = new DocIntentStyle().whiteSpace('nowrap');
    System.assertEquals('nowrap', s.properties().get('white-space'));
  }

  // ===== mergeWith =====

  @IsTest
  static void testMergeWith_OtherPropertiesOverrideBase() {
    DocIntentStyle base = new DocIntentStyle()
      .set('color', 'red')
      .set('font-size', '12px');
    DocIntentStyle other = new DocIntentStyle().set('color', 'blue');
    DocIntentStyle merged = base.mergeWith(other);

    System.assertEquals(
      'blue',
      merged.properties().get('color'),
      'Other must override base color'
    );
    System.assertEquals(
      '12px',
      merged.properties().get('font-size'),
      'Base property not in other must be preserved'
    );
  }

  @IsTest
  static void testMergeWith_Null_ReturnsCopyOfBase() {
    DocIntentStyle base = new DocIntentStyle().set('color', 'red');
    DocIntentStyle merged = base.mergeWith(null);

    System.assertEquals(
      'red',
      merged.properties().get('color'),
      'Merge with null must copy base properties'
    );
  }

  @IsTest
  static void testMergeWith_DoesNotMutateBase() {
    DocIntentStyle base = new DocIntentStyle().set('color', 'red');
    DocIntentStyle other = new DocIntentStyle().set('font-size', '12px');
    base.mergeWith(other);

    System.assert(
      !base.properties().containsKey('font-size'),
      'Merging must not mutate base style'
    );
  }

  @IsTest
  static void testMergeWith_DoesNotMutateOther() {
    DocIntentStyle base = new DocIntentStyle().set('color', 'red');
    DocIntentStyle other = new DocIntentStyle().set('font-size', '12px');
    base.mergeWith(other);

    System.assert(
      !other.properties().containsKey('color'),
      'Merging must not mutate other style'
    );
  }

  // ===== Spacing composition =====

  @IsTest
  static void testSpacing_SetAndGet() {
    DocIntentSpacing sp = new DocIntentSpacing().margin('10px');
    DocIntentStyle s = new DocIntentStyle().spacing(sp);
    DocIntentSpacing retrieved = s.getSpacing();

    System.assertNotEquals(null, retrieved, 'getSpacing() must return spacing');
    System.assertEquals(
      '10px',
      retrieved.properties().get('margin'),
      'Spacing must preserve margin value'
    );
  }

  @IsTest
  static void testGetSpacing_NullWhenNotSet() {
    DocIntentStyle s = new DocIntentStyle();
    System.assertEquals(
      null,
      s.getSpacing(),
      'getSpacing() must return null when no spacing is set'
    );
  }

  @IsTest
  static void testMergeWith_SpacingFromOtherTakesPrecedence() {
    DocIntentSpacing sp1 = new DocIntentSpacing().margin('10px');
    DocIntentSpacing sp2 = new DocIntentSpacing().margin('20px');
    DocIntentStyle base = new DocIntentStyle().spacing(sp1);
    DocIntentStyle other = new DocIntentStyle().spacing(sp2);
    DocIntentStyle merged = base.mergeWith(other);

    System.assertEquals(
      '20px',
      merged.getSpacing().properties().get('margin'),
      'Other spacing must take precedence when merged'
    );
  }

  @IsTest
  static void testMergeWith_BaseSpacingRetainedWhenOtherHasNone() {
    DocIntentSpacing sp1 = new DocIntentSpacing().margin('10px');
    DocIntentStyle base = new DocIntentStyle().spacing(sp1);
    DocIntentStyle other = new DocIntentStyle().set('color', 'red');
    DocIntentStyle merged = base.mergeWith(other);

    System.assertNotEquals(
      null,
      merged.getSpacing(),
      'Base spacing must be retained when other has no spacing'
    );
    System.assertEquals(
      '10px',
      merged.getSpacing().properties().get('margin'),
      'Base spacing margin must be preserved'
    );
  }

  // ===== Method chaining =====

  @IsTest
  static void testMethodChaining_ReturnsSameInstance() {
    DocIntentStyle s = new DocIntentStyle();
    DocIntentStyle returned = s.set('color', 'red');

    System.assertEquals(
      s,
      returned,
      'set() must return the same instance for fluent chaining'
    );
  }

  // ===== toCss memoization =====

  @IsTest
  static void testToCss_EmptyStyle_ReturnsEmptyString() {
    DocIntentStyle s = new DocIntentStyle();
    System.assertEquals(
      '',
      s.toCss(),
      'Empty style must return empty CSS string'
    );
  }

  @IsTest
  static void testToCss_ReturnsCssString() {
    DocIntentStyle s = new DocIntentStyle().set('color', 'red');
    String css = s.toCss();
    System.assert(css.contains('color:red'), 'toCss must include color:red');
  }

  @IsTest
  static void testToCss_ConsistentOnRepeatCalls() {
    DocIntentStyle s = new DocIntentStyle().set('color', 'red');
    String first = s.toCss();
    String second = s.toCss();
    System.assertEquals(
      first,
      second,
      'toCss must return same value on repeat calls'
    );
  }

  @IsTest
  static void testToCss_CacheInvalidatedOnSet() {
    DocIntentStyle s = new DocIntentStyle().set('color', 'red');
    s.toCss(); // warm cache
    s.set('font-size', '16px');
    String after = s.toCss();
    System.assert(
      after.contains('font-size:16px'),
      'toCss must include new property after set()'
    );
  }

  // ===== fromCss factory =====

  @IsTest
  static void testFromCss_ReturnsToCss_WithOriginalString() {
    String input = 'color:red;font-size:12px';
    DocIntentStyle s = DocIntentStyle.fromCss(input);
    System.assertEquals(
      input,
      s.toCss(),
      'fromCss toCss must return the original css string at O(1)'
    );
  }

  @IsTest
  static void testFromCss_BlankInput_ReturnsEmptyString() {
    DocIntentStyle s = DocIntentStyle.fromCss('');
    System.assertEquals(
      '',
      s.toCss(),
      'fromCss with blank must return empty css'
    );
  }

  @IsTest
  static void testFromCss_NullInput_ReturnsEmptyString() {
    DocIntentStyle s = DocIntentStyle.fromCss(null);
    System.assertEquals(
      '',
      s.toCss(),
      'fromCss with null must return empty css'
    );
  }

  @IsTest
  static void testFromCss_PropsAreEmpty() {
    DocIntentStyle s = DocIntentStyle.fromCss('color:red');
    System.assert(
      s.properties().isEmpty(),
      'fromCss must not populate props map'
    );
  }
}