public class DocIntentListRenderer {
  public static void openUl(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanOpenUl(
      state.peekStackOrDocument(),
      state.nextListDepth(),
      state.maxListDepth()
    );
    state.addOpenTag('ul', state.getStyleClass('list.ul'), null);
    state.pushNode(DocIntentNodeType.LIST_UL);
    state.incrementListDepth();
  }

  public static void closeUl(DocIntentRenderState state) {
    state.popNode(DocIntentNodeType.LIST_UL);
    state.add('</ul>');
    state.decrementListDepth();
  }

  public static void openOl(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanOpenOl(
      state.peekStackOrDocument(),
      state.nextListDepth(),
      state.maxListDepth()
    );
    state.addOpenTag('ol', state.getStyleClass('list.ol'), null);
    state.pushNode(DocIntentNodeType.LIST_OL);
    state.incrementListDepth();
  }

  public static void closeOl(DocIntentRenderState state) {
    state.popNode(DocIntentNodeType.LIST_OL);
    state.add('</ol>');
    state.decrementListDepth();
  }

  public static void openLi(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanOpenLi(state.peekStackOrDocument());
    state.addOpenTag('li', state.getStyleClass('list.li'), null);
    state.pushNode(DocIntentNodeType.LIST_ITEM);
  }

  public static void closeLi(DocIntentRenderState state) {
    state.popNode(DocIntentNodeType.LIST_ITEM);
    state.add('</li>');
  }
}