@IsTest
private class DocIntentPrimitiveRendererTest {
  private static DocIntentRenderState stateInSection() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    return state;
  }

  @IsTest
  static void testPageBreakLineBreakDividerAndCaption() {
    DocIntentRenderState state = stateInSection();

    DocIntentPrimitiveRenderer.pageBreak(state);
    DocIntentPrimitiveRenderer.lineBreak(state);
    DocIntentPrimitiveRenderer.divider(state);
    DocIntentPrimitiveRenderer.caption(state, 'Figure 1', null);

    String html = state.buildHtml();
    System.assert(html.contains('page-break-before:always'));
    System.assert(html.contains('<br />'));
    System.assert(html.contains('<hr />'));
    System.assert(html.contains('<figcaption>Figure 1</figcaption>'));
  }

  @IsTest
  static void testLinkWithTarget() {
    DocIntentRenderState state = stateInSection();

    DocIntentPrimitiveRenderer.link(
      state,
      'Open',
      'https://example.com',
      '_blank',
      null
    );

    String html = state.buildHtml();
    System.assert(html.contains('href="https://example.com"'));
    System.assert(html.contains('target="_blank"'));
    System.assert(html.contains('>Open</a>'));
  }

  @IsTest
  static void testLinkWithoutTarget() {
    DocIntentRenderState state = stateInSection();

    DocIntentPrimitiveRenderer.link(
      state,
      'Open',
      'https://example.com',
      null,
      null
    );

    String html = state.buildHtml();
    System.assert(html.contains('href="https://example.com"'));
    System.assert(!html.contains('target='));
  }

  @IsTest
  static void testLinkEscapesContent() {
    DocIntentRenderState state = stateInSection();

    DocIntentPrimitiveRenderer.link(
      state,
      '<Click>',
      'https://example.com?a=1&b=2',
      new DocIntentStyle().color('blue')
    );

    String html = state.buildHtml();
    System.assert(html.contains('<a href="https://example.com?a=1&amp;b=2"'));
    System.assert(html.contains('&lt;Click&gt;'));
    System.assert(html.contains('color:blue'));
  }

  @IsTest
  static void testLinkEscapesStyleAttributeValue() {
    DocIntentRenderState state = stateInSection();

    DocIntentPrimitiveRenderer.link(
      state,
      'Read',
      'https://example.com',
      new DocIntentStyle().set('font-family', 'A"B & C')
    );

    String html = state.buildHtml();
    System.assert(html.contains('font-family:A&quot;B &amp; C'));
  }

  @IsTest
  static void testLink_UsesBaseStyle_WhenCustomStyleNotProvided() {
    DocIntentRenderState state = stateInSection();

    DocIntentPrimitiveRenderer.link(state, 'Read', 'https://example.com', null);

    // Base styles are applied via CSS class, not inline — check the anchor tag uses zx-link
    String html = state.buildHtml();
    System.assert(
      html.contains('class="zx-link"'),
      'Link must use zx-link CSS class from link.base'
    );
    // Verify the style block emits the link.base properties for the zx-link class
    String styleBlock = state.buildStyleBlock();
    System.assert(
      styleBlock.contains('text-decoration:underline'),
      'Link must inherit underline from link.base via style block'
    );
    System.assert(
      styleBlock.contains('color:#2563eb'),
      'Link must inherit color from link.base via style block'
    );
  }
}