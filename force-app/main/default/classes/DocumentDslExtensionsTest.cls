@IsTest
private class DocumentDslExtensionsTest {
  @IsTest
  static void testImageListsLayoutAndPrimitives_HappyPath() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc
      .section()
      .layout()
      .fragment(6)
      .image('https://example.com/logo.png', 'logo', new DocIntentStyle())
      .endFragment()
      .fragmentWidth('50%')
      .ul()
      .li()
      .text('Item A')
      .endLi()
      .endUl()
      .lineBreak()
      .link('More info', 'https://example.com')
      .caption('Figure A')
      .divider()
      .pageBreak()
      .endFragment()
      .endLayout()
      .endSection();

    String html = doc.toHtml();
    System.assert(html.contains('<img'));
    System.assert(html.contains('<ul'));
    System.assert(html.contains('<li'));
    System.assert(html.contains('display:table-cell'));
    System.assert(html.contains('<a href="https://example.com"'));
    System.assert(html.contains('<figcaption>Figure A</figcaption>'));
    System.assert(html.contains('<hr />'));
    System.assert(html.contains('page-break-before:always'));
  }

  @IsTest
  static void testListDepthFailsAt4() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.section().ul().li().ul().li().ul().li().ul();
      System.assert(false, 'Should fail at depth 4');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('max depth'));
    }
  }

  @IsTest
  static void testNestedLayoutFailsFast() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.section().layout().fragment(6).layout();
      System.assert(false, 'Nested layout should fail');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('layout()'));
      System.assert(e.getMessage().contains('SECTION'));
      System.assert(e.getMessage().contains('FRAGMENT'));
    }
  }

  @IsTest
  static void testInvalidFragmentWidthFails() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.section().layout().fragmentWidth('30px');
      System.assert(false, 'Non-percent width should fail');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('percentage value'));
    }
  }

  @IsTest
  static void testPrimitiveMethodsFailAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.builtDoc();

    try {
      doc.pageBreak();
      System.assert(false, 'Expected fail after build');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('pageBreak()'));
    }

    try {
      doc.link('a', 'https://example.com');
      System.assert(false, 'Expected fail after build');
    } catch (DocIntentRenderException e2) {
      System.assert(e2.getMessage().contains('link()'));
    }
  }

  @IsTest
  static void testLiFailsOutsideList() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.section().li();
      System.assert(false, 'li() must fail outside ul/ol');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('li()'));
    }
  }

  @IsTest
  static void testParagraphHeadingAndTextWorkInsideFragment() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc
      .section()
      .layout()
      .fragment(6)
      .paragraph('Paragraph in grid')
      .heading('Heading in grid')
      .text('Inline text in grid')
      .endFragment()
      .endLayout()
      .endSection();

    String html = doc.toHtml();
    System.assert(html.contains('<p'));
    System.assert(html.contains('Paragraph in grid'));
    System.assert(html.contains('<h1'));
    System.assert(html.contains('Heading in grid'));
    System.assert(html.contains('Inline text in grid'));
  }

  @IsTest
  static void testImageFailsInsideListItem() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc
        .section()
        .ul()
        .li()
        .image('https://example.com/logo.png', 'x', new DocIntentStyle());
      System.assert(false, 'image() must fail in LIST_ITEM context');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('image()'));
      System.assert(e.getMessage().contains('LIST_ITEM'));
    }
  }

  @IsTest
  static void testLinkFailsWithBlankHref() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.section().link('Open', '');
      System.assert(false, 'link() must fail on empty href');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('non-empty href'));
    }
  }
}