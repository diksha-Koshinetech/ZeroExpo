@IsTest
private class DocIntentListRendererTest {
  private static DocIntentRenderState stateInSection() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    return state;
  }

  @IsTest
  static void testOpenAndCloseUl() {
    DocIntentRenderState state = stateInSection();
    DocIntentListRenderer.openUl(state);
    DocIntentListRenderer.closeUl(state);
    String html = state.buildHtml();

    System.assert(html.contains('<ul'));
    System.assert(html.contains('</ul>'));
    System.assertEquals(DocIntentNodeType.SECTION, state.peekStack());
  }

  @IsTest
  static void testListBaseStyles_AppliedToUlAndLi() {
    DocIntentRenderState state = stateInSection();

    DocIntentListRenderer.openUl(state);
    DocIntentListRenderer.openLi(state);
    DocIntentListRenderer.closeLi(state);
    DocIntentListRenderer.closeUl(state);

    String html = state.buildHtml();
    System.assert(
      html.contains('class="zx-ul"'),
      'ul must carry zx-ul class (base padding is in style block)'
    );
    System.assert(
      html.contains('class="zx-li"'),
      'li must carry zx-li class (base margin is in style block)'
    );
  }

  @IsTest
  static void testLiOutsideListFails() {
    DocIntentRenderState state = stateInSection();

    try {
      DocIntentListRenderer.openLi(state);
      System.assert(false, 'Should fail outside ul/ol');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('li()'));
    }
  }

  @IsTest
  static void testNestingDepthFailsAt4() {
    DocIntentRenderState state = stateInSection();

    DocIntentListRenderer.openUl(state); // 1
    DocIntentListRenderer.openLi(state);
    DocIntentListRenderer.openUl(state); // 2
    DocIntentListRenderer.openLi(state);
    DocIntentListRenderer.openUl(state); // 3
    DocIntentListRenderer.openLi(state);

    try {
      DocIntentListRenderer.openUl(state); // 4
      System.assert(false, 'Should fail at depth 4');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('max depth'));
    }
  }

  @IsTest
  static void testOpenUlFailsInDocumentContext() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.pushNode(DocIntentNodeType.DOCUMENT);

    try {
      DocIntentListRenderer.openUl(state);
      System.assert(false, 'ul() must fail in DOCUMENT context');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('ul()'));
      System.assert(e.getMessage().contains('DOCUMENT'));
    }
  }
}