@IsTest
private class DocIntentLayoutRendererTest {
  private static DocIntentRenderState stateInSection() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    return state;
  }

  @IsTest
  static void testOpenAndCloseLayoutFragment() {
    DocIntentRenderState state = stateInSection();

    DocIntentLayoutRenderer.openLayout(state);
    DocIntentLayoutRenderer.openFragment(state, '40%');
    DocIntentLayoutRenderer.closeFragment(state);
    DocIntentLayoutRenderer.closeLayout(state);

    String html = state.buildHtml();
    System.assert(html.contains('display:table'));
    System.assert(html.contains('display:table-cell'));
    System.assert(html.contains('width:40%'));
    System.assertEquals(DocIntentNodeType.SECTION, state.peekStack());
  }

  @IsTest
  static void testOpenFragmentWidth_ValidPercent() {
    DocIntentRenderState state = stateInSection();

    DocIntentLayoutRenderer.openLayout(state);
    DocIntentLayoutRenderer.openFragment(state, '33%', 'fragmentWidth()');
    DocIntentLayoutRenderer.closeFragment(state);
    DocIntentLayoutRenderer.closeLayout(state);

    String html = state.buildHtml();
    System.assert(html.contains('width:33%'));
    System.assert(html.contains('display:table-cell'));
  }

  @IsTest
  static void testOpenFragment_FailsOnInvalidWidth() {
    DocIntentRenderState state = stateInSection();
    DocIntentLayoutRenderer.openLayout(state);

    try {
      DocIntentLayoutRenderer.openFragment(state, '40px');
      System.assert(false, 'Should require % width');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('percentage value'));
    }
  }

  @IsTest
  static void testOpenFragment_FailsOutsideLayout() {
    DocIntentRenderState state = stateInSection();

    try {
      DocIntentLayoutRenderer.openFragment(state, '50%');
      System.assert(false, 'fragment must fail outside layout context');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('fragment()'));
      System.assert(e.getMessage().contains('LAYOUT'));
    }
  }
}