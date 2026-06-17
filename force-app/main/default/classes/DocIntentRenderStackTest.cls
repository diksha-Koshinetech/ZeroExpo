@IsTest
private class DocIntentRenderStackTest {
  // ===== push and peek Tests =====

  @IsTest
  static void testPushAndPeek() {
    DocIntentRenderStack stack = new DocIntentRenderStack();

    // Initially empty
    System.assertEquals(null, stack.peek(), 'Empty stack should return null');

    // Push DOCUMENT
    stack.push(DocIntentNodeType.DOCUMENT);
    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      stack.peek(),
      'Should peek DOCUMENT'
    );

    // Push SECTION
    stack.push(DocIntentNodeType.SECTION);
    System.assertEquals(
      DocIntentNodeType.SECTION,
      stack.peek(),
      'Should peek SECTION'
    );

    // Push TABLE
    stack.push(DocIntentNodeType.TABLE);
    System.assertEquals(
      DocIntentNodeType.TABLE,
      stack.peek(),
      'Should peek TABLE'
    );
  }

  // ===== peekOrDocument Tests =====

  @IsTest
  static void testPeekOrDocument_EmptyStack() {
    DocIntentRenderStack stack = new DocIntentRenderStack();

    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      stack.peekOrDocument(),
      'Empty stack should return DOCUMENT'
    );
  }

  @IsTest
  static void testPeekOrDocument_WithNodes() {
    DocIntentRenderStack stack = new DocIntentRenderStack();

    stack.push(DocIntentNodeType.SECTION);
    System.assertEquals(
      DocIntentNodeType.SECTION,
      stack.peekOrDocument(),
      'Should return actual node when present'
    );

    stack.push(DocIntentNodeType.TABLE);
    System.assertEquals(
      DocIntentNodeType.TABLE,
      stack.peekOrDocument(),
      'Should return top node'
    );
  }

  // ===== pop Tests =====

  @IsTest
  static void testPop() {
    DocIntentRenderStack stack = new DocIntentRenderStack();

    stack.push(DocIntentNodeType.DOCUMENT);
    stack.push(DocIntentNodeType.SECTION);
    stack.push(DocIntentNodeType.TABLE);

    // Pop TABLE
    DocIntentNodeType popped = stack.pop();
    System.assertEquals(DocIntentNodeType.TABLE, popped, 'Should pop TABLE');
    System.assertEquals(
      DocIntentNodeType.SECTION,
      stack.peek(),
      'Should now peek SECTION'
    );

    // Pop SECTION
    popped = stack.pop();
    System.assertEquals(
      DocIntentNodeType.SECTION,
      popped,
      'Should pop SECTION'
    );
    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      stack.peek(),
      'Should now peek DOCUMENT'
    );

    // Pop DOCUMENT
    popped = stack.pop();
    System.assertEquals(
      DocIntentNodeType.DOCUMENT,
      popped,
      'Should pop DOCUMENT'
    );
    System.assertEquals(null, stack.peek(), 'Stack should be empty');
  }

  // ===== Nested Stack Operations =====

  @IsTest
  static void testNestedOperations() {
    DocIntentRenderStack stack = new DocIntentRenderStack();

    // Simulate document structure
    stack.push(DocIntentNodeType.DOCUMENT);
    stack.push(DocIntentNodeType.SECTION);
    stack.push(DocIntentNodeType.TABLE);
    stack.push(DocIntentNodeType.ROW);

    System.assertEquals(
      DocIntentNodeType.ROW,
      stack.peek(),
      'Should be at ROW level'
    );

    // Close row
    stack.pop();
    System.assertEquals(
      DocIntentNodeType.TABLE,
      stack.peek(),
      'Should return to TABLE'
    );

    // Open another row
    stack.push(DocIntentNodeType.ROW);
    System.assertEquals(
      DocIntentNodeType.ROW,
      stack.peek(),
      'Should be at new ROW'
    );

    // Close row and table
    stack.pop(); // ROW
    stack.pop(); // TABLE
    System.assertEquals(
      DocIntentNodeType.SECTION,
      stack.peek(),
      'Should return to SECTION'
    );
  }
}