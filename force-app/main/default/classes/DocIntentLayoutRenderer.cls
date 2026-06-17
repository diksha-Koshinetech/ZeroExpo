public class DocIntentLayoutRenderer {
  public static void openLayout(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanOpenLayout(
      state.peekStackOrDocument()
    );

    // Use table-like display for better Blob.toPdf compatibility.
    state.add(
      '<div style="display:table;width:100%;' +
      'table-layout:fixed;border-collapse:collapse;">'
    );
    state.pushNode(DocIntentNodeType.LAYOUT);
  }

  public static void closeLayout(DocIntentRenderState state) {
    state.popNode(DocIntentNodeType.LAYOUT);
    state.add('</div>');
  }

  public static void openFragment(
    DocIntentRenderState state,
    String widthPercent,
    String operation
  ) {
    openFragment(state, widthPercent, null, operation);
  }

  public static void openFragment(
    DocIntentRenderState state,
    String widthPercent,
    String backgroundColor,
    String operation
  ) {
    DocIntentStructureValidator.validateCanOpenFragment(
      state.peekStackOrDocument(),
      operation
    );

    if (!DocIntentLayoutScale.isValidPercent(widthPercent)) {
      throw new DocIntentRenderException(
        operation + ' requires percentage value like 40%'
      );
    }

    String safeWidth = state.escapeAttribute(widthPercent);
    String inlineStyle =
      'display:table-cell;vertical-align:top;width:' +
      safeWidth +
      ';';
    if (String.isNotBlank(backgroundColor)) {
      inlineStyle +=
        'background-color:' +
        state.escapeAttribute(backgroundColor) +
        ';';
    }
    state.add('<div style="' + inlineStyle + '">');
    state.pushNode(DocIntentNodeType.FRAGMENT);
  }

  public static void openFragment(
    DocIntentRenderState state,
    String widthPercent
  ) {
    openFragment(state, widthPercent, null, 'fragment()');
  }

  public static void closeFragment(DocIntentRenderState state) {
    state.popNode(DocIntentNodeType.FRAGMENT);
    state.add('</div>');
  }
}