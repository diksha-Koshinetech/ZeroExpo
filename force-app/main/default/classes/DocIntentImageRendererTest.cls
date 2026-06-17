@IsTest
private class DocIntentImageRendererTest {
  private static DocIntentRenderState stateInSection() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    return state;
  }

  @IsTest
  static void testRenderImage() {
    DocIntentRenderState state = stateInSection();

    DocIntentImageRenderer.render(
      state,
      'https://example.com/logo.png',
      'Logo',
      new DocIntentStyle().width('50%')
    );

    String html = state.buildHtml();
    System.assert(html.contains('<img'));
    System.assert(html.contains('src="https://example.com/logo.png"'));
    System.assert(html.contains('alt="Logo"'));
    System.assert(html.contains('width:50%'));
  }

  @IsTest
  static void testRenderImage_FailsWhenSrcBlank() {
    DocIntentRenderState state = stateInSection();

    try {
      DocIntentImageRenderer.render(state, '', null, null);
      System.assert(false, 'Should require src');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('non-empty src'));
    }
  }

  @IsTest
  static void testRenderImage_EscapesStyleAttributeValue() {
    DocIntentRenderState state = stateInSection();

    DocIntentImageRenderer.render(
      state,
      'https://example.com/logo.png',
      'Logo',
      new DocIntentStyle().set('font-family', 'A"B & C')
    );

    String html = state.buildHtml();
    System.assert(html.contains('font-family:A&quot;B &amp; C'));
  }

  @IsTest
  static void testRenderImage_StripsNewlinesFromSrc() {
    // A base64 data URI may contain embedded newlines (76-char line wrapping).
    // These must be stripped — NOT converted to <br/> — or the src is corrupt.
    DocIntentRenderState state = stateInSection();
    String srcWithNewlines = 'data:image/png;base64,ABC\nDEF\r\nGHI';

    DocIntentImageRenderer.render(state, srcWithNewlines, 'img', null);

    String html = state.buildHtml();
    // newlines must be gone
    System.assert(!html.contains('\n'), 'src must not contain newline');
    System.assert(!html.contains('<br/>'), 'src must not contain <br/> tag');
    // base64 content must be intact (joined)
    System.assert(
      html.contains('ABCDEFGHI'),
      'base64 data must be preserved without breaks'
    );
  }

  @IsTest
  static void testRenderImage_UsesBaseStyle_WhenCustomStyleNotProvided() {
    DocIntentRenderState state = stateInSection();

    DocIntentImageRenderer.render(
      state,
      'https://example.com/logo.png',
      'Logo',
      null
    );

    String html = state.buildHtml();
    System.assert(
      html.contains('class="zx-img"'),
      'Image must carry zx-img class (base border is in style block)'
    );
  }
}