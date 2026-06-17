@IsTest
private class DocIntentDocumentValidationTest {
  // ===== Lifecycle Guard Tests =====

  @IsTest
  static void testWithBaseStyles_FailsAfterRenderingStarts() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    // Start rendering by adding content
    doc.section().endSection();

    // Try to set base styles after rendering started
    try {
      doc.withBaseStyles(new DocIntentDefaultBaseStyles());
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('base styles'),
        'Should mention base styles'
      );
      System.assert(
        e.getMessage().contains('rendering started'),
        'Should mention rendering started'
      );
    }
  }

  @IsTest
  static void testWithBaseStyles_SucceedsBeforeRendering() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    // Should succeed before any rendering
    doc.withBaseStyles(new DocIntentDefaultBaseStyles());
    System.assert(true, 'Should allow base styles before rendering');
  }

  @IsTest
  static void testSection_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.builtDoc();
    Blob pdf = doc.toPdf();

    try {
      doc.section();
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('section()'),
        'Should mention section()'
      );
      System.assert(
        e.getMessage().contains('after document is built'),
        'Should mention document is built'
      );
    }
  }

  @IsTest
  static void testEndSection_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.builtDoc();
    String html = doc.toHtml();

    try {
      doc.endSection();
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('endSection()'),
        'Should mention endSection()'
      );
    }
  }

  @IsTest
  static void testText_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();
    doc.section().text('Hello').endSection();
    doc.toPdf();

    try {
      doc.text('More text');
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('text()'), 'Should mention text()');
    }
  }

  @IsTest
  static void testParagraph_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();
    doc.section().endSection();
    doc.toPdf();

    try {
      doc.paragraph('Test');
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('paragraph()'),
        'Should mention paragraph()'
      );
    }
  }

  @IsTest
  static void testHeading_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();
    doc.section().endSection();
    doc.toPdf();

    try {
      doc.heading('Title');
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('heading()'),
        'Should mention heading()'
      );
    }
  }

  @IsTest
  static void testTable_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();
    doc.section().endSection();
    doc.toPdf();

    try {
      doc.table();
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('table()'),
        'Should mention table()'
      );
    }
  }

  @IsTest
  static void testRow_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();
    doc.section().table().row().endSection();
    doc.toHtml(); // toHtml() also sets isBuilt; avoids empty-row PDF failure

    try {
      doc.row();
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('row()'), 'Should mention row()');
    }
  }

  @IsTest
  static void testCell_FailsAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();
    doc.section().table().row().cell('Data').endSection();
    doc.toPdf();

    try {
      doc.cell('More data');
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('cell()'), 'Should mention cell()');
    }
  }

  // ===== Structure Validation Tests =====

  @IsTest
  static void testTable_FailsOutsideSection() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.table();
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(
        e.getMessage().contains('table()'),
        'Should mention table()'
      );
      System.assert(
        e.getMessage().contains('SECTION'),
        'Should require SECTION'
      );
      System.assert(
        e.getMessage().contains('DOCUMENT'),
        'Should show current context'
      );
    }
  }

  @IsTest
  static void testRow_FailsOutsideTable() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.section().row();
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('row()'), 'Should mention row()');
      System.assert(e.getMessage().contains('TABLE'), 'Should require TABLE');
      System.assert(
        e.getMessage().contains('SECTION'),
        'Should show current context'
      );
    }
  }

  @IsTest
  static void testCell_FailsOutsideRow() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    try {
      doc.section().table().cell('Data');
      System.assert(false, 'Should have thrown exception');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('cell()'), 'Should mention cell()');
      System.assert(e.getMessage().contains('ROW'), 'Should require ROW');
      System.assert(
        e.getMessage().contains('TABLE'),
        'Should show current context'
      );
    }
  }

  // ===== Happy Path Tests =====

  @IsTest
  static void testValidDocumentStructure() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc()
      .withBaseStyles(new DocIntentDefaultBaseStyles());

    doc.section();
    doc.heading('Title');
    doc.paragraph('Content');
    doc.endSection();

    Blob pdf = doc.toPdf();
    System.assertNotEquals(null, pdf, 'Should generate PDF');
  }

  @IsTest
  static void testValidTableStructure() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc.section();
    doc.table();
    doc.row();
    doc.cell('A1');
    doc.cell('A2');
    doc.row();
    doc.cell('B1');
    doc.cell('B2');
    doc.endSection();

    String html = doc.toHtml();
    System.assert(html.contains('<table'), 'Should contain table');
    System.assert(html.contains('<tr'), 'Should contain rows');
    System.assert(html.contains('<td'), 'Should contain cells');
  }

  @IsTest
  static void testMultipleSections() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc.section();
    doc.heading('Section 1');
    doc.endSection();

    doc.section();
    doc.heading('Section 2');
    doc.endSection();

    String html = doc.toHtml();
    System.assert(html.contains('Section 1'), 'Should have first section');
    System.assert(html.contains('Section 2'), 'Should have second section');
  }

  @IsTest
  static void testAutoCloseOnEndSection() {
    // Auto-close behavior should still work
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc.section();
    doc.table();
    doc.row();
    doc.cell('Data');
    // Don't explicitly close row or table
    doc.endSection(); // Should auto-close

    String html = doc.toHtml();
    System.assert(html.contains('</tr>'), 'Should close row');
    System.assert(html.contains('</table>'), 'Should close table');
  }

  @IsTest
  static void testNullValuesAllowed() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc.section();
    doc.paragraph(null);
    doc.text(null);
    doc.heading(null);
    doc.table();
    doc.row();
    doc.cell(null);
    doc.endSection();

    String html = doc.toHtml();
    System.assertNotEquals(null, html, 'Should generate HTML with nulls');
  }

  @IsTest
  static void testEmptyStructuresAllowed() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc.section();
    // Empty section
    doc.endSection();

    doc.section();
    doc.table();
    // Empty table (no rows)
    doc.endSection();

    String html = doc.toHtml();
    System.assertNotEquals(null, html, 'Should allow empty structures');
  }

  @IsTest
  static void testCachedBuild() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc.section();
    doc.paragraph('Test');
    doc.endSection();

    Blob pdf1 = doc.toPdf();
    Blob pdf2 = doc.toPdf();

    // Both should be valid (cached)
    System.assertNotEquals(null, pdf1, 'First PDF should be valid');
    System.assertNotEquals(null, pdf2, 'Second PDF should be valid');
  }

  @IsTest
  static void testStackVerification() {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    doc.section();
    doc.table();
    doc.row();
    doc.cell('Data');
    doc.endSection();

    // Stack should be properly managed
    String html = doc.toHtml();
    System.assert(html.contains('</html>'), 'Should properly close document');
  }

  @IsTest
  static void testDocumentBaseStyleIsEscapedInBodyAttribute() {
    // document.base is now emitted as a body{...} CSS rule in the <style> block,
    // not as an inline attribute on <body>. CSS values in a <style> block are raw,
    // not HTML-attribute-escaped.
    DocIntentDocument doc = DocumentTestFixtures.newDoc()
      .withBaseStyles(new StylesWithQuotedFontFamily());

    doc.section().text('x').endSection();

    String html = doc.toHtml();
    System.assert(
      html.contains('body{'),
      'document.base must produce a body CSS rule in the style block'
    );
    System.assert(
      html.contains('font-family:A"B & C'),
      'document.base font-family must appear raw (unescaped) in the CSS style block'
    );
    System.assert(
      !html.contains('<body style='),
      'body element must not carry an inline style attribute'
    );
  }

  private class StylesWithQuotedFontFamily implements DocIntentBaseStyles {
    public Map<String, DocIntentStyle> styles() {
      return new Map<String, DocIntentStyle>{
        'document.base' => new DocIntentStyle().set('font-family', 'A"B & C')
      };
    }
  }
}