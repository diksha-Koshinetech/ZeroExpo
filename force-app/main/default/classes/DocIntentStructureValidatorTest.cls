@IsTest
private class DocIntentStructureValidatorTest {
  // ===== validateCanOpenTable Tests =====

  @IsTest
  static void testValidateCanOpenTable_Success() {
    // Should pass when current context is SECTION
    DocIntentStructureValidator.validateCanOpenTable(DocIntentNodeType.SECTION);
    // No exception means success
    System.assert(true, 'Should allow table in SECTION context');
  }

  @IsTest
  static void testValidateCanOpenTable_FailsInDocumentContext() {
    try {
      DocIntentStructureValidator.validateCanOpenTable(
        DocIntentNodeType.DOCUMENT
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('table()'),
        'Error should mention table()'
      );
      System.assert(
        e.getMessage().contains('SECTION'),
        'Error should mention SECTION'
      );
      System.assert(
        e.getMessage().contains('DOCUMENT'),
        'Error should mention DOCUMENT'
      );
    }
  }

  @IsTest
  static void testValidateCanOpenTable_FailsInTableContext() {
    try {
      DocIntentStructureValidator.validateCanOpenTable(DocIntentNodeType.TABLE);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('SECTION'),
        'Error should require SECTION'
      );
    }
  }

  // ===== validateCanOpenRow Tests =====

  @IsTest
  static void testValidateCanOpenRow_Success() {
    // Should pass when current context is TABLE
    DocIntentStructureValidator.validateCanOpenRow(DocIntentNodeType.TABLE);
    System.assert(true, 'Should allow row in TABLE context');
  }

  @IsTest
  static void testValidateCanOpenRow_FailsInSectionContext() {
    try {
      DocIntentStructureValidator.validateCanOpenRow(DocIntentNodeType.SECTION);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('row()'),
        'Error should mention row()'
      );
      System.assert(
        e.getMessage().contains('TABLE'),
        'Error should mention TABLE'
      );
      System.assert(
        e.getMessage().contains('SECTION'),
        'Error should mention SECTION'
      );
    }
  }

  @IsTest
  static void testValidateCanOpenRow_FailsInDocumentContext() {
    try {
      DocIntentStructureValidator.validateCanOpenRow(
        DocIntentNodeType.DOCUMENT
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('TABLE'),
        'Error should require TABLE'
      );
    }
  }

  // ===== validateCanOpenCell Tests =====

  @IsTest
  static void testValidateCanOpenCell_Success() {
    // Should pass when current context is ROW
    DocIntentStructureValidator.validateCanOpenCell(DocIntentNodeType.ROW);
    System.assert(true, 'Should allow cell in ROW context');
  }

  @IsTest
  static void testValidateCanOpenCell_FailsInTableContext() {
    try {
      DocIntentStructureValidator.validateCanOpenCell(DocIntentNodeType.TABLE);
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('cell()'),
        'Error should mention cell()'
      );
      System.assert(e.getMessage().contains('ROW'), 'Error should mention ROW');
      System.assert(
        e.getMessage().contains('TABLE'),
        'Error should mention TABLE'
      );
    }
  }

  @IsTest
  static void testValidateCanOpenCell_FailsInSectionContext() {
    try {
      DocIntentStructureValidator.validateCanOpenCell(
        DocIntentNodeType.SECTION
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('ROW'), 'Error should require ROW');
    }
  }

  // ===== formatContextError Tests =====

  @IsTest
  static void testFormatContextError_WithValidTypes() {
    String error = DocIntentStructureValidator.formatContextError(
      'table()',
      DocIntentNodeType.SECTION,
      DocIntentNodeType.DOCUMENT
    );

    System.assert(error.contains('table()'), 'Should include operation');
    System.assert(error.contains('SECTION'), 'Should include expected');
    System.assert(error.contains('DOCUMENT'), 'Should include actual');
    System.assert(error.contains('requires'), 'Should have "requires"');
    System.assert(error.contains('context'), 'Should have "context"');
  }

  @IsTest
  static void testFormatContextError_WithNullActual() {
    String error = DocIntentStructureValidator.formatContextError(
      'row()',
      DocIntentNodeType.TABLE,
      null
    );

    System.assert(
      error.contains('DOCUMENT'),
      'Null actual should show as DOCUMENT'
    );
  }

  // ===== validateCanOpenLayout Tests =====

  @IsTest
  static void testValidateCanOpenLayout_Success() {
    // Should pass when current context is SECTION
    DocIntentStructureValidator.validateCanOpenLayout(
      DocIntentNodeType.SECTION
    );
    System.assert(true, 'Should allow layout in SECTION context');
  }

  @IsTest
  static void testValidateCanOpenLayout_FailsInFragmentContext() {
    // Nested layout is not allowed: FRAGMENT is inside a LAYOUT
    try {
      DocIntentStructureValidator.validateCanOpenLayout(
        DocIntentNodeType.FRAGMENT
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('layout()'),
        'Error should mention layout()'
      );
      System.assert(
        e.getMessage().contains('SECTION'),
        'Error should require SECTION'
      );
      System.assert(
        e.getMessage().contains('FRAGMENT'),
        'Error should show FRAGMENT context'
      );
    }
  }

  @IsTest
  static void testValidateCanOpenLayout_FailsInLayoutContext() {
    try {
      DocIntentStructureValidator.validateCanOpenLayout(
        DocIntentNodeType.LAYOUT
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('layout()'),
        'Error should mention layout()'
      );
      System.assert(
        e.getMessage().contains('SECTION'),
        'Error should require SECTION'
      );
    }
  }

  @IsTest
  static void testValidateCanOpenLayout_FailsInDocumentContext() {
    try {
      DocIntentStructureValidator.validateCanOpenLayout(
        DocIntentNodeType.DOCUMENT
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('SECTION'),
        'Error should require SECTION'
      );
    }
  }

  // ===== validateCanOpenFragment Tests =====

  @IsTest
  static void testValidateCanOpenFragment_Success() {
    // Should pass when current context is LAYOUT
    DocIntentStructureValidator.validateCanOpenFragment(
      DocIntentNodeType.LAYOUT
    );
    System.assert(true, 'Should allow fragment in LAYOUT context');
  }

  @IsTest
  static void testValidateCanOpenFragment_FailsInSectionContext() {
    try {
      DocIntentStructureValidator.validateCanOpenFragment(
        DocIntentNodeType.SECTION
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('fragment()'),
        'Error should mention fragment()'
      );
      System.assert(
        e.getMessage().contains('LAYOUT'),
        'Error should mention LAYOUT'
      );
      System.assert(
        e.getMessage().contains('SECTION'),
        'Error should show SECTION context'
      );
    }
  }

  @IsTest
  static void testValidateCanOpenFragment_WithOperationName_fragment() {
    try {
      DocIntentStructureValidator.validateCanOpenFragment(
        DocIntentNodeType.SECTION,
        'fragment()'
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('fragment()'),
        'Error should reference fragment() operation'
      );
    }
  }

  @IsTest
  static void testValidateCanOpenFragment_WithOperationName_fragmentWidth() {
    try {
      DocIntentStructureValidator.validateCanOpenFragment(
        DocIntentNodeType.SECTION,
        'fragmentWidth()'
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('fragmentWidth()'),
        'Error should reference fragmentWidth() operation'
      );
      System.assert(
        !e.getMessage().contains('fragment()'),
        'Error should not reference fragment()'
      );
    }
  }

  // ===== validateCanAddPrimitive Tests =====

  @IsTest
  static void testValidateCanAddPrimitive_Success() {
    // Should pass in SECTION context
    DocIntentStructureValidator.validateCanAddPrimitive(
      DocIntentNodeType.SECTION
    );
    System.assert(true, 'Should allow primitive in SECTION context');
  }

  @IsTest
  static void testValidateCanAddPrimitive_SuccessInFragment() {
    // Primitives are allowed in FRAGMENT (section-like)
    DocIntentStructureValidator.validateCanAddPrimitive(
      DocIntentNodeType.FRAGMENT
    );
    System.assert(true, 'Should allow primitive in FRAGMENT context');
  }

  @IsTest
  static void testValidateCanAddPrimitive_FailsInListItem() {
    try {
      DocIntentStructureValidator.validateCanAddPrimitive(
        DocIntentNodeType.LIST_ITEM
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('primitive()'),
        'Error should mention primitive()'
      );
      System.assert(
        e.getMessage().contains('LIST_ITEM'),
        'Error should mention LIST_ITEM context'
      );
    }
  }

  @IsTest
  static void testValidateCanAddPrimitive_WithOperationName_pageBreak() {
    try {
      DocIntentStructureValidator.validateCanAddPrimitive(
        'pageBreak()',
        DocIntentNodeType.LIST_ITEM
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('pageBreak()'),
        'Error should reference pageBreak() operation'
      );
      System.assert(
        !e.getMessage().contains('primitive()'),
        'Error should not reference primitive()'
      );
    }
  }

  @IsTest
  static void testValidateCanAddPrimitive_WithOperationName_link() {
    try {
      DocIntentStructureValidator.validateCanAddPrimitive(
        'link()',
        DocIntentNodeType.TABLE
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('link()'),
        'Error should reference link() operation'
      );
    }
  }

  @IsTest
  static void testValidateCanAddPrimitive_WithOperationName_caption() {
    try {
      DocIntentStructureValidator.validateCanAddPrimitive(
        'caption()',
        DocIntentNodeType.LAYOUT
      );
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('caption()'),
        'Error should reference caption() operation'
      );
    }
  }
}