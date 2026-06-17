public class DocIntentDefaultBaseStyles implements DocIntentBaseStyles {
  @AuraEnabled(cacheable=true)
  public static Map<String, String> getStyleByKey(String key) {
    if (String.isBlank(key)) {
      return new Map<String, String>();
    }

    DocIntentStyle style = new DocIntentDefaultBaseStyles().styles().get(key);
    return style == null ? new Map<String, String>() : style.properties();
  }

  public Map<String, DocIntentStyle> styles() {
    Map<String, DocIntentStyle> m = new Map<String, DocIntentStyle>();

    m.put(
      'document.base',
      new DocIntentStyle()
        .set('font-family', 'sans-serif')
        .set('font-size', '14px')
        .set('color', '#000000')
        .set('margin', '0')
        .set('padding', '0')
    );

    m.put(
      'heading.H1',
      new DocIntentStyle()
        .set('font-size', '21px')
        .set('font-weight', 'bold')
        .set('margin-bottom', '8px')
    );

    m.put(
      'heading.H2',
      new DocIntentStyle()
        .set('font-size', '17px')
        .set('font-weight', 'bold')
        .set('margin-bottom', '7px')
    );

    m.put(
      'heading.H3',
      new DocIntentStyle()
        .set('font-size', '16px')
        .set('font-weight', 'bold')
        .set('font-style', 'italic')
        .set('margin-bottom', '6px')
    );

    m.put(
      'heading.H4',
      new DocIntentStyle()
        .set('font-size', '15px')
        .set('font-weight', 'bold')
        .set('margin-bottom', '5px')
    );

    m.put(
      'heading.H5',
      new DocIntentStyle()
        .set('font-size', '14px')
        .set('font-weight', 'bold')
        .set('margin-bottom', '4px')
    );

    m.put(
      'heading.H6',
      new DocIntentStyle()
        .set('font-size', '13px')
        .set('font-weight', 'bold')
        .set('margin-bottom', '3px')
    );

    m.put(
      'table.base',
      new DocIntentStyle()
        .set('border-collapse', 'collapse')
        .set('width', '100%')
        .set('border', '1px solid #d1d5db')
    );

    m.put('row.base', new DocIntentStyle().set('page-break-inside', 'avoid'));

    m.put(
      'cell.base',
      new DocIntentStyle()
        .set('border', '1px solid #d1d5db')
        .set('padding', '8px')
    );

    m.put(
      'link.base',
      new DocIntentStyle()
        .set('color', '#2563eb')
        .set('text-decoration', 'underline')
    );

    m.put(
      'image.base',
      new DocIntentStyle()
        .set('width', '100%')
        .set('border', '1px solid #d1d5db')
    );

    m.put('list.ul', new DocIntentStyle().set('padding-left', '20px'));

    m.put('list.ol', new DocIntentStyle().set('padding-left', '20px'));

    m.put('list.li', new DocIntentStyle().set('margin-bottom', '4px'));

    m.put('section.base', new DocIntentStyle());

    return m;
  }
}