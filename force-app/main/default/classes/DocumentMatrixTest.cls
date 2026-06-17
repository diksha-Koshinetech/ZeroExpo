@IsTest
private class DocumentMatrixTest {
  private class Scenario {
    String name;
    String key;
    List<String> expectedTokens;

    Scenario(String name, String key, List<String> expectedTokens) {
      this.name = name;
      this.key = key;
      this.expectedTokens = expectedTokens;
    }
  }

  @IsTest
  static void testLifecycleGuardMatrixAfterBuild() {
    DocIntentDocument doc = DocumentTestFixtures.builtDoc();

    List<String> operations = new List<String>{
      'section',
      'endSection',
      'text',
      'paragraph',
      'heading',
      'table',
      'row',
      'cell',
      'ul',
      'ol',
      'li',
      'endLi',
      'endUl',
      'endOl',
      'image',
      'layout',
      'endLayout',
      'fragment',
      'fragmentWidth',
      'endFragment',
      'pageBreak',
      'lineBreak',
      'divider',
      'caption',
      'link'
    };

    for (String op : operations) {
      assertOperationFailsAfterBuild(doc, op);
    }
  }

  @IsTest
  static void testStructureAndInputValidationMatrix() {
    List<Scenario> scenarios = new List<Scenario>{
      new Scenario(
        'table outside section',
        'tableOutsideSection',
        new List<String>{ 'table()', 'SECTION', 'DOCUMENT' }
      ),
      new Scenario(
        'row outside table',
        'rowOutsideTable',
        new List<String>{ 'row()', 'TABLE', 'SECTION' }
      ),
      new Scenario(
        'cell outside row',
        'cellOutsideRow',
        new List<String>{ 'cell()', 'ROW', 'TABLE' }
      ),
      new Scenario(
        'li outside list',
        'liOutsideList',
        new List<String>{ 'li()' }
      ),
      new Scenario(
        'image inside list item',
        'imageInsideListItem',
        new List<String>{ 'image()', 'LIST_ITEM' }
      ),
      new Scenario(
        'nested layout',
        'nestedLayout',
        new List<String>{ 'layout()', 'SECTION', 'FRAGMENT' }
      ),
      new Scenario(
        'list depth limit',
        'listDepthLimit',
        new List<String>{ 'max depth' }
      ),
      new Scenario(
        'invalid fragment width',
        'invalidFragmentWidth',
        new List<String>{ 'percentage value' }
      ),
      new Scenario(
        'blank link href',
        'blankLinkHref',
        new List<String>{ 'non-empty href' }
      )
    };

    for (Scenario scenario : scenarios) {
      assertMatrixScenarioFails(scenario);
    }
  }

  private static void assertOperationFailsAfterBuild(
    DocIntentDocument doc,
    String op
  ) {
    try {
      DocumentTestFixtures.invoke(doc, op);
      System.assert(false, 'Expected operation to fail after build: ' + op);
    } catch (DocIntentRenderException e) {
      DocumentTestFixtures.assertContains(
        e.getMessage(),
        op + '()',
        'Expected method token in error for ' + op
      );
      DocumentTestFixtures.assertContains(
        e.getMessage(),
        'after document is built',
        'Expected lifecycle guard message for ' + op
      );
    }
  }

  private static void assertMatrixScenarioFails(Scenario scenario) {
    try {
      runScenario(scenario.key);
      System.assert(false, 'Expected scenario failure: ' + scenario.name);
    } catch (DocIntentRenderException e) {
      DocumentTestFixtures.assertContainsAll(
        e.getMessage(),
        scenario.expectedTokens,
        'Scenario ' + scenario.name
      );
    }
  }

  private static void runScenario(String key) {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    switch on key {
      when 'tableOutsideSection' {
        doc.table();
      }
      when 'rowOutsideTable' {
        doc.section().row();
      }
      when 'cellOutsideRow' {
        doc.section().table().cell('x');
      }
      when 'liOutsideList' {
        doc.section().li();
      }
      when 'imageInsideListItem' {
        doc
          .section()
          .ul()
          .li()
          .image('https://example.com/logo.png', 'x', new DocIntentStyle());
      }
      when 'nestedLayout' {
        doc.section().layout().fragment(6).layout();
      }
      when 'listDepthLimit' {
        doc.section().ul().li().ul().li().ul().li().ul();
      }
      when 'invalidFragmentWidth' {
        doc.section().layout().fragmentWidth('30px');
      }
      when 'blankLinkHref' {
        doc.section().link('Open', '');
      }
      when else {
        throw new DocIntentRenderException('Unknown scenario key: ' + key);
      }
    }
  }
}