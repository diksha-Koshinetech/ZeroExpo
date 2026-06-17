@IsTest
private class DocIntentRenderStateTest {
  // ===== popNode Verification Tests =====

  @IsTest
  static void testPopNode_Success() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);

    // Should succeed when expected matches actual
    state.popNode(DocIntentNodeType.SECTION);
    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      state.peekStack(),
      'Should be at DOCUMENT after popping SECTION'
    );
  }

  @IsTest
  static void testPopNode_FailsOnMismatch() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);

    try {
      // Try to pop TABLE when SECTION is on top
      state.popNode(DocIntentNodeType.TABLE);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('Stack mismatch'),
        'Should mention stack mismatch'
      );
      System.assert(
        e.getMessage().contains('TABLE'),
        'Should mention expected TABLE'
      );
      System.assert(
        e.getMessage().contains('SECTION'),
        'Should mention actual SECTION'
      );
    }
  }

  @IsTest
  static void testPopNode_MultipleNodes() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    state.pushNode(DocIntentNodeType.TABLE);
    state.pushNode(DocIntentNodeType.ROW);

    // Pop in correct order
    state.popNode(DocIntentNodeType.ROW);
    state.popNode(DocIntentNodeType.TABLE);
    state.popNode(DocIntentNodeType.SECTION);

    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      state.peekStack(),
      'Should be at DOCUMENT'
    );
  }

  // ===== peekStack Tests =====

  @IsTest
  static void testPeekStack_EmptyReturnsNull() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    System.assertEquals(
      null,
      state.peekStack(),
      'Empty stack should return null'
    );
  }

  @IsTest
  static void testPeekStack_ReturnsTopNode() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);
    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      state.peekStack(),
      'Should peek DOCUMENT'
    );

    state.pushNode(DocIntentNodeType.SECTION);
    System.assertEquals(
      DocIntentNodeType.SECTION,
      state.peekStack(),
      'Should peek SECTION'
    );
  }

  // ===== peekStackOrDocument Tests =====

  @IsTest
  static void testPeekStackOrDocument_EmptyReturnsDocument() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      state.peekStackOrDocument(),
      'Empty stack should return DOCUMENT'
    );
  }

  @IsTest
  static void testPeekStackOrDocument_ReturnsActualNode() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.SECTION);
    System.assertEquals(
      DocIntentNodeType.SECTION,
      state.peekStackOrDocument(),
      'Should return actual node when present'
    );
  }

  // ===== Style Resolution Tests =====

  @IsTest
  static void testResolveStyle_ThrowsOnUnknown() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    try {
      state.resolveStyle('nonexistent.style');
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('Unknown style'),
        'Should mention unknown style'
      );
      System.assert(
        e.getMessage().contains('nonexistent.style'),
        'Should include style name'
      );
    }
  }

  @IsTest
  static void testResolveStyle_ReturnsRegisteredStyle() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    // Default styles include heading.H1
    DocIntentStyle style = state.resolveStyle('heading.H1');
    System.assertNotEquals(null, style, 'Should resolve heading.H1');
  }

  // ===== closeAllUntil Tests =====

  @IsTest
  static void testCloseAllUntil_ThrowsOnUnderflow() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);

    try {
      // Try to close until SECTION when it doesn't exist
      state.closeAllUntil(DocIntentNodeType.SECTION);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('stack underflow'),
        'Should mention stack underflow'
      );
    }
  }

  @IsTest
  static void testCloseAllUntil_StopsAtBoundary() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    state.pushNode(DocIntentNodeType.TABLE);
    state.pushNode(DocIntentNodeType.ROW);

    // Close until SECTION
    state.closeAllUntil(DocIntentNodeType.SECTION);

    System.assertEquals(
      DocIntentNodeType.SECTION,
      state.peekStack(),
      'Should stop at SECTION'
    );
  }

  // ===== closeCurrentSection Tests =====

  @IsTest
  static void testCloseCurrentSection_ThrowsWhenNoSection() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);

    try {
      state.closeCurrentSection();
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('No open section'),
        'Should mention no open section'
      );
    }
  }

  @IsTest
  static void testCloseCurrentSection_ClosesIntermediateNodes() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.pushNode(DocIntentNodeType.DOCUMENT);
    state.pushNode(DocIntentNodeType.SECTION);
    state.pushNode(DocIntentNodeType.TABLE);
    state.pushNode(DocIntentNodeType.ROW);

    // Should auto-close ROW and TABLE
    state.closeCurrentSection();

    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      state.peekStack(),
      'Should be back at DOCUMENT after closing section'
    );

    String html = state.buildHtml();
    System.assert(html.contains('</tr>'), 'Should have closed row');
    System.assert(html.contains('</table>'), 'Should have closed table');
    System.assert(html.contains('</div>'), 'Should have closed section');
  }

  // ===== Buffer Management Tests =====

  @IsTest
  static void testAddAndBuildHtml() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    state.add('<div>');
    state.add('Content');
    state.add('</div>');

    String html = state.buildHtml();
    System.assertEquals(
      '<div>Content</div>',
      html,
      'Should build correct HTML'
    );
  }

  @IsTest
  static void testEscape() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    String escaped = state.escape('<script>alert("XSS")</script>');
    System.assert(!escaped.contains('<'), 'Should escape <');
    System.assert(!escaped.contains('>'), 'Should escape >');
    System.assert(escaped.contains('&lt;'), 'Should contain &lt;');
    System.assert(escaped.contains('&gt;'), 'Should contain &gt;');
  }

  @IsTest
  static void testEscapeNull() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    String escaped = state.escape(null);
    System.assertEquals('', escaped, 'Null should become empty string');
  }

  @IsTest
  static void testAddTag_EscapesStyleAttributeValue() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );

    DocIntentStyle style = new DocIntentStyle().set('font-family', 'A"B & C');
    state.addTag('span', style, 'x');

    String html = state.buildHtml();
    System.assert(html.contains('style="font-family:A&quot;B &amp; C"'));
  }

  // ===== CSS class map =====

  @IsTest
  static void testGetStyleClass_KnownName_ReturnsSelector() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    System.assertEquals(
      'zx-h1',
      state.getStyleClass('heading.H1'),
      'heading.H1 must map to zx-h1'
    );
    System.assertEquals(
      'body',
      state.getStyleClass('document.base'),
      'document.base must map to body'
    );
    System.assertEquals(
      'zx-table',
      state.getStyleClass('table.base'),
      'table.base must map to zx-table'
    );
    System.assertEquals(
      'zx-cell',
      state.getStyleClass('cell.base'),
      'cell.base must map to zx-cell'
    );
    System.assertEquals(
      'zx-p',
      state.getStyleClass('paragraph.base'),
      'paragraph.base must map to zx-p'
    );
  }

  @IsTest
  static void testGetStyleClass_UnknownName_ReturnsNull() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    System.assertEquals(
      null,
      state.getStyleClass('not.a.style'),
      'Unknown style name must return null'
    );
  }

  // ===== buildStyleBlock =====

  @IsTest
  static void testBuildStyleBlock_ContainsBodyRule() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    String block = state.buildStyleBlock();
    System.assert(String.isNotBlank(block), 'Style block must not be blank');
    System.assert(
      block.contains('body{'),
      'Style block must contain body rule for document.base'
    );
  }

  @IsTest
  static void testBuildStyleBlock_ContainsHeadingClassRules() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    String block = state.buildStyleBlock();
    System.assert(
      block.contains('.zx-h1{'),
      'Style block must contain .zx-h1 rule'
    );
    System.assert(
      block.contains('.zx-h2{'),
      'Style block must contain .zx-h2 rule'
    );
    System.assert(
      block.contains('.zx-table{'),
      'Style block must contain .zx-table rule'
    );
  }

  // ===== class-based addOpenTag =====

  @IsTest
  static void testAddOpenTag_ClassBased_NoOverride_EmitsClassOnly() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.addOpenTag('div', 'zx-section', null);
    String html = state.buildHtml();
    System.assert(
      html.contains('class="zx-section"'),
      'Must emit class attribute'
    );
    System.assert(
      !html.contains('style='),
      'Must not emit style attribute when no override'
    );
  }

  @IsTest
  static void testAddOpenTag_ClassBased_WithOverride_EmitsBothAttributes() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.addOpenTag('div', 'zx-section', 'color:red');
    String html = state.buildHtml();
    System.assert(
      html.contains('class="zx-section"'),
      'Must emit class attribute'
    );
    System.assert(
      html.contains('style="color:red"'),
      'Must emit override style attribute'
    );
  }

  // ===== class-based addTag =====

  @IsTest
  static void testAddTag_ClassBased_WithContent_EmitsCorrectHtml() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.addTag('p', 'zx-p', null, 'Content');
    String html = state.buildHtml();
    System.assert(html.contains('class="zx-p"'), 'Must emit class attribute');
    System.assert(
      !html.contains('style='),
      'Must not emit style with no override'
    );
    System.assert(html.contains('Content'), 'Must emit content');
    System.assert(html.contains('</p>'), 'Must close tag');
  }

  @IsTest
  static void testAddTag_ClassBased_WithOverride_EmitsBothAttributes() {
    DocIntentRenderState state = new DocIntentRenderState(
      new DocIntentDefaultBaseStyles()
    );
    state.addTag('p', 'zx-p', 'color:blue', 'Hello');
    String html = state.buildHtml();
    System.assert(html.contains('class="zx-p"'), 'Must emit class attribute');
    System.assert(
      html.contains('style="color:blue"'),
      'Must emit override inline'
    );
    System.assert(html.contains('Hello'), 'Must emit content');
  }
}