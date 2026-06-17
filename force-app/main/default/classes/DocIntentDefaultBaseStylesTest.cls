@IsTest
private class DocIntentDefaultBaseStylesTest {
  // ===== styles() contract =====

  @IsTest
  static void testStyles_ReturnsNonNullMap() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();
    Map<String, DocIntentStyle> result = base.styles();
    System.assertNotEquals(null, result, 'styles() must return non-null map');
  }

  @IsTest
  static void testStyles_ContainsRequiredKeys() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();
    Map<String, DocIntentStyle> result = base.styles();

    List<String> requiredKeys = new List<String>{
      'document.base',
      'heading.H1',
      'heading.H2',
      'heading.H3',
      'heading.H4',
      'heading.H5',
      'heading.H6',
      'link.base',
      'image.base',
      'list.ul',
      'list.ol',
      'list.li',
      'table.base',
      'cell.base',
      'section.base'
    };

    for (String key : requiredKeys) {
      System.assert(result.containsKey(key), 'Must contain key: ' + key);
    }
  }

  @IsTest
  static void testStyles_AllValuesNonNull() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();
    Map<String, DocIntentStyle> result = base.styles();

    for (String key : result.keySet()) {
      System.assertNotEquals(
        null,
        result.get(key),
        'Style must not be null for key: ' + key
      );
    }
  }

  @IsTest
  static void testStyles_DocumentBaseHasExpectedProperties() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();
    Map<String, String> props = base.styles().get('document.base').properties();

    System.assert(
      props.containsKey('font-family'),
      'document.base must have font-family'
    );
    System.assert(
      props.containsKey('font-size'),
      'document.base must have font-size'
    );
    System.assert(props.containsKey('color'), 'document.base must have color');
  }

  @IsTest
  static void testGetStyleByKey_ReturnsDocumentBaseProperties() {
    Map<String, String> props = DocIntentDefaultBaseStyles.getStyleByKey(
      'document.base'
    );

    System.assertEquals('sans-serif', props.get('font-family'));
    System.assertEquals('14px', props.get('font-size'));
    System.assertEquals('#000000', props.get('color'));
    System.assertEquals('0', props.get('margin'));
    System.assertEquals('0', props.get('padding'));
  }

  @IsTest
  static void testGetStyleByKey_UnknownKeyReturnsEmptyMap() {
    Map<String, String> props = DocIntentDefaultBaseStyles.getStyleByKey(
      'unknown.style'
    );
    System.assertEquals(0, props.size());
  }

  @IsTest
  static void testStyles_HeadingH1HasBoldAndFontSize() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();
    Map<String, String> props = base.styles().get('heading.H1').properties();

    System.assert(
      props.containsKey('font-size'),
      'heading.H1 must have font-size'
    );
    System.assertEquals(
      'bold',
      props.get('font-weight'),
      'heading.H1 must be bold'
    );
  }

  @IsTest
  static void testStyles_TableAndCellDefaultBorderPresent() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();

    Map<String, String> tableProps = base.styles()
      .get('table.base')
      .properties();
    Map<String, String> cellProps = base.styles().get('cell.base').properties();

    // border-collapse:separate + border-spacing:0 simulates collapsed borders
    // without triggering the Flying Saucer bug where collapse is ignored in
    // -fs-table-paginate:paginate mode. The :first-child CSS rules in
    // DocIntentDocument.build() restore outer border edges.
    System.assertEquals(
      'separate',
      tableProps.get('border-collapse'),
      'table.base must use border-collapse:separate for Flying Saucer paginate compatibility'
    );
    System.assertEquals(
      '0',
      tableProps.get('border-spacing'),
      'table.base must set border-spacing:0 to eliminate gaps in separate mode'
    );
    System.assert(
      !tableProps.containsKey('border'),
      'table.base must not set border shorthand'
    );
    System.assertEquals(
      '8px',
      cellProps.get('padding'),
      'cell.base must retain default padding'
    );
    System.assert(
      !cellProps.containsKey('border'),
      'cell.base must not set border shorthand (CSS rules in build() handle cell borders)'
    );
  }

  @IsTest
  static void testStyles_LinkAndImageDefaultsPresent() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();

    Map<String, String> linkProps = base.styles().get('link.base').properties();
    Map<String, String> imageProps = base.styles()
      .get('image.base')
      .properties();

    System.assertEquals(
      'underline',
      linkProps.get('text-decoration'),
      'link.base must underline by default'
    );
    System.assertEquals(
      '1px solid #d1d5db',
      imageProps.get('border'),
      'image.base must have default border'
    );
  }

  @IsTest
  static void testStyles_HeadingLevelsDecreaseInFontSize() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();
    Map<String, DocIntentStyle> result = base.styles();

    Integer prevSize = 999;
    for (Integer i = 1; i <= 6; i++) {
      DocIntentStyle h = result.get('heading.H' + i);
      Integer size = Integer.valueOf(
        h.properties().get('font-size').replace('px', '')
      );
      System.assert(
        size < prevSize,
        'H' + i + ' must have smaller font-size than H' + (i - 1)
      );
      prevSize = size;
    }
  }

  @IsTest
  static void testStyles_IsDeterministic() {
    DocIntentDefaultBaseStyles base = new DocIntentDefaultBaseStyles();
    Map<String, DocIntentStyle> first = base.styles();
    Map<String, DocIntentStyle> second = base.styles();

    System.assertEquals(
      first.keySet().size(),
      second.keySet().size(),
      'Repeated calls must return same size map'
    );
    for (String k : first.keySet()) {
      System.assert(
        second.containsKey(k),
        'Repeated call must contain key: ' + k
      );
    }
  }

  // ===== Interface contract =====

  @IsTest
  static void testInterface_CustomImplementationIsIsolated() {
    DocIntentBaseStyles defaults = new DocIntentDefaultBaseStyles();
    DocIntentBaseStyles custom = new StubStyles();

    System.assert(
      !custom.styles().containsKey('document.base'),
      'Custom must not contain default keys'
    );
    System.assert(
      !defaults.styles().containsKey('custom.only'),
      'Default must not contain custom keys'
    );
  }

  // ===== Inner stub =====

  private class StubStyles implements DocIntentBaseStyles {
    public Map<String, DocIntentStyle> styles() {
      return new Map<String, DocIntentStyle>{
        'custom.only' => new DocIntentStyle().set('color', 'red')
      };
    }
  }

  @IsTest
  static void testRowBase_hasPageBreakInsideAvoid() {
    Map<String, String> rowProps = DocIntentDefaultBaseStyles.getStyleByKey(
      'row.base'
    );
    System.assertEquals(
      'avoid',
      rowProps.get('page-break-inside'),
      'row.base must set page-break-inside:avoid to prevent row splitting across PDF pages'
    );
  }

  @IsTest
  static void testRowBase_appliedToRenderedRow() {
    String html = DocIntentDocument.create()
      .section()
      .table()
      .row()
      .cell('A')
      .endSection()
      .toHtml();

    System.assert(
      html.contains('page-break-inside') && html.contains('avoid'),
      'Rendered <tr> should carry page-break-inside:avoid from row.base'
    );
  }
}