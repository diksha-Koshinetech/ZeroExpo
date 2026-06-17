@IsTest
private class DocIntentPageSetupTest {
  // Preset tests

  @IsTest
  static void testLetterPreset() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter();
    System.assertEquals('8.5in', setup.getPageWidth(), 'Letter width');
    System.assertEquals('11in', setup.getPageHeight(), 'Letter height');
    System.assertEquals('1in', setup.getMarginTop(), 'Default top margin');
    System.assertEquals('1in', setup.getMarginRight(), 'Default right margin');
    System.assertEquals(
      '1in',
      setup.getMarginBottom(),
      'Default bottom margin'
    );
    System.assertEquals('1in', setup.getMarginLeft(), 'Default left margin');
  }

  @IsTest
  static void testA4Preset() {
    DocIntentPageSetup setup = DocIntentPageSetup.a4();
    System.assertEquals('8.27in', setup.getPageWidth(), 'A4 width');
    System.assertEquals('11.69in', setup.getPageHeight(), 'A4 height');
  }

  @IsTest
  static void testLegalPreset() {
    DocIntentPageSetup setup = DocIntentPageSetup.legal();
    System.assertEquals('8.5in', setup.getPageWidth(), 'Legal width');
    System.assertEquals('14in', setup.getPageHeight(), 'Legal height');
  }

  // Fluent size

  @IsTest
  static void testCustomSize() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter()
      .size('210mm', '297mm');
    System.assertEquals('210mm', setup.getPageWidth());
    System.assertEquals('297mm', setup.getPageHeight());
  }

  // Margin overloads

  @IsTest
  static void testSingleMargin() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter().margin('0.5in');
    System.assertEquals('0.5in', setup.getMarginTop());
    System.assertEquals('0.5in', setup.getMarginRight());
    System.assertEquals('0.5in', setup.getMarginBottom());
    System.assertEquals('0.5in', setup.getMarginLeft());
  }

  @IsTest
  static void testVerticalHorizontalMargin() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter()
      .margin('0.75in', '1.25in');
    System.assertEquals('0.75in', setup.getMarginTop());
    System.assertEquals('1.25in', setup.getMarginRight());
    System.assertEquals('0.75in', setup.getMarginBottom());
    System.assertEquals('1.25in', setup.getMarginLeft());
  }

  @IsTest
  static void testFourSideMargin() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter()
      .margin('1in', '1.5in', '1in', '2in');
    System.assertEquals('1in', setup.getMarginTop());
    System.assertEquals('1.5in', setup.getMarginRight());
    System.assertEquals('1in', setup.getMarginBottom());
    System.assertEquals('2in', setup.getMarginLeft());
  }

  // CSS output

  @IsTest
  static void testToPageCssLetter() {
    String css = DocIntentPageSetup.letter().toPageCss();
    System.assert(css.startsWith('@page{'), 'Must start with @page{');
    System.assert(css.contains('8.5in 11in'), 'Must contain page size');
    System.assert(css.contains('1in 1in 1in 1in'), 'Must contain margins');
  }

  @IsTest
  static void testToPageCssA4CustomMargin() {
    String css = DocIntentPageSetup.a4().margin('0.5in').toPageCss();
    System.assert(css.contains('8.27in 11.69in'), 'A4 size in CSS');
    System.assert(
      css.contains('0.5in 0.5in 0.5in 0.5in'),
      'Custom margins in CSS'
    );
  }

  // DocIntentDocument integration

  @IsTest
  static void testWithPageSetupEmitsAtPageCss() {
    DocIntentDocument doc = DocIntentDocument.create()
      .withPageSetup(DocIntentPageSetup.a4().margin('0.75in'))
      .section()
      .paragraph('Test')
      .endSection();

    String html = doc.toHtml();
    System.assert(html.contains('@page'), 'HTML must contain @page rule');
    System.assert(html.contains('8.27in'), 'HTML must contain A4 width');
    System.assert(html.contains('0.75in'), 'HTML must contain custom margin');
  }

  @IsTest
  static void testDefaultPageSetupWhenNotProvided() {
    DocIntentDocument doc = DocIntentDocument.create()
      .section()
      .paragraph('No setup')
      .endSection();

    String html = doc.toHtml();
    // Default letter size should be emitted
    System.assert(html.contains('@page'), 'HTML must contain @page rule');
    System.assert(html.contains('8.5in'), 'Default letter width emitted');
    System.assert(html.contains('11in'), 'Default letter height emitted');
  }

  @IsTest
  static void testWithPageSetupFailsAfterRenderingStarts() {
    DocIntentDocument doc = DocIntentDocument.create();
    doc.section().endSection(); // triggers ensureState()

    try {
      doc.withPageSetup(DocIntentPageSetup.letter());
      System.assert(false, 'Should have thrown');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('page setup'),
        'Error must mention page setup'
      );
      System.assert(
        e.getMessage().contains('rendering started'),
        'Error must mention rendering started'
      );
    }
  }

  // Header / footer integration

  @IsTest
  static void testWithHeaderEmitsRunningElement() {
    DocIntentDocument doc = DocIntentDocument.create()
      .withHeader('<p>Invoice Header</p>')
      .section()
      .paragraph('Body content')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('docintent-header'),
      'Running element id present'
    );
    System.assert(
      html.contains('running(docintent-header)'),
      'CSS running() present'
    );
    System.assert(
      html.contains('element(docintent-header)'),
      '@page box present'
    );
    System.assert(html.contains('Invoice Header'), 'Header content present');
  }

  @IsTest
  static void testWithFooterEmitsRunningElement() {
    DocIntentDocument doc = DocIntentDocument.create()
      .withFooter('<p>Page footer</p>')
      .section()
      .paragraph('Body content')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('docintent-footer'),
      'Running element id present'
    );
    System.assert(
      html.contains('running(docintent-footer)'),
      'CSS running() present'
    );
    System.assert(
      html.contains('element(docintent-footer)'),
      '@page box present'
    );
    System.assert(html.contains('Page footer'), 'Footer content present');
  }

  @IsTest
  static void testNoHeaderFooterOmitsRunningCss() {
    DocIntentDocument doc = DocIntentDocument.create()
      .section()
      .paragraph('No header or footer')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      !html.contains('running(docintent-header)'),
      'No header CSS emitted'
    );
    System.assert(
      !html.contains('running(docintent-footer)'),
      'No footer CSS emitted'
    );
  }

  @IsTest
  static void testWithHeaderFailsAfterRenderingStarts() {
    DocIntentDocument doc = DocIntentDocument.create();
    doc.section().endSection();

    try {
      doc.withHeader('<p>Late header</p>');
      System.assert(false, 'Should have thrown');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('header'), 'Error mentions header');
      System.assert(
        e.getMessage().contains('rendering started'),
        'Mentions rendering started'
      );
    }
  }

  @IsTest
  static void testWithFooterFailsAfterRenderingStarts() {
    DocIntentDocument doc = DocIntentDocument.create();
    doc.section().endSection();

    try {
      doc.withFooter('<p>Late footer</p>');
      System.assert(false, 'Should have thrown');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('footer'), 'Error mentions footer');
      System.assert(
        e.getMessage().contains('rendering started'),
        'Mentions rendering started'
      );
    }
  }

  // Page number / page count primitives

  @IsTest
  static void testPageNumberEmitsSpan() {
    DocIntentDocument doc = DocIntentDocument.create()
      .section()
      .pageNumber()
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('data-docintent-counter="page"'),
      'Page number span uses data attribute, not CSS class'
    );
    System.assert(
      html.contains('counter(page)'),
      'CSS counter(page) rule emitted in head'
    );
  }

  @IsTest
  static void testPageCountEmitsSpan() {
    DocIntentDocument doc = DocIntentDocument.create()
      .section()
      .pageCount()
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('data-docintent-counter="pages"'),
      'Page count span uses data attribute, not CSS class'
    );
    System.assert(
      html.contains('counter(pages)'),
      'CSS counter(pages) rule emitted in head'
    );
  }

  @IsTest
  static void testPageNumberCounterCssAlwaysEmitted() {
    // Even without explicit pageNumber() calls, counter CSS should be in the head
    DocIntentDocument doc = DocIntentDocument.create()
      .section()
      .paragraph('Text')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('data-docintent-counter="page"]::before'),
      'Counter CSS always emitted'
    );
    System.assert(
      html.contains('data-docintent-counter="pages"]::before'),
      'Counter CSS always emitted'
    );
  }

  // Orientation tests

  @IsTest
  static void testLandscape_swapsDimensionsAndEmitsKeyword() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter().landscape();

    System.assertEquals(
      '11in',
      setup.getPageWidth(),
      'Width should be 11in in landscape'
    );
    System.assertEquals(
      '8.5in',
      setup.getPageHeight(),
      'Height should be 8.5in in landscape'
    );
    System.assertEquals(
      'landscape',
      setup.getOrientation(),
      'Orientation should be landscape'
    );

    String css = setup.toPageCss();
    System.assert(
      css.contains('11in 8.5in'),
      'CSS size should contain swapped landscape dimensions'
    );
    System.assert(
      !css.contains('landscape'),
      'Flying Saucer CSS 2.1 — no orientation keyword in size rule'
    );
  }

  @IsTest
  static void testPortrait_explicitKeywordEmitted() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter().portrait();

    System.assertEquals(
      '8.5in',
      setup.getPageWidth(),
      'Width should remain 8.5in in portrait'
    );
    System.assertEquals(
      '11in',
      setup.getPageHeight(),
      'Height should remain 11in in portrait'
    );
    System.assertEquals(
      'portrait',
      setup.getOrientation(),
      'Orientation should be portrait'
    );

    String css = setup.toPageCss();
    System.assert(
      css.contains('8.5in 11in'),
      'CSS size should contain portrait dimensions'
    );
    System.assert(
      !css.contains('portrait'),
      'Flying Saucer CSS 2.1 — no orientation keyword in size rule'
    );
  }

  @IsTest
  static void testDefaultOrientation_noKeywordEmitted() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter();

    System.assertEquals(
      null,
      setup.getOrientation(),
      'No orientation set by default'
    );
    String css = setup.toPageCss();
    System.assert(
      !css.contains('landscape'),
      'No landscape keyword in default CSS'
    );
    System.assert(
      !css.contains('portrait'),
      'No portrait keyword in default CSS'
    );
  }

  @IsTest
  static void testA4Landscape_swapsDimensions() {
    DocIntentPageSetup setup = DocIntentPageSetup.a4().landscape();

    System.assertEquals(
      '11.69in',
      setup.getPageWidth(),
      'A4 landscape width should be 11.69in'
    );
    System.assertEquals(
      '8.27in',
      setup.getPageHeight(),
      'A4 landscape height should be 8.27in'
    );

    String css = setup.toPageCss();
    System.assert(
      css.contains('11.69in 8.27in'),
      'CSS size should contain swapped A4 landscape dimensions'
    );
    System.assert(
      !css.contains('landscape'),
      'Flying Saucer CSS 2.1 — no orientation keyword in size rule'
    );
  }

  @IsTest
  static void testLandscapeFollowedByPortrait_restoresDimensions() {
    DocIntentPageSetup setup = DocIntentPageSetup.letter()
      .landscape()
      .portrait();

    System.assertEquals(
      '8.5in',
      setup.getPageWidth(),
      'Portrait should restore width to 8.5in'
    );
    System.assertEquals(
      '11in',
      setup.getPageHeight(),
      'Portrait should restore height to 11in'
    );
    System.assertEquals('portrait', setup.getOrientation());
  }

  // Flying Saucer counter-in-running-element caveat

  @IsTest
  static void testBuildPageCounterContent_emptyForPlainHtml() {
    String result = DocIntentDocument.buildPageCounterContent(
      '<section><p>No counters here</p></section>'
    );
    System.assertEquals(
      '',
      result,
      'HTML without counter spans returns empty string'
    );
  }

  @IsTest
  static void testBuildPageCounterContent_emptyForNullOrBlank() {
    System.assertEquals(
      '',
      DocIntentDocument.buildPageCounterContent(null),
      'null returns empty'
    );
    System.assertEquals(
      '',
      DocIntentDocument.buildPageCounterContent(''),
      'blank returns empty'
    );
  }

  @IsTest
  static void testBuildPageCounterContent_pageCounterOnly() {
    String result = DocIntentDocument.buildPageCounterContent(
      '<section><p><span data-docintent-counter="page"></span></p></section>'
    );
    System.assertEquals(
      'counter(page)',
      result,
      'Single page counter span produces counter(page)'
    );
  }

  @IsTest
  static void testBuildPageCounterContent_pagesCounterOnly() {
    String result = DocIntentDocument.buildPageCounterContent(
      '<section><p><span data-docintent-counter="pages"></span></p></section>'
    );
    System.assertEquals(
      'counter(pages)',
      result,
      'Single pages counter span produces counter(pages)'
    );
  }

  @IsTest
  static void testBuildPageCounterContent_pageAndPagesWithText() {
    // Simulates "Page X of Y" rendered footer
    String result = DocIntentDocument.buildPageCounterContent(
      '<section><p>Page <span data-docintent-counter="page"></span>' +
      ' of <span data-docintent-counter="pages"></span></p></section>'
    );
    // Expect: "Page " counter(page) " of " counter(pages)
    System.assert(result.contains('counter(page)'), 'counter(page) present');
    System.assert(result.contains('counter(pages)'), 'counter(pages) present');
    System.assert(
      result.contains('"Page "'),
      'Surrounding text "Page " preserved'
    );
    System.assert(result.contains('" of "'), 'Separator text " of " preserved');
    // counter(page) must appear before counter(pages)
    System.assert(
      result.indexOf('counter(page)') < result.indexOf('counter(pages)'),
      'counter(page) precedes counter(pages)'
    );
  }

  @IsTest
  static void testBuildPageCounterContent_spanWithStyleAttribute() {
    // Counter span may carry style attributes; regex must still match
    String result = DocIntentDocument.buildPageCounterContent(
      '<p><span data-docintent-counter="page" style="font-size:10pt"></span></p>'
    );
    System.assertEquals(
      'counter(page)',
      result,
      'Style attribute on span does not break detection'
    );
  }

  @IsTest
  static void testFooterWithCounterSpan_usesMarginBoxNotRunningElement() {
    // Flying Saucer caveat: footer HTML with counter spans must emit
    // @page { @bottom-center { content: counter(page); } } and must NOT
    // use position:running() / content:element() which would freeze the counter.
    String footerWithCounter = '<section><p><span data-docintent-counter="page"></span></p></section>';

    DocIntentDocument doc = DocIntentDocument.create()
      .withFooter(footerWithCounter)
      .section()
      .paragraph('Body')
      .endSection();

    String html = doc.toHtml();

    System.assert(
      html.contains('@bottom-center{content:counter(page)'),
      '@page margin box with counter(page) emitted'
    );
    System.assert(
      !html.contains('running(docintent-footer)'),
      'position:running() must NOT be emitted for counter footer'
    );
    System.assert(
      !html.contains('element(docintent-footer)'),
      'content:element() must NOT be emitted for counter footer'
    );
    System.assert(
      !html.contains('id="docintent-footer"'),
      'Running body div must NOT be emitted for counter footer'
    );
  }

  @IsTest
  static void testHeaderWithCounterSpan_usesMarginBoxNotRunningElement() {
    String headerWithCounter = '<section><p>Page <span data-docintent-counter="page"></span></p></section>';

    DocIntentDocument doc = DocIntentDocument.create()
      .withHeader(headerWithCounter)
      .section()
      .paragraph('Body')
      .endSection();

    String html = doc.toHtml();

    System.assert(
      html.contains('@top-center{content:'),
      '@page @top-center margin box emitted'
    );
    System.assert(
      html.contains('counter(page)'),
      'counter(page) present in output'
    );
    System.assert(
      !html.contains('running(docintent-header)'),
      'position:running() must NOT be emitted for counter header'
    );
    System.assert(
      !html.contains('element(docintent-header)'),
      'content:element() must NOT be emitted for counter header'
    );
    System.assert(
      !html.contains('id="docintent-header"'),
      'Running body div must NOT be emitted for counter header'
    );
  }

  @IsTest
  static void testFooterWithoutCounterSpan_stillUsesRunningElement() {
    // Plain HTML footer (no counters) must keep the running element approach
    DocIntentDocument doc = DocIntentDocument.create()
      .withFooter('<p>Confidential</p>')
      .section()
      .paragraph('Body')
      .endSection();

    String html = doc.toHtml();

    System.assert(
      html.contains('running(docintent-footer)'),
      'Running element CSS emitted for plain footer'
    );
    System.assert(
      html.contains('element(docintent-footer)'),
      'content:element() emitted for plain footer'
    );
    System.assert(
      html.contains('id="docintent-footer"'),
      'Running div present in body for plain footer'
    );
  }

  // Preset — default margins

  @IsTest
  static void testA4Preset_defaultMargins() {
    DocIntentPageSetup setup = DocIntentPageSetup.a4();
    System.assertEquals('1in', setup.getMarginTop(), 'A4 default top margin');
    System.assertEquals(
      '1in',
      setup.getMarginRight(),
      'A4 default right margin'
    );
    System.assertEquals(
      '1in',
      setup.getMarginBottom(),
      'A4 default bottom margin'
    );
    System.assertEquals('1in', setup.getMarginLeft(), 'A4 default left margin');
  }

  @IsTest
  static void testLegalPreset_defaultMargins() {
    DocIntentPageSetup setup = DocIntentPageSetup.legal();
    System.assertEquals(
      '1in',
      setup.getMarginTop(),
      'Legal default top margin'
    );
    System.assertEquals(
      '1in',
      setup.getMarginRight(),
      'Legal default right margin'
    );
    System.assertEquals(
      '1in',
      setup.getMarginBottom(),
      'Legal default bottom margin'
    );
    System.assertEquals(
      '1in',
      setup.getMarginLeft(),
      'Legal default left margin'
    );
  }

  // CSS output — missing cases

  @IsTest
  static void testToPageCssLegal() {
    String css = DocIntentPageSetup.legal().toPageCss();
    System.assert(css.startsWith('@page{'), 'Must start with @page{');
    System.assert(css.contains('8.5in 14in'), 'Legal size in CSS');
    System.assert(css.contains('1in 1in 1in 1in'), 'Default margins in CSS');
  }

  @IsTest
  static void testToPageCssFourSideMargin() {
    String css = DocIntentPageSetup.letter()
      .margin('1in', '1.5in', '0.75in', '2in')
      .toPageCss();
    System.assert(
      css.contains('1in 1.5in 0.75in 2in'),
      'All four individual margins appear in CSS in TRBL order'
    );
  }

  @IsTest
  static void testToPageCssTwoSideMargin() {
    String css = DocIntentPageSetup.letter()
      .margin('0.5in', '1.25in')
      .toPageCss();
    System.assert(
      css.contains('0.5in 1.25in 0.5in 1.25in'),
      'Vertical/horizontal margin expands to TRBL in CSS'
    );
  }

  @IsTest
  static void testToPageCssLandscape_noOrientationKeyword() {
    String css = DocIntentPageSetup.letter().landscape().toPageCss();
    System.assert(css.contains('11in 8.5in'), 'Landscape dimensions in CSS');
    System.assert(!css.contains('landscape'), 'No orientation keyword emitted');
    System.assert(!css.contains('portrait'), 'No orientation keyword emitted');
  }

  // Orientation — missing matrix cases

  @IsTest
  static void testLegalLandscape_swapsDimensions() {
    DocIntentPageSetup setup = DocIntentPageSetup.legal().landscape();
    System.assertEquals('14in', setup.getPageWidth(), 'Legal landscape width');
    System.assertEquals(
      '8.5in',
      setup.getPageHeight(),
      'Legal landscape height'
    );
    System.assertEquals('landscape', setup.getOrientation());
    String css = setup.toPageCss();
    System.assert(
      css.contains('14in 8.5in'),
      'Legal landscape dimensions in CSS'
    );
    System.assert(!css.contains('landscape'), 'No orientation keyword in CSS');
  }

  @IsTest
  static void testA4LandscapeFollowedByPortrait_restoresDimensions() {
    DocIntentPageSetup setup = DocIntentPageSetup.a4().landscape().portrait();
    System.assertEquals(
      '8.27in',
      setup.getPageWidth(),
      'A4 portrait width restored'
    );
    System.assertEquals(
      '11.69in',
      setup.getPageHeight(),
      'A4 portrait height restored'
    );
    System.assertEquals('portrait', setup.getOrientation());
  }

  @IsTest
  static void testPortraitWithoutPriorLandscape_doesNotSwapDimensions() {
    // portrait() called on a fresh setup must not change dimensions
    DocIntentPageSetup setup = DocIntentPageSetup.letter().portrait();
    System.assertEquals('8.5in', setup.getPageWidth(), 'Width unchanged');
    System.assertEquals('11in', setup.getPageHeight(), 'Height unchanged');
    System.assertEquals('portrait', setup.getOrientation());
  }

  @IsTest
  static void testDoubleLandscape_throws() {
    try {
      DocIntentPageSetup.letter().landscape().landscape();
      System.assert(false, 'Should have thrown on second landscape() call');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('landscape()'),
        'Error message must mention landscape()'
      );
    }
  }

  @IsTest
  static void testDoublePortrait_throws() {
    try {
      DocIntentPageSetup.letter().portrait().portrait();
      System.assert(false, 'Should have thrown on second portrait() call');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('portrait()'),
        'Error message must mention portrait()'
      );
    }
  }

  // Page numbering

  @IsTest
  static void testPageNumberingDisabledByDefault() {
    String css = DocIntentPageSetup.letter().toPageCss();
    System.assert(
      !css.contains('@bottom-center'),
      'No margin box emitted when numbering disabled'
    );
    System.assert(
      !css.contains('@top-center'),
      'No margin box emitted when numbering disabled'
    );
    System.assert(
      !css.contains('counter(page)'),
      'No counter(page) in CSS when disabled'
    );
  }

  @IsTest
  static void testPageNumberingFooterCenter_formatPageXOfY() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'footer-center', 'page-x-of-y', 1)
      .toPageCss();
    System.assert(
      css.contains('@bottom-center'),
      '@bottom-center margin box emitted'
    );
    System.assert(css.contains('counter(page)'), 'counter(page) present');
    System.assert(css.contains('counter(pages)'), 'counter(pages) present');
    System.assert(css.contains('"Page "'), '"Page " prefix text present');
    System.assert(css.contains('" of "'), '" of " separator text present');
  }

  @IsTest
  static void testPageNumberingFooterLeft_format1() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'footer-left', '1', 1)
      .toPageCss();
    System.assert(
      css.contains('@bottom-left'),
      '@bottom-left margin box emitted'
    );
    System.assert(css.contains('counter(page)'), 'counter(page) present');
    System.assert(
      !css.contains('counter(pages)'),
      'counter(pages) absent for format "1"'
    );
    System.assert(!css.contains('"Page "'), 'No "Page" prefix for format "1"');
  }

  @IsTest
  static void testPageNumberingFooterRight_formatPageX() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'footer-right', 'page-x', 1)
      .toPageCss();
    System.assert(
      css.contains('@bottom-right'),
      '@bottom-right margin box emitted'
    );
    System.assert(css.contains('"Page "'), '"Page " prefix present');
    System.assert(
      !css.contains('counter(pages)'),
      'counter(pages) absent for format page-x'
    );
  }

  @IsTest
  static void testPageNumberingHeaderCenter_formatXOfY() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'header-center', 'x-of-y', 1)
      .toPageCss();
    System.assert(
      css.contains('@top-center'),
      '@top-center margin box emitted'
    );
    System.assert(css.contains('counter(page)'), 'counter(page) present');
    System.assert(css.contains('counter(pages)'), 'counter(pages) present');
    System.assert(
      css.contains('" / "'),
      '" / " separator present for x-of-y format'
    );
  }

  @IsTest
  static void testPageNumberingHeaderLeft_format1() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'header-left', '1', 1)
      .toPageCss();
    System.assert(css.contains('@top-left'), '@top-left margin box emitted');
    System.assert(css.contains('counter(page)'), 'counter(page) present');
  }

  @IsTest
  static void testPageNumberingHeaderRight_formatPageX() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'header-right', 'page-x', 1)
      .toPageCss();
    System.assert(css.contains('@top-right'), '@top-right margin box emitted');
    System.assert(css.contains('"Page "'), '"Page " prefix present');
  }

  @IsTest
  static void testPageNumberingEnabled_false_emitsNoMarginBox() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(false, 'footer-center', 'page-x-of-y', 1)
      .toPageCss();
    System.assert(
      !css.contains('@bottom-center'),
      'No margin box when enabled=false'
    );
  }

  @IsTest
  static void testPageNumberingNullEnabled_treatedAsFalse() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(null, 'footer-center', 'page-x-of-y', 1)
      .toPageCss();
    System.assert(
      !css.contains('@bottom-center'),
      'No margin box when enabled=null'
    );
  }

  @IsTest
  static void testPageNumberingBlankPosition_defaultsToFooterCenter() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, null, 'page-x-of-y', 1)
      .toPageCss();
    System.assert(
      css.contains('@bottom-center'),
      'Null position defaults to @bottom-center'
    );
  }

  @IsTest
  static void testPageNumberingBlankFormat_defaultsToPageXOfY() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'footer-center', null, 1)
      .toPageCss();
    System.assert(
      css.contains('"Page "'),
      'Null format defaults to page-x-of-y which includes "Page "'
    );
    System.assert(
      css.contains('"' + ' of ' + '"'),
      'Null format defaults to page-x-of-y which includes " of "'
    );
  }

  @IsTest
  static void testPageNumberingInDocument_cssEmitted() {
    DocIntentDocument doc = DocIntentDocument.create()
      .withPageSetup(
        DocIntentPageSetup.letter()
          .pageNumbering(true, 'footer-center', 'page-x-of-y', 1)
      )
      .section()
      .paragraph('Body text')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('@bottom-center'),
      '@bottom-center margin box in document HTML'
    );
    System.assert(
      html.contains('counter(page)'),
      'counter(page) in document HTML'
    );
    System.assert(
      html.contains('counter(pages)'),
      'counter(pages) in document HTML'
    );
  }

  @IsTest
  static void testCustomSizeLandscape() {
    // Tabloid (11×17 in) landscape
    DocIntentPageSetup setup = new DocIntentPageSetup()
      .size('11in', '17in')
      .landscape();
    System.assertEquals(
      '17in',
      setup.getPageWidth(),
      'Tabloid landscape width'
    );
    System.assertEquals(
      '11in',
      setup.getPageHeight(),
      'Tabloid landscape height'
    );
    System.assertEquals('landscape', setup.getOrientation());
    String css = setup.toPageCss();
    System.assert(
      css.contains('17in 11in'),
      'Tabloid landscape dimensions in CSS'
    );
  }

  // Integration — missing cases

  @IsTest
  static void testLegalLandscape_inDocument() {
    DocIntentDocument doc = DocIntentDocument.create()
      .withPageSetup(DocIntentPageSetup.legal().landscape())
      .section()
      .paragraph('Legal wide-format page')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('14in 8.5in'),
      'Legal landscape @page size in HTML'
    );
    // Verify the @page rule itself contains no orientation keyword
    Integer pageRuleStart = html.indexOf('@page{size:');
    Integer pageRuleEnd = html.indexOf('}', pageRuleStart);
    String pageRule = html.substring(pageRuleStart, pageRuleEnd);
    System.assert(
      !pageRule.contains('landscape'),
      'No orientation keyword in @page size rule'
    );
  }

  @IsTest
  static void testLetterLandscape_inDocument() {
    DocIntentDocument doc = DocIntentDocument.create()
      .withPageSetup(DocIntentPageSetup.letter().landscape())
      .section()
      .paragraph('Letter landscape')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('11in 8.5in'),
      'Letter landscape @page size in HTML'
    );
  }

  // Header + footer combined paths

  @IsTest
  static void testBothHeaderAndFooter_runningElementPaths() {
    // Both plain HTML — both use running element model
    DocIntentDocument doc = DocIntentDocument.create()
      .withHeader('<p>My Header</p>')
      .withFooter('<p>My Footer</p>')
      .section()
      .paragraph('Body')
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('running(docintent-header)'),
      'Header running CSS'
    );
    System.assert(
      html.contains('element(docintent-header)'),
      'Header element CSS'
    );
    System.assert(
      html.contains('running(docintent-footer)'),
      'Footer running CSS'
    );
    System.assert(
      html.contains('element(docintent-footer)'),
      'Footer element CSS'
    );
    System.assert(html.contains('My Header'), 'Header content present');
    System.assert(html.contains('My Footer'), 'Footer content present');
  }

  @IsTest
  static void testPlainHeader_CounterFooter_mixedPaths() {
    // Header: no counters → running element; footer: has counter → @page margin box
    String plainHeader = '<p>Acme Corp</p>';
    String counterFooter =
      '<p>Page <span data-docintent-counter="page"></span>' +
      ' of <span data-docintent-counter="pages"></span></p>';

    DocIntentDocument doc = DocIntentDocument.create()
      .withHeader(plainHeader)
      .withFooter(counterFooter)
      .section()
      .paragraph('Body')
      .endSection();

    String html = doc.toHtml();

    // Header takes the running element path
    System.assert(
      html.contains('running(docintent-header)'),
      'Header uses running element'
    );
    System.assert(
      html.contains('element(docintent-header)'),
      'Header margin box via element()'
    );

    // Footer takes the @page margin box path
    System.assert(
      html.contains('@bottom-center{content:'),
      'Footer uses @page @bottom-center'
    );
    System.assert(
      !html.contains('running(docintent-footer)'),
      'Footer must NOT use running element'
    );
    System.assert(html.contains('Acme Corp'), 'Header content present');
  }

  // Page number / page count with style argument

  @IsTest
  static void testPageNumberWithStyle_emitsStyledSpan() {
    DocIntentDocument doc = DocIntentDocument.create()
      .section()
      .pageNumber(new DocIntentStyle().bold().color('#FF0000'))
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('data-docintent-counter="page"'),
      'Page number span present'
    );
    // Bold and color should appear inline on the span
    System.assert(
      html.contains('font-weight') || html.contains('bold'),
      'Bold style on page number span'
    );
    System.assert(html.contains('#FF0000'), 'Color style on page number span');
  }

  @IsTest
  static void testPageCountWithStyle_emitsStyledSpan() {
    DocIntentDocument doc = DocIntentDocument.create()
      .section()
      .pageCount(new DocIntentStyle().fontSize('14px'))
      .endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('data-docintent-counter="pages"'),
      'Page count span present'
    );
    System.assert(html.contains('14px'), 'Font-size style on page count span');
  }

  @IsTest
  static void testPageNumberingStartFrom_greaterThan1_emitsCounterReset() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'footer-center', 'page-x-of-y', 3)
      .toPageCss();
    System.assert(
      css.contains('counter-reset:page 2'),
      'counter-reset emitted with startFrom - 1 when startFrom > 1'
    );
  }

  @IsTest
  static void testPageNumberingStartFrom1_noCounterReset() {
    String css = DocIntentPageSetup.letter()
      .pageNumbering(true, 'footer-center', 'page-x-of-y', 1)
      .toPageCss();
    System.assert(
      !css.contains('counter-reset'),
      'No counter-reset emitted when startFrom is 1'
    );
  }
}