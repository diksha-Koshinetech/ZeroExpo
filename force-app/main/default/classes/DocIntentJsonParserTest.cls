/**
 * Test class for DocIntentJsonParser
 */
@isTest
private class DocIntentJsonParserTest {
  @isTest
  static void testSimpleHeading() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"heading","value":"Test Heading","level":"H1"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Test Heading'));
  }

  @isTest
  static void testParagraph() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"paragraph","value":"Test paragraph text"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Test paragraph text'));
  }

  @isTest
  static void testParagraphInlineLinkPlaceholderRendersAnchor() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"paragraph","value":"Click here [ApplyHere] to apply","inlineLinks":[{"key":"ApplyHere","label":"Apply now","url":"https://example.com/apply"}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Click here '));
    System.assert(html.contains(' to apply'));
    System.assert(html.contains('<a href="https://example.com/apply"'));
    System.assert(html.contains('target="_blank"'));
    System.assert(html.contains('Apply now</a>'));
  }

  @isTest
  static void testParagraphInlineLinkPlaceholderWithoutUrlRendersLabelOnly() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"paragraph","value":"Click [ApplyHere] now","inlineLinks":[{"key":"ApplyHere","label":"Apply now","url":""}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Apply now'));
    System.assert(!html.contains('href='));
  }

  @isTest
  static void testHeadingInlineLinkPlaceholderRendersAnchor() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"heading","level":"H2","value":"Read [DocsLink]","inlineLinks":[{"key":"DocsLink","label":"Documentation","url":"https://example.com/docs"}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<h2'));
    System.assert(html.contains('<a href="https://example.com/docs"'));
    System.assert(html.contains('Documentation</a>'));
  }

  @isTest
  static void testInlineTextPlaceholderRendersAnchor() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"text","value":"Go to [ApplyHere]","inlineLinks":[{"key":"ApplyHere","label":"Apply Now","url":"https://example.com/apply"}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<a href="https://example.com/apply"'));
    System.assert(html.contains('Apply Now</a>'));
  }

  @isTest
  static void testParagraphInlineFormattingMarkersRender() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"paragraph","value":"This is **bold**, *italic*, ++underlined++, and ~~struck~~"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('<strong>bold</strong>'));
    System.assert(html.contains('<em>italic</em>'));
    System.assert(html.contains('<u>underlined</u>'));
    System.assert(html.contains('<s>struck</s>'));
  }

  @isTest
  static void testHeadingInlineFormattingMarkersRender() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"heading","level":"H1","value":"Title __bold__ and _italic_"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('<strong>bold</strong>'));
    System.assert(html.contains('<em>italic</em>'));
  }

  @isTest
  static void testInlineTextFormattingPreservesLinksAndEscaping() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"text","value":"Go to [ApplyHere] with **<safe>** {{Account.Name}}","inlineLinks":[{"key":"ApplyHere","label":"Apply Now","url":"https://example.com/apply"}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('<a href="https://example.com/apply"'));
    System.assert(html.contains('Apply Now</a>'));
    System.assert(html.contains('<strong>&lt;safe&gt;</strong>'));
    System.assert(html.contains('{{Account.Name}}'));
  }

  @isTest
  static void testInlineLinkPlaceholderCanBeBold() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"paragraph","value":"New paragraph text **[ApplyHere]**","inlineLinks":[{"key":"ApplyHere","label":"Apply Now","url":"https://example.com/apply"}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('<strong><a href="https://example.com/apply"'));
    System.assert(html.contains('Apply Now</a></strong>'));
    System.assert(!html.contains('**Apply Now**'));
  }

  @isTest
  static void testImage() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"image","value":"https://example.com/logo.png","alt":"","style":{"width":"120px"}}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<img'));
    System.assert(html.contains('https://example.com/logo.png'));
    System.assert(
      html.contains('alt=""'),
      'Image node must render an alt attribute in HTML output'
    );
  }

  @isTest
  static void testLink() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"link","value":"Visit site","href":"https://example.com"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<a href="https://example.com"'));
    System.assert(html.contains('Visit site'));
  }

  @isTest
  static void testLineBreak() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"text","value":"Before"},{"type":"lineBreak"},{"type":"text","value":"After"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Before'));
    System.assert(html.contains('<br />'));
    System.assert(html.contains('After'));
  }

  @isTest
  static void testPageBreak() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"text","value":"Before"},{"type":"pageBreak"},{"type":"text","value":"After"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('page-break-before:always'));
    System.assert(html.contains('Before'));
    System.assert(html.contains('After'));
  }

  @isTest
  static void testListShorthand() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"list","listType":"ul","items":["First item","Second item"]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<ul'));
    System.assert(html.contains('<li'));
    System.assert(html.contains('First item'));
    System.assert(html.contains('Second item'));
  }

  @isTest
  static void testNativeListNodes() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"ol","children":[{"type":"li","value":"Step 1"},{"type":"li","value":"Step 2"}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<ol'));
    System.assert(html.contains('<li'));
    System.assert(html.contains('Step 1'));
    System.assert(html.contains('Step 2'));
  }

  @isTest
  static void testNestedListShorthand() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"list","listType":"ol-decimal","items":[{"text":"Rajesh Jadhav","children":[{"text":"Hello"},{"text":"hello"}]},{"text":"Yogesh Jadhav"}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<ol'));
    System.assert(html.contains('Rajesh Jadhav'));
    System.assert(html.contains('Yogesh Jadhav'));
    System.assert(html.contains('Hello'));
    System.assert(html.contains('hello'));
  }

  @isTest
  static void testNestedListChildTypeOverride() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"list","listType":"ul","items":[{"text":"Rajesh Jadhav","childListType":"ol-decimal","children":[{"text":"Hello"}]}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<ul'));
    System.assert(html.contains('<ol'));
    System.assert(
      html.indexOf('<ul') < html.indexOf('<ol'),
      'Nested childListType override should render ordered list inside parent unordered list'
    );
    System.assert(html.contains('Rajesh Jadhav'));
    System.assert(html.contains('Hello'));
  }

  @isTest
  static void testNestedListDefaultChildTypeOverride() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"list","listType":"ul","defaultChildListType":"ol-decimal","items":[{"text":"Parent","children":[{"text":"Child 1"},{"text":"Child 2"}]}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<ul'));
    System.assert(html.contains('<ol'));
    System.assert(
      html.indexOf('<ul') < html.indexOf('<ol'),
      'defaultChildListType should apply to nested children when item-level childListType is not set'
    );
    System.assert(html.contains('Parent'));
    System.assert(html.contains('Child 1'));
    System.assert(html.contains('Child 2'));
  }

  @isTest
  static void testNestedListOrderedStyleVariants() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"list","listType":"ol-upper-alpha","items":[{"text":"Rajesh Jadhav","childListType":"ol-lower-roman","children":[{"text":"Rajesh"}]}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('<ol'), 'Should render ordered list tags');
    System.assert(
      html.contains('list-style-type:upper-alpha'),
      'Parent ordered variant must be preserved'
    );
    System.assert(
      html.contains('list-style-type:lower-roman'),
      'Child ordered variant must be preserved'
    );
    System.assert(html.contains('Rajesh Jadhav'));
    System.assert(html.contains('Rajesh'));
  }

  @isTest
  static void testSectionWithChildren() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"paragraph","value":"Child paragraph"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Child paragraph'));
  }

  @isTest
  static void testTable() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"table","children":[{"type":"row","children":[{"type":"cell","value":"Cell 1"},{"type":"cell","value":"Cell 2"}]}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Cell 1'));
    System.assert(html.contains('Cell 2'));
    System.assert(
      html.contains('.zx-table td'),
      'Style block must contain .zx-table td rule for cell borders'
    );
    System.assert(
      html.contains('background-color:#f3f4f6'),
      'Header row must receive default background when not explicitly set'
    );
  }

  @isTest
  static void testStyled() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"heading","value":"Styled Heading","level":"H1","style":{"color":"#FF0000","font-size":"24px"}}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Styled Heading'));
  }

  @isTest
  static void testWithBaseStyles() {
    String jsonSchema = '{"baseStyles":{"heading.H1":{"color":"#0176D3","bold":true}},"nodes":[{"type":"section","children":[{"type":"heading","value":"Base Styled","level":"H1"}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Base Styled'));
  }

  @isTest
  static void testJsonToPdf() {
    String jsonSchema = '{"nodes":[{"type":"section","children":[{"type":"heading","value":"PDF Test","level":"H1"}]}]}';

    Test.startTest();
    String base64Pdf = DocIntentJsonParser.jsonToPdf(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, base64Pdf);
    System.assert(base64Pdf.length() > 0);

    // Verify it's valid base64 by decoding
    Blob pdfBlob = EncodingUtil.base64Decode(base64Pdf);
    System.assert(pdfBlob.size() > 0);
  }

  @isTest
  static void testComplexDocument() {
    String jsonSchema =
      '{' +
      '"baseStyles":{' +
      '"document.base":{"font-family":"Arial","font-size":"11px"},' +
      '"heading.H1":{"font-size":"24px","bold":true}' +
      '},' +
      '"nodes":[' +
      '{"type":"section","children":[{"type":"heading","value":"Invoice","level":"H1"}]},' +
      '{"type":"section","style":{"padding":"20px"},"children":[' +
      '{"type":"paragraph","value":"Invoice details"},' +
      '{"type":"table","children":[' +
      '{"type":"row","children":[' +
      '{"type":"cell","value":"Item"},' +
      '{"type":"cell","value":"Price"}' +
      ']},' +
      '{"type":"row","children":[' +
      '{"type":"cell","value":"Product A"},' +
      '{"type":"cell","value":"$100"}' +
      ']}' +
      ']}' +
      ']}' +
      ']' +
      '}';

    Test.startTest();
    DocIntentDocument doc = DocIntentJsonParser.jsonToDocument(jsonSchema);
    String html = doc.toHtml();
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Invoice'));
    System.assert(html.contains('Product A'));
  }

  @isTest
  static void testDeeplyNestedSections() {
    // Test iterative processing handles deep nesting without heap issues
    String jsonStart = '{"nodes":[';
    String jsonEnd = ']}';
    String nested = '';

    // Create nested sections - each section contains a paragraph and the next section
    for (Integer i = 0; i < 50; i++) {
      nested += '{"type":"section","children":[';
      nested += '{"type":"paragraph","value":"Level ' + i + '"}';
      if (i < 49) {
        nested += ',';
      }
    }

    // Close all sections
    for (Integer i = 0; i < 50; i++) {
      nested += ']}';
    }

    String deepJson = jsonStart + nested + jsonEnd;

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(deepJson);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(html.contains('Level 0'), 'Should contain first level');
    System.assert(html.contains('Level 49'), 'Should contain deepest level');
  }

  @isTest
  static void testSavePdfToRecordAndListAttachments() {
    Account accountRecord = new Account(Name = 'Acme Pdf Test');
    insert accountRecord;

    String base64Pdf = EncodingUtil.base64Encode(
      Blob.valueOf('%PDF-1.4 test pdf bytes')
    );

    Test.startTest();
    DocIntentJsonParser.PdfAttachmentLink savedLink = DocIntentJsonParser.savePdfToRecord(
      accountRecord.Id,
      'Account_Preview.pdf',
      base64Pdf
    );
    List<DocIntentJsonParser.PdfAttachmentLink> links = DocIntentJsonParser.getRecordPdfAttachments(
      accountRecord.Id
    );
    Test.stopTest();

    System.assertNotEquals(null, savedLink);
    System.assertEquals('Account_Preview.pdf', savedLink.fileName);
    System.assertNotEquals(null, savedLink.contentDocumentId);
    System.assert(
      savedLink.downloadUrl.contains('/sfc/servlet.shepherd/document/download/')
    );

    System.assertEquals(1, links.size());
    System.assertEquals(
      savedLink.contentDocumentId,
      links[0].contentDocumentId
    );
    System.assertEquals('Account_Preview.pdf', links[0].fileName);
  }

  @isTest
  static void testTableShowHeaderFalseSkipsHeaderRow() {
    String jsonSchema =
      '{"nodes":[{"type":"section","children":[' +
      '{"type":"table","headerConfig":{"showHeader":false},"children":[' +
      '{"type":"row","children":[{"type":"cell","value":"Header Cell"}]},' +
      '{"type":"row","children":[{"type":"cell","value":"Body Cell"}]}' +
      ']}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(
      !html.contains('Header Cell'),
      'Header row must be excluded when showHeader is false'
    );
    System.assert(
      html.contains('Body Cell'),
      'Body rows must still render when header is hidden'
    );
  }

  @isTest
  static void testTableHeaderConfigCustomBgColor() {
    String jsonSchema =
      '{"nodes":[{"type":"section","children":[' +
      '{"type":"table","headerConfig":{"bgColor":"#ff0000"},"children":[' +
      '{"type":"row","children":[{"type":"cell","value":"H1"}]},' +
      '{"type":"row","children":[{"type":"cell","value":"B1"}]}' +
      ']}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(
      html.contains('background-color:#ff0000'),
      'Custom bgColor from headerConfig must override the default header background'
    );
    System.assert(
      !html.contains('background-color:#f3f4f6'),
      'Default background must not appear when a custom bgColor is configured'
    );
  }

  @isTest
  static void testTableHeaderConfigFontWeightAndAlign() {
    String jsonSchema =
      '{"nodes":[{"type":"section","children":[' +
      '{"type":"table","headerConfig":{"fontWeight":"normal","hAlign":"left","vAlign":"top"},"children":[' +
      '{"type":"row","children":[{"type":"cell","value":"H1"}]},' +
      '{"type":"row","children":[{"type":"cell","value":"B1"}]}' +
      ']}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, html);
    System.assert(
      html.contains('font-weight:normal'),
      'Custom fontWeight from headerConfig must be applied to the header row'
    );
    System.assert(
      html.contains('text-align:left'),
      'Custom hAlign from headerConfig must be applied as text-align'
    );
    System.assert(
      html.contains('vertical-align:top'),
      'Custom vAlign from headerConfig must be applied as vertical-align'
    );
  }

  @isTest
  static void testTableShowHeaderFalsePdf() {
    String jsonSchema =
      '{"nodes":[{"type":"section","children":[' +
      '{"type":"table","headerConfig":{"showHeader":false},"children":[' +
      '{"type":"row","children":[{"type":"cell","value":"Header"}]},' +
      '{"type":"row","children":[{"type":"cell","value":"Body"}]}' +
      ']}]}]}';

    Test.startTest();
    String base64Pdf = DocIntentJsonParser.jsonToPdf(jsonSchema);
    Test.stopTest();

    System.assertNotEquals(null, base64Pdf);
    Blob pdfBlob = EncodingUtil.base64Decode(base64Pdf);
    System.assert(
      pdfBlob.size() > 0,
      'PDF must be generated without error when table header is hidden'
    );
  }

  // ===== _css pre-computed fast path tests =====

  @isTest
  static void testParagraph_WithPrecomputedCss_UsedInsteadOfStyleParsing() {
    // _css field bypasses parseStyle() — the resulting HTML must include the
    // pre-computed css as an override inline style on the paragraph element.
    String jsonSchema =
      '{"nodes":[{"type":"section","children":[' +
      '{"type":"paragraph","value":"Hello","_css":"color:red;font-size:14px"}' +
      ']}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('Hello'), 'Paragraph value must be rendered');
    System.assert(
      html.contains('color:red'),
      'Pre-computed CSS color must appear in output'
    );
    System.assert(
      html.contains('font-size:14px'),
      'Pre-computed CSS font-size must appear in output'
    );
  }

  @isTest
  static void testHeading_WithPrecomputedCss_UsedInsteadOfStyleParsing() {
    String jsonSchema =
      '{"nodes":[{"type":"section","children":[' +
      '{"type":"heading","level":"H2","value":"Title","_css":"color:navy"}' +
      ']}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('<h2'), 'Heading tag must be rendered');
    System.assert(html.contains('Title'), 'Heading value must be rendered');
    System.assert(
      html.contains('color:navy'),
      'Pre-computed CSS must appear as override inline style'
    );
  }

  @isTest
  static void testCell_WithPrecomputedCss_UsedInsteadOfStyleParsing() {
    String jsonSchema =
      '{"nodes":[{"type":"section","children":[' +
      '{"type":"table","children":[' +
      '{"type":"row","children":[' +
      '{"type":"cell","value":"Data","_css":"background-color:#eee"}' +
      ']}]}]}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('<td'), 'Cell must render td tag');
    System.assert(html.contains('Data'), 'Cell value must be rendered');
    System.assert(
      html.contains('background-color:#eee'),
      'Pre-computed CSS background-color must appear in output'
    );
  }

  @isTest
  static void testSection_WithPrecomputedCss_UsedInsteadOfStyleParsing() {
    String jsonSchema =
      '{"nodes":[{"type":"section","_css":"padding:10px","children":[' +
      '{"type":"paragraph","value":"Padded"}' +
      ']}]}';

    Test.startTest();
    String html = DocIntentJsonParser.jsonToHtml(jsonSchema);
    Test.stopTest();

    System.assert(html.contains('Padded'), 'Section content must be rendered');
    System.assert(
      html.contains('padding:10px'),
      'Pre-computed CSS padding must appear on section element'
    );
  }
}