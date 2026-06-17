public class DocIntentStructureValidator {
  // ===== Structure Validation =====

  private static Boolean isSectionLike(DocIntentNodeType current) {
    return current == DocIntentNodeType.SECTION ||
      current == DocIntentNodeType.FRAGMENT;
  }

  private static Boolean isSectionOnly(DocIntentNodeType current) {
    return current == DocIntentNodeType.SECTION;
  }

  private static Boolean isListContainer(DocIntentNodeType current) {
    return current == DocIntentNodeType.LIST_UL ||
      current == DocIntentNodeType.LIST_OL;
  }

  public static void validateCanAddText(DocIntentNodeType current) {
    if (isSectionLike(current) || current == DocIntentNodeType.LIST_ITEM) {
      return;
    }
    throw new DocIntentRenderException(
      formatContextError('text()', null, current)
    );
  }

  public static void validateCanAddParagraph(DocIntentNodeType current) {
    if (isSectionLike(current)) {
      return;
    }
    throw new DocIntentRenderException(
      formatContextError('paragraph()', null, current)
    );
  }

  public static void validateCanAddHeading(DocIntentNodeType current) {
    if (isSectionLike(current)) {
      return;
    }
    throw new DocIntentRenderException(
      formatContextError('heading()', null, current)
    );
  }

  public static void validateCanOpenTable(DocIntentNodeType current) {
    if (!isSectionOnly(current)) {
      throw new DocIntentRenderException(
        formatContextError('table()', DocIntentNodeType.SECTION, current)
      );
    }
  }

  public static void validateCanOpenRow(DocIntentNodeType current) {
    if (current != DocIntentNodeType.TABLE) {
      throw new DocIntentRenderException(
        formatContextError('row()', DocIntentNodeType.TABLE, current)
      );
    }
  }

  public static void validateCanOpenCell(DocIntentNodeType current) {
    if (current != DocIntentNodeType.ROW) {
      throw new DocIntentRenderException(
        formatContextError('cell()', DocIntentNodeType.ROW, current)
      );
    }
  }

  public static void validateCanOpenUl(
    DocIntentNodeType current,
    Integer nextDepth,
    Integer maxDepth
  ) {
    if (!(isSectionLike(current) || current == DocIntentNodeType.LIST_ITEM)) {
      throw new DocIntentRenderException(
        formatContextError('ul()', null, current)
      );
    }
    validateListDepth(nextDepth, maxDepth);
  }

  public static void validateCanOpenOl(
    DocIntentNodeType current,
    Integer nextDepth,
    Integer maxDepth
  ) {
    if (!(isSectionLike(current) || current == DocIntentNodeType.LIST_ITEM)) {
      throw new DocIntentRenderException(
        formatContextError('ol()', null, current)
      );
    }
    validateListDepth(nextDepth, maxDepth);
  }

  public static void validateCanOpenLi(DocIntentNodeType current) {
    if (!isListContainer(current)) {
      throw new DocIntentRenderException(
        formatContextError('li()', null, current)
      );
    }
  }

  public static void validateCanOpenImage(DocIntentNodeType current) {
    if (!isSectionLike(current)) {
      throw new DocIntentRenderException(
        formatContextError('image()', null, current)
      );
    }
  }

  public static void validateCanOpenLayout(DocIntentNodeType current) {
    if (!isSectionOnly(current)) {
      throw new DocIntentRenderException(
        formatContextError('layout()', DocIntentNodeType.SECTION, current)
      );
    }
  }

  public static void validateCanOpenFragment(
    DocIntentNodeType current,
    String operation
  ) {
    if (current != DocIntentNodeType.LAYOUT) {
      throw new DocIntentRenderException(
        formatContextError(operation, DocIntentNodeType.LAYOUT, current)
      );
    }
  }

  public static void validateCanOpenFragment(DocIntentNodeType current) {
    validateCanOpenFragment(current, 'fragment()');
  }

  public static void validateCanAddPrimitive(
    String operation,
    DocIntentNodeType current
  ) {
    if (isSectionLike(current)) {
      return;
    }
    throw new DocIntentRenderException(
      formatContextError(operation, null, current)
    );
  }

  public static void validateCanAddPrimitive(DocIntentNodeType current) {
    validateCanAddPrimitive('primitive()', current);
  }

  public static void validateListDepth(Integer nextDepth, Integer maxDepth) {
    if (nextDepth != null && maxDepth != null && nextDepth > maxDepth) {
      throw new DocIntentRenderException(
        'List nesting exceeds max depth of ' +
          String.valueOf(maxDepth) +
          ' (attempted depth ' +
          String.valueOf(nextDepth) +
          ')'
      );
    }
  }

  // ===== Error Message Formatting =====

  public static String formatContextError(
    String operation,
    DocIntentNodeType expected,
    DocIntentNodeType actual
  ) {
    String expectedName = expected != null ? expected.name() : 'null';
    String actualName = actual != null ? actual.name() : 'DOCUMENT';

    if (expected == null) {
      return operation + ' is not allowed in ' + actualName + ' context';
    }

    return operation +
      ' requires ' +
      expectedName +
      ' context, but current context is ' +
      actualName;
  }
}