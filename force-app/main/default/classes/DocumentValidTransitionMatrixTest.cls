@IsTest
private class DocumentValidTransitionMatrixTest {
  private class ValidScenario {
    String name;
    String key;
    List<String> expectedSnippets;

    ValidScenario(String name, String key, List<String> expectedSnippets) {
      this.name = name;
      this.key = key;
      this.expectedSnippets = expectedSnippets;
    }
  }

  @IsTest
  static void testValidTransitionMatrixProducesExpectedHtml() {
    List<ValidScenario> scenarios = new List<ValidScenario>{
      new ValidScenario(
        'section text paragraph heading',
        'sectionTextParagraphHeading',
        new List<String>{ '<div', '<span>x</span>', '<p', '<h1' }
      ),
      new ValidScenario(
        'table row cell flow',
        'tableRowCellFlow',
        new List<String>{ '<table', '<tr', '<td', 'A1', 'A2' }
      ),
      new ValidScenario(
        'unordered list flow',
        'unorderedListFlow',
        new List<String>{ '<ul', '<li', 'Item A', 'Item B' }
      ),
      new ValidScenario(
        'layout and fragments',
        'layoutAndFragments',
        new List<String>{
          'display:table',
          'display:table-cell',
          'Left',
          'Right'
        }
      ),
      new ValidScenario(
        'primitives and link',
        'primitivesAndLink',
        new List<String>{
          '<hr />',
          '<br />',
          '<figcaption>Caption</figcaption>',
          '<a href="https://example.com"'
        }
      ),
      new ValidScenario(
        'auto close nested table',
        'autoCloseNestedTable',
        new List<String>{ '</tr>', '</table>', '</div>' }
      )
    };

    for (ValidScenario scenario : scenarios) {
      String html = runValidScenario(scenario.key);
      DocumentTestFixtures.assertContainsAll(
        html,
        scenario.expectedSnippets,
        'Scenario ' + scenario.name
      );
      DocumentTestFixtures.assertContains(
        html,
        '</html>',
        'Scenario ' + scenario.name + ' should close html'
      );
    }
  }

  private static String runValidScenario(String key) {
    DocIntentDocument doc = DocumentTestFixtures.newDoc();

    switch on key {
      when 'sectionTextParagraphHeading' {
        doc.section().text('x').paragraph('p').heading('h').endSection();
      }
      when 'tableRowCellFlow' {
        doc.section().table().row().cell('A1').cell('A2').endSection();
      }
      when 'unorderedListFlow' {
        doc
          .section()
          .ul()
          .li()
          .text('Item A')
          .endLi()
          .li()
          .text('Item B')
          .endLi()
          .endUl()
          .endSection();
      }
      when 'layoutAndFragments' {
        doc
          .section()
          .layout()
          .fragment(6)
          .text('Left')
          .endFragment()
          .fragmentWidth('50%')
          .text('Right')
          .endFragment()
          .endLayout()
          .endSection();
      }
      when 'primitivesAndLink' {
        doc
          .section()
          .lineBreak()
          .divider()
          .caption('Caption')
          .link('Open', 'https://example.com')
          .endSection();
      }
      when 'autoCloseNestedTable' {
        // endSection() should auto-close row and table.
        doc.section().table().row().cell('Data').endSection();
      }
      when else {
        throw new DocIntentRenderException(
          'Unknown valid scenario key: ' + key
        );
      }
    }

    return doc.toHtml();
  }
}