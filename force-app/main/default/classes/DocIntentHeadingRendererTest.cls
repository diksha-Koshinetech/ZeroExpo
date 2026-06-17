@IsTest
private class DocIntentHeadingRendererTest {
  private static DocIntentRenderState buildState() {
    return new DocIntentRenderState(new DocIntentDefaultBaseStyles());
  }

  // ===== Tag generation = ====

  @IsTest
  static void testRender_H1_ProducesH1Tag() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'Title', DocIntentHeadingLevel.H1);
    String html = state.buildHtml();

    System.assert(html.contains('<h1'), 'Must produce h1 tag');
    System.assert(html.contains('</h1>'), 'Must close h1 tag');
    System.assert(html.contains('Title'), 'Must contain heading text');
  }

  @IsTest
  static void testRender_H2_ProducesH2Tag() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'Sub', DocIntentHeadingLevel.H2);
    String html = state.buildHtml();

    System.assert(html.contains('<h2'), 'Must produce h2 tag');
    System.assert(html.contains('</h2>'), 'Must close h2 tag');
  }

  @IsTest
  static void testRender_H3_ProducesH3Tag() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'H3', DocIntentHeadingLevel.H3);
    String html = state.buildHtml();

    System.assert(html.contains('<h3'), 'Must produce h3 tag');
    System.assert(html.contains('</h3>'), 'Must close h3 tag');
  }

  @IsTest
  static void testRender_H4_ProducesH4Tag() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'H4', DocIntentHeadingLevel.H4);
    String html = state.buildHtml();

    System.assert(html.contains('<h4'), 'Must produce h4 tag');
    System.assert(html.contains('</h4>'), 'Must close h4 tag');
  }

  @IsTest
  static void testRender_H5_ProducesH5Tag() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'H5', DocIntentHeadingLevel.H5);
    String html = state.buildHtml();

    System.assert(html.contains('<h5'), 'Must produce h5 tag');
    System.assert(html.contains('</h5>'), 'Must close h5 tag');
  }

  @IsTest
  static void testRender_H6_ProducesH6Tag() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'H6', DocIntentHeadingLevel.H6);
    String html = state.buildHtml();

    System.assert(html.contains('<h6'), 'Must produce h6 tag');
    System.assert(html.contains('</h6>'), 'Must close h6 tag');
  }

  // ===== Content escaping =====

  @IsTest
  static void testRender_EscapesSpecialCharacters() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, '<H&M>', DocIntentHeadingLevel.H1);
    String html = state.buildHtml();

    System.assert(!html.contains('<H&M>'), 'Must not contain unescaped value');
    System.assert(html.contains('&lt;'), 'Must escape <');
    System.assert(html.contains('&gt;'), 'Must escape >');
    System.assert(html.contains('&amp;'), 'Must escape &');
  }

  @IsTest
  static void testRender_NullValue_ProducesEmptyContent() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, null, DocIntentHeadingLevel.H1);
    String html = state.buildHtml();

    System.assert(
      html.contains('<h1'),
      'Must produce h1 tag even with null value'
    );
    System.assert(html.contains('</h1>'), 'Must close h1 tag with null value');
  }

  // ===== Custom style override =====

  @IsTest
  static void testRender_WithCustomStyle_AppliesStyle() {
    DocIntentRenderState state = buildState();
    DocIntentStyle custom = new DocIntentStyle().set('color', 'blue');
    DocIntentHeadingRenderer.render(
      state,
      'Styled',
      DocIntentHeadingLevel.H1,
      custom
    );
    String html = state.buildHtml();

    System.assert(html.contains('<h1'), 'Must produce h1 tag');
    System.assert(html.contains('color:blue'), 'Must apply custom color style');
    System.assert(
      html.contains('class="zx-h1"'),
      'Must carry zx-h1 class even with override'
    );
    System.assert(html.contains('Styled'), 'Must contain heading text');
  }

  // ===== Default style applied =====

  @IsTest
  static void testRender_H1DefaultStyle_IncludesFontSize() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'Big', DocIntentHeadingLevel.H1);
    String html = state.buildHtml();

    System.assert(
      html.contains('class="zx-h1"'),
      'Default H1 must carry zx-h1 class (base font-size is in style block)'
    );
  }

  @IsTest
  static void testRender_H1DefaultStyle_IncludesBold() {
    DocIntentRenderState state = buildState();
    DocIntentHeadingRenderer.render(state, 'Bold', DocIntentHeadingLevel.H1);
    String html = state.buildHtml();

    System.assert(
      html.contains('class="zx-h1"'),
      'Default H1 must carry zx-h1 class (bold is applied via style block)'
    );
  }
}