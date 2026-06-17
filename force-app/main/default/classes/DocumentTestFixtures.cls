@IsTest
public class DocumentTestFixtures {
  private static final String SAMPLE_URL = 'https://example.com';

  public static DocIntentDocument newDoc() {
    return DocIntentDocument.create();
  }

  public static DocIntentDocument builtDoc() {
    DocIntentDocument doc = newDoc();
    doc.section().text('fixture').endSection();
    doc.toHtml();
    return doc;
  }

  public static void invoke(DocIntentDocument doc, String operation) {
    switch on operation {
      when 'section' {
        doc.section();
      }
      when 'endSection' {
        doc.endSection();
      }
      when 'text' {
        doc.text('x');
      }
      when 'paragraph' {
        doc.paragraph('x');
      }
      when 'heading' {
        doc.heading('x');
      }
      when 'table' {
        doc.table();
      }
      when 'row' {
        doc.row();
      }
      when 'cell' {
        doc.cell('x');
      }
      when 'ul' {
        doc.ul();
      }
      when 'ol' {
        doc.ol();
      }
      when 'li' {
        doc.li();
      }
      when 'endLi' {
        doc.endLi();
      }
      when 'endUl' {
        doc.endUl();
      }
      when 'endOl' {
        doc.endOl();
      }
      when 'image' {
        doc.image(SAMPLE_URL + '/logo.png', 'logo', new DocIntentStyle());
      }
      when 'layout' {
        doc.layout();
      }
      when 'endLayout' {
        doc.endLayout();
      }
      when 'fragment' {
        doc.fragment(6);
      }
      when 'fragmentWidth' {
        doc.fragmentWidth('50%');
      }
      when 'endFragment' {
        doc.endFragment();
      }
      when 'pageBreak' {
        doc.pageBreak();
      }
      when 'lineBreak' {
        doc.lineBreak();
      }
      when 'divider' {
        doc.divider();
      }
      when 'pageNumber' {
        doc.pageNumber();
      }
      when 'pageCount' {
        doc.pageCount();
      }
      when 'caption' {
        doc.caption('cap');
      }
      when 'link' {
        doc.link('Open', SAMPLE_URL);
      }
      when else {
        throw new DocIntentRenderException(
          'Unknown operation in test fixture: ' + operation
        );
      }
    }
  }

  public static void assertContainsAll(
    String actual,
    List<String> expectedTokens,
    String context
  ) {
    for (String token : expectedTokens) {
      System.assert(
        actual.contains(token),
        context + ' missing token: ' + token + ' in: ' + actual
      );
    }
  }

  public static void assertContains(
    String actual,
    String expected,
    String context
  ) {
    System.assert(
      actual.contains(expected),
      context + ' missing token: ' + expected + ' in: ' + actual
    );
  }
}