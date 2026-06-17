public class DocIntentTableRenderer {
  public static void openTable(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanOpenTable(
      state.peekStackOrDocument()
    );
    state.addOpenTag('table', state.getStyleClass('table.base'), null);
    state.pushNode(DocIntentNodeType.TABLE);
  }

  public static void openTable(
    DocIntentRenderState state,
    DocIntentStyle style
  ) {
    DocIntentStructureValidator.validateCanOpenTable(
      state.peekStackOrDocument()
    );
    state.addOpenTag(
      'table',
      state.getStyleClass('table.base'),
      style != null ? style.toCss() : null
    );
    state.pushNode(DocIntentNodeType.TABLE);
  }

  public static void closeTable(DocIntentRenderState state) {
    state.addCloseTag('table');
    state.popNode(DocIntentNodeType.TABLE);
  }

  public static void openTableHeader(DocIntentRenderState state) {
    state.add('<thead>');
  }

  public static void closeTableHeader(DocIntentRenderState state) {
    if (state.peekStackOrDocument() == DocIntentNodeType.ROW) {
      closeRow(state);
    }
    state.add('</thead>');
  }

  public static void openTableBody(DocIntentRenderState state) {
    state.add('<tbody>');
  }

  public static void closeTableBody(DocIntentRenderState state) {
    if (state.peekStackOrDocument() == DocIntentNodeType.ROW) {
      closeRow(state);
    }
    state.add('</tbody>');
  }

  public static void openRow(DocIntentRenderState state) {
    // Design intent: DocIntentDocument deliberately exposes no endRow() method.
    // Rows are implicitly closed when the next row() call arrives, mirroring
    // standard HTML table semantics. Stack validation still runs after the
    // implicit close, so the TABLE-context constraint is fully enforced.
    if (state.peekStackOrDocument() == DocIntentNodeType.ROW) {
      closeRow(state);
    }
    DocIntentStructureValidator.validateCanOpenRow(state.peekStackOrDocument());
    state.addOpenTag('tr', state.getStyleClass('row.base'), null);
    state.pushNode(DocIntentNodeType.ROW);
  }

  public static void openRow(DocIntentRenderState state, DocIntentStyle style) {
    if (state.peekStackOrDocument() == DocIntentNodeType.ROW) {
      closeRow(state);
    }
    DocIntentStructureValidator.validateCanOpenRow(state.peekStackOrDocument());
    state.addOpenTag(
      'tr',
      state.getStyleClass('row.base'),
      style != null ? style.toCss() : null
    );
    state.pushNode(DocIntentNodeType.ROW);
  }

  public static void closeRow(DocIntentRenderState state) {
    state.add('</tr>');
    state.popNode(DocIntentNodeType.ROW);
  }

  public static void cell(DocIntentRenderState state, String value) {
    state.addTag(
      'td',
      state.getStyleClass('cell.base'),
      null,
      state.escape(value)
    );
  }

  public static void cell(
    DocIntentRenderState state,
    String value,
    DocIntentStyle style
  ) {
    state.addTag(
      'td',
      state.getStyleClass('cell.base'),
      style != null ? style.toCss() : null,
      state.escape(value)
    );
  }
}