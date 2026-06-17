@IsTest
private class StructureValidatorExtensionsTest {
  @IsTest
  static void testValidateCanOpenLayout_SucceedsInSection() {
    DocIntentStructureValidator.validateCanOpenLayout(
      DocIntentNodeType.SECTION
    );
    System.assert(true);
  }

  @IsTest
  static void testValidateCanOpenLayout_FailsInListItem() {
    try {
      DocIntentStructureValidator.validateCanOpenLayout(
        DocIntentNodeType.LIST_ITEM
      );
      System.assert(false, 'Should fail');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('layout()'));
    }
  }

  @IsTest
  static void testValidateCanOpenLayout_FailsInFragment() {
    try {
      DocIntentStructureValidator.validateCanOpenLayout(
        DocIntentNodeType.FRAGMENT
      );
      System.assert(false, 'layout() must be disallowed in fragment context');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('layout()'));
      System.assert(e.getMessage().contains('SECTION'));
      System.assert(e.getMessage().contains('FRAGMENT'));
    }
  }

  @IsTest
  static void testValidateCanAddParagraph_SucceedsInFragment() {
    DocIntentStructureValidator.validateCanAddParagraph(
      DocIntentNodeType.FRAGMENT
    );
    System.assert(true, 'Paragraph should be allowed in fragment');
  }

  @IsTest
  static void testValidateCanAddHeading_SucceedsInFragment() {
    DocIntentStructureValidator.validateCanAddHeading(
      DocIntentNodeType.FRAGMENT
    );
    System.assert(true, 'Heading should be allowed in fragment');
  }

  @IsTest
  static void testValidateListDepth() {
    DocIntentStructureValidator.validateListDepth(3, 3);

    try {
      DocIntentStructureValidator.validateListDepth(4, 3);
      System.assert(false, 'Should fail at depth 4');
    } catch (DocIntentRenderException e) {
      System.assert(e.getMessage().contains('max depth'));
    }
  }
}