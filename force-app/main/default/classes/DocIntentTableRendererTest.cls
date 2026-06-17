@IsTest
private class DocIntentTableRendererTest {
  private static DocIntentRenderState stateInSection() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    return state;
  }

  // ===== openTable =====

  @IsTest
  static void testOpenTable_SucceedsInSection() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    String html = state.buildHtml();

    System.assert(html.contains('<table'), 'Must produce table tag');
    System.assertEquals(
      DocIntentNodeType.TABLE,
      state.peekStack(),
      'TABLE must be on stack after openTable'
    );
  }

  @IsTest
  static void testOpenTable_AppliesBaseStyle() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    String html = state.buildHtml();

    System.assert(
      html.contains('class="zx-table"'),
      'Must carry zx-table class (base border-collapse is in style block)'
    );
  }

  @IsTest
  static void testOpenTable_FailsInDocumentContext() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.pushNode(DocIntentNodeType.DOCUMENT);

    try {
      DocIntentTableRenderer.openTable(state);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('table()'), 'Must mention table()');
      System.assert(
        e.getMessage().contains('SECTION'),
        'Must require SECTION context'
      );
    }
  }

  @IsTest
  static void testOpenTable_FailsInTableContext() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);

    try {
      DocIntentTableRenderer.openTable(state);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('SECTION'),
        'Must require SECTION context'
      );
    }
  }

  // ===== closeTable =====

  @IsTest
  static void testCloseTable_ProducesCloseTag() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.closeTable(state);
    String html = state.buildHtml();

    System.assert(html.contains('</table>'), 'Must close table tag');
    System.assertEquals(
      DocIntentNodeType.SECTION,
      state.peekStack(),
      'Should return to SECTION after closing table'
    );
  }

  // ===== openRow =====

  @IsTest
  static void testOpenRow_SucceedsInTable() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    String html = state.buildHtml();

    System.assert(html.contains('<tr'), 'Must produce tr tag');
    System.assertEquals(
      DocIntentNodeType.ROW,
      state.peekStack(),
      'ROW must be on stack after openRow'
    );
  }

  @IsTest
  static void testOpenRow_FailsInSectionContext() {
    DocIntentRenderState state = stateInSection();

    try {
      DocIntentTableRenderer.openRow(state);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('row()'), 'Must mention row()');
      System.assert(
        e.getMessage().contains('TABLE'),
        'Must require TABLE context'
      );
    }
  }

  // ===== closeRow =====

  @IsTest
  static void testCloseRow_ProducesCloseTag() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.closeRow(state);
    String html = state.buildHtml();

    System.assert(html.contains('</tr>'), 'Must close tr tag');
    System.assertEquals(
      DocIntentNodeType.TABLE,
      state.peekStack(),
      'Should return to TABLE after closing row'
    );
  }

  // ===== cell =====

  @IsTest
  static void testCell_ProducesTdTag() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, 'Hello');
    String html = state.buildHtml();

    System.assert(html.contains('<td'), 'Must produce td tag');
    System.assert(html.contains('Hello'), 'Must contain cell value');
    System.assert(html.contains('</td>'), 'Must close td tag');
    System.assert(
      html.contains('class="zx-cell"'),
      'Must carry zx-cell class (base cell border is in style block)'
    );
  }

  @IsTest
  static void testCell_EscapesContent() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, '<b>Bold</b>');
    String html = state.buildHtml();

    System.assert(!html.contains('<b>'), 'Must escape HTML in cell value');
    System.assert(html.contains('&lt;'), 'Must escape < character');
    System.assert(html.contains('&gt;'), 'Must escape > character');
  }

  @IsTest
  static void testCell_NullValue_ProducesEmptyContent() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, null);
    String html = state.buildHtml();

    System.assert(html.contains('<td'), 'Must produce td tag even with null');
    System.assert(html.contains('</td>'), 'Must close td tag with null value');
  }

  @IsTest
  static void testCell_WithStyle_AppliesStyle() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentStyle style = new DocIntentStyle().set('color', 'green');
    DocIntentTableRenderer.cell(state, 'Styled', style);
    String html = state.buildHtml();

    System.assert(html.contains('color:green'), 'Must apply custom cell style');
  }

  @IsTest
  static void testCell_WithStyle_EscapesContent() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentStyle style = new DocIntentStyle().set('color', 'red');
    DocIntentTableRenderer.cell(state, '<script>', style);
    String html = state.buildHtml();

    System.assert(
      !html.contains('<script>'),
      'Must escape content in styled cell'
    );
    System.assert(html.contains('&lt;'), 'Must escape < in styled cell');
  }

  // ===== Implicit sibling-row close (design contract) =====
  // DocIntentDocument exposes no endRow(). Row() always closes the previous
  // open row before opening a new one. These tests document that contract.

  @IsTest
  static void testOpenRow_ImplicitlyClosed_WhenNextRowOpened() {
    // Calling openRow() while a ROW is already open must silently close the
    // existing row first and then open a new ROW, leaving TABLE on stack after.
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);

    // Second openRow — must implicitly close the first
    DocIntentTableRenderer.openRow(state);

    String html = state.buildHtml();
    System.assertEquals(
      DocIntentNodeType.ROW,
      state.peekStack(),
      'ROW must be on stack after second openRow'
    );
    System.assert(
      html.contains('</tr>'),
      'First row must have been implicitly closed'
    );
  }

  @IsTest
  static void testOpenRow_ImplicitClose_StillEnforcesTableContext() {
    // Even with the implicit sibling close, the TABLE-context constraint must
    // still be enforced. If context is not TABLE after the implicit close,
    // the validator must throw.
    DocIntentRenderState state = stateInSection();

    // SECTION context — no prior ROW to implicitly close, must still fail.
    try {
      DocIntentTableRenderer.openRow(state);
      System.assert(false, 'Must throw when context is SECTION, not TABLE');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('row()'),
        'Error must identify row()'
      );
      System.assert(
        e.getMessage().contains('TABLE'),
        'Error must require TABLE context'
      );
    }
  }

  @IsTest
  static void testOpenRow_MultipleConsecutiveRows_ProduceCorrectHtml() {
    // Verifies end-to-end that calling row() multiple times without endRow()
    // produces well-formed HTML with properly closed <tr> tags.
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);

    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, 'R1C1');
    DocIntentTableRenderer.cell(state, 'R1C2');

    DocIntentTableRenderer.openRow(state); // implicitly closes first row
    DocIntentTableRenderer.cell(state, 'R2C1');
    DocIntentTableRenderer.cell(state, 'R2C2');

    DocIntentTableRenderer.closeRow(state);
    DocIntentTableRenderer.closeTable(state);

    String html = state.buildHtml();
    System.assert(html.contains('R1C1'), 'Must contain first row first cell');
    System.assert(html.contains('R1C2'), 'Must contain first row second cell');
    System.assert(html.contains('R2C1'), 'Must contain second row first cell');
    System.assert(html.contains('R2C2'), 'Must contain second row second cell');
    Integer trOpenCount = html.split('<tr', -1).size() - 1;
    Integer trCloseCount = html.split('</tr>', -1).size() - 1;
    System.assertEquals(2, trOpenCount, 'Must have exactly 2 open <tr> tags');
    System.assertEquals(
      2,
      trCloseCount,
      'Must have exactly 2 close </tr> tags'
    );
  }

  // ===== openTableHeader / closeTableHeader =====

  @IsTest
  static void testOpenTableHeader_EmitsTheadTag() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openTableHeader(state);
    String html = state.buildHtml();

    System.assert(html.contains('<thead>'), 'Must emit <thead> tag');
  }

  @IsTest
  static void testCloseTableHeader_EmitsCloseTag() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openTableHeader(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, 'H1');
    DocIntentTableRenderer.closeTableHeader(state);
    String html = state.buildHtml();

    System.assert(html.contains('</thead>'), 'Must emit </thead> tag');
    System.assert(
      html.contains('</tr>'),
      'Must close open row before </thead>'
    );
    System.assertEquals(
      DocIntentNodeType.TABLE,
      state.peekStack(),
      'Stack must return to TABLE after closeTableHeader'
    );
  }

  @IsTest
  static void testCloseTableHeader_NoOpenRow_EmitsCloseTagOnly() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openTableHeader(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.closeRow(state);
    DocIntentTableRenderer.closeTableHeader(state);
    String html = state.buildHtml();

    System.assert(html.contains('</thead>'), 'Must emit </thead>');
    Integer trCloseCount = html.split('</tr>', -1).size() - 1;
    System.assertEquals(1, trCloseCount, 'Must have exactly one </tr>');
  }

  // ===== openTableBody / closeTableBody =====

  @IsTest
  static void testOpenTableBody_EmitsTbodyTag() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openTableBody(state);
    String html = state.buildHtml();

    System.assert(html.contains('<tbody>'), 'Must emit <tbody> tag');
  }

  @IsTest
  static void testCloseTableBody_EmitsCloseTag() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openTableBody(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, 'D1');
    DocIntentTableRenderer.closeTableBody(state);
    String html = state.buildHtml();

    System.assert(html.contains('</tbody>'), 'Must emit </tbody> tag');
    System.assert(
      html.contains('</tr>'),
      'Must close open row before </tbody>'
    );
    System.assertEquals(
      DocIntentNodeType.TABLE,
      state.peekStack(),
      'Stack must return to TABLE after closeTableBody'
    );
  }

  // ===== thead + tbody combined flow =====

  @IsTest
  static void testTheadTbodyFlow_ProducesCorrectStructure() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);

    DocIntentTableRenderer.openTableHeader(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, 'Col1');
    DocIntentTableRenderer.closeTableHeader(state);

    DocIntentTableRenderer.openTableBody(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, 'Val1');
    DocIntentTableRenderer.closeTableBody(state);

    DocIntentTableRenderer.closeTable(state);
    String html = state.buildHtml();

    System.assert(html.contains('<thead>'), 'Must have thead');
    System.assert(html.contains('</thead>'), 'Must close thead');
    System.assert(html.contains('<tbody>'), 'Must have tbody');
    System.assert(html.contains('</tbody>'), 'Must close tbody');
    System.assert(html.contains('>Col1<'), 'Must contain header cell');
    System.assert(html.contains('>Val1<'), 'Must contain body cell');
    Integer theadIdx = html.indexOf('<thead>');
    Integer tbodyIdx = html.indexOf('<tbody>');
    Integer theadCloseIdx = html.indexOf('</thead>');
    System.assert(theadIdx < theadCloseIdx, 'thead must open before it closes');
    System.assert(
      theadCloseIdx < tbodyIdx,
      'thead must close before tbody opens'
    );
  }

  // ===== Full table flow =====

  @IsTest
  static void testFullTableFlow_ProducesCorrectHtml() {
    DocIntentRenderState state = stateInSection();
    DocIntentTableRenderer.openTable(state);
    DocIntentTableRenderer.openRow(state);
    DocIntentTableRenderer.cell(state, 'A');
    DocIntentTableRenderer.cell(state, 'B');
    DocIntentTableRenderer.closeRow(state);
    DocIntentTableRenderer.closeTable(state);
    String html = state.buildHtml();

    System.assert(html.contains('<table'), 'Must have table open tag');
    System.assert(html.contains('</table>'), 'Must have table close tag');
    System.assert(html.contains('<tr'), 'Must have row');
    System.assert(html.contains('</tr>'), 'Must close row');
    System.assert(html.contains('>A<'), 'Must contain first cell');
    System.assert(html.contains('>B<'), 'Must contain second cell');
  }
}