public class DocIntentPrimitiveRenderer {
  public static void pageBreak(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanAddPrimitive(
      state.peekStackOrDocument()
    );
    state.add('<div style="page-break-before:always;"></div>');
  }

  public static void lineBreak(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanAddPrimitive(
      state.peekStackOrDocument()
    );
    state.add('<br />');
  }

  public static void divider(DocIntentRenderState state) {
    DocIntentStructureValidator.validateCanAddPrimitive(
      state.peekStackOrDocument()
    );
    state.add('<hr />');
  }

  public static void caption(
    DocIntentRenderState state,
    String value,
    DocIntentStyle style
  ) {
    DocIntentStructureValidator.validateCanAddPrimitive(
      state.peekStackOrDocument()
    );
    state.addTag('figcaption', style, state.escape(value));
  }

  public static void link(
    DocIntentRenderState state,
    String text,
    String href,
    DocIntentStyle style
  ) {
    link(state, text, href, null, style);
  }

  public static void link(
    DocIntentRenderState state,
    String text,
    String href,
    String target,
    DocIntentStyle style
  ) {
    DocIntentStructureValidator.validateCanAddPrimitive(
      state.peekStackOrDocument()
    );

    if (String.isBlank(href)) {
      throw new DocIntentRenderException('link() requires non-empty href');
    }

    String safeHref = state.escapeAttribute(href);
    String safeText = state.escape(text);

    String cssClass = state.getStyleClass('link.base');
    String overrideCss = style != null ? style.toCss() : null;

    String html = '<a href="' + safeHref + '" class="' + cssClass + '"';
    if (String.isNotBlank(target)) {
      html += ' target="' + state.escapeAttribute(target) + '"';
    }
    if (String.isNotBlank(overrideCss)) {
      html += ' style="' + state.escapeAttribute(overrideCss) + '"';
    }
    html += '>' + safeText + '</a>';
    state.add(html);
  }

  /**
   * Emits a span whose ::before pseudo-element resolves to the current page
   * number via the CSS counter(page) function. The counter rule is always
   * emitted in the document head by DocIntentDocument.
   */
  public static void pageNumber(DocIntentRenderState state) {
    pageNumber(state, null);
  }

  public static void pageNumber(
    DocIntentRenderState state,
    DocIntentStyle style
  ) {
    String styleAttr = '';
    if (style != null) {
      String s = state.serializeStyle(style);
      if (String.isNotBlank(s)) {
        styleAttr = ' style="' + state.escapeAttribute(s) + '"';
      }
    }
    state.add('<span data-docintent-counter="page"' + styleAttr + '></span>');
  }

  /**
   * Emits a span whose ::before pseudo-element resolves to the total page
   * count via the CSS counter(pages) function. The counter rule is always
   * emitted in the document head by DocIntentDocument.
   */
  public static void pageCount(DocIntentRenderState state) {
    pageCount(state, null);
  }

  public static void pageCount(
    DocIntentRenderState state,
    DocIntentStyle style
  ) {
    String styleAttr = '';
    if (style != null) {
      String s = state.serializeStyle(style);
      if (String.isNotBlank(s)) {
        styleAttr = ' style="' + state.escapeAttribute(s) + '"';
      }
    }
    state.add('<span data-docintent-counter="pages"' + styleAttr + '></span>');
  }
}