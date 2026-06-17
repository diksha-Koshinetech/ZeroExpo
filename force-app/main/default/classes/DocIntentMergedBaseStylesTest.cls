@IsTest
private class DocIntentMergedBaseStylesTest {
  // ===== Override =====

  @IsTest
  static void testMerge_CustomOverridesDefault() {
    DocIntentMergedBaseStyles merged = new DocIntentMergedBaseStyles(
      new DocIntentDefaultBaseStyles(),
      new StylesOverrideH1()
    );
    DocIntentStyle h1 = merged.styles().get('heading.H1');

    System.assertNotEquals(null, h1, 'heading.H1 must be present');
    System.assertEquals(
      'red',
      h1.properties().get('color'),
      'Custom override must win'
    );
  }

  @IsTest
  static void testMerge_DefaultKeysNotInCustomArePreserved() {
    DocIntentMergedBaseStyles merged = new DocIntentMergedBaseStyles(
      new DocIntentDefaultBaseStyles(),
      new StylesAddOnly()
    );
    Map<String, DocIntentStyle> result = merged.styles();

    System.assert(
      result.containsKey('document.base'),
      'Must preserve document.base from defaults'
    );
    System.assert(
      result.containsKey('table.base'),
      'Must preserve table.base from defaults'
    );
    System.assert(
      result.containsKey('custom.added'),
      'Must include new custom key'
    );
  }

  // ===== Null handling =====

  @IsTest
  static void testMerge_NullDefaultProducesOnlyCustom() {
    DocIntentMergedBaseStyles merged = new DocIntentMergedBaseStyles(
      null,
      new StylesAddOnly()
    );
    Map<String, DocIntentStyle> result = merged.styles();

    System.assert(
      result.containsKey('custom.added'),
      'Must contain custom key'
    );
    System.assert(
      !result.containsKey('document.base'),
      'Must not contain default key when defaults is null'
    );
  }

  @IsTest
  static void testMerge_NullCustomProducesOnlyDefaults() {
    DocIntentMergedBaseStyles merged = new DocIntentMergedBaseStyles(
      new DocIntentDefaultBaseStyles(),
      null
    );
    Map<String, DocIntentStyle> result = merged.styles();

    System.assert(
      result.containsKey('document.base'),
      'Must contain default styles'
    );
    System.assert(
      !result.containsKey('custom.added'),
      'Must not contain custom key when custom is null'
    );
  }

  @IsTest
  static void testMerge_BothNull_ReturnsEmptyMap() {
    DocIntentMergedBaseStyles merged = new DocIntentMergedBaseStyles(
      null,
      null
    );
    Map<String, DocIntentStyle> result = merged.styles();

    System.assertNotEquals(
      null,
      result,
      'Must return non-null map even with null inputs'
    );
    System.assertEquals(
      0,
      result.size(),
      'Map must be empty when both inputs are null'
    );
  }

  // ===== Determinism =====

  @IsTest
  static void testMerge_StylesCallIsDeterministic() {
    DocIntentMergedBaseStyles merged = new DocIntentMergedBaseStyles(
      new DocIntentDefaultBaseStyles(),
      new StylesAddOnly()
    );
    Map<String, DocIntentStyle> first = merged.styles();
    Map<String, DocIntentStyle> second = merged.styles();

    System.assertEquals(
      first.size(),
      second.size(),
      'styles() must return consistent map'
    );
  }

  // ===== Stubs =====

  private class StylesOverrideH1 implements DocIntentBaseStyles {
    public Map<String, DocIntentStyle> styles() {
      return new Map<String, DocIntentStyle>{
        'heading.H1' => new DocIntentStyle().set('color', 'red')
      };
    }
  }

  private class StylesAddOnly implements DocIntentBaseStyles {
    public Map<String, DocIntentStyle> styles() {
      return new Map<String, DocIntentStyle>{
        'custom.added' => new DocIntentStyle().set('color', 'blue')
      };
    }
  }
}