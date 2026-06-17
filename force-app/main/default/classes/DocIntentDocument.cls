public class DocIntentDocument {
  private DocIntentRenderState state;
  private Boolean isBuilt = false;
  private String cachedHtml;
  private DocIntentBaseStyles baseStylesProvider;
  private DocIntentPageSetup pageSetup;
  private String headerHtml;
  private String footerHtml;
  private List<Object> headerNodes;
  private DocIntentNodeRenderer headerNodeRenderer;
  private List<Object> footerNodes;
  private DocIntentNodeRenderer footerNodeRenderer;

  private DocIntentDocument() {
    this.baseStylesProvider = null;
  }

  public static DocIntentDocument create() {
    return new DocIntentDocument();
  }

  public DocIntentDocument withBaseStyles(DocIntentBaseStyles styles) {
    if (state != null) {
      throw new DocIntentRenderException(
        'Cannot set base styles after rendering started'
      );
    }
    this.baseStylesProvider = styles;
    return this;
  }

  public DocIntentDocument withPageSetup(DocIntentPageSetup setup) {
    if (state != null) {
      throw new DocIntentRenderException(
        'Cannot set page setup after rendering started'
      );
    }
    this.pageSetup = setup;
    return this;
  }

  public DocIntentDocument withHeader(String html) {
    if (state != null) {
      throw new DocIntentRenderException(
        'Cannot set header after rendering started'
      );
    }
    this.headerHtml = html;
    return this;
  }

  /**
   * Sets the header as a JSON node list, rendered lazily at build time via
   * the supplied DocIntentNodeRenderer. Preferred over withHeader(String)
   * when the header originates from a JSON schema so the node structure is
   * preserved for the DnD builder.
   */
  public DocIntentDocument withHeader(
    List<Object> nodes,
    DocIntentNodeRenderer renderer
  ) {
    if (state != null) {
      throw new DocIntentRenderException(
        'Cannot set header after rendering started'
      );
    }
    this.headerNodes = nodes;
    this.headerNodeRenderer = renderer;
    return this;
  }

  public DocIntentDocument withFooter(String html) {
    if (state != null) {
      throw new DocIntentRenderException(
        'Cannot set footer after rendering started'
      );
    }
    this.footerHtml = html;
    return this;
  }

  /**
   * Sets the footer as a JSON node list, rendered lazily at build time via
   * the supplied DocIntentNodeRenderer. Preferred over withFooter(String)
   * when the footer originates from a JSON schema so the node structure is
   * preserved for the DnD builder.
   */
  public DocIntentDocument withFooter(
    List<Object> nodes,
    DocIntentNodeRenderer renderer
  ) {
    if (state != null) {
      throw new DocIntentRenderException(
        'Cannot set footer after rendering started'
      );
    }
    this.footerNodes = nodes;
    this.footerNodeRenderer = renderer;
    return this;
  }

  /**
   * Converts running-element HTML that contains page counter spans into a CSS
   * content-property value string suitable for use in an @page margin box.
   *
   * Flying Saucer does not re-evaluate counter(page)/counter(pages) per-page
   * when they appear via ::before pseudo-elements inside position:running()
   * elements. The reliable workaround is to embed counter() calls directly in
   * the @page margin box content property, which this method produces.
   *
   * Returns a CSS content string such as:
   *   "Page " counter(page) " of " counter(pages)
   *
   * Returns empty string if no counter spans are found in the input HTML.
   */
  @TestVisible
  private static String buildPageCounterContent(String html) {
    if (String.isBlank(html) || !html.contains('data-docintent-counter=')) {
      return '';
    }

    // Unique control-character sentinels: U+0001/U+0002 won't appear in HTML
    final String PAGE_SENTINEL = '\u0001P\u0001';
    final String PAGES_SENTINEL = '\u0001Q\u0001';

    // Replace counter spans with sentinels before stripping other HTML tags
    String result = html.replaceAll(
      '<span[^>]*data-docintent-counter="page"[^>]*></span>',
      PAGE_SENTINEL
    );
    result = result.replaceAll(
      '<span[^>]*data-docintent-counter="pages"[^>]*></span>',
      PAGES_SENTINEL
    );

    // Strip remaining HTML tags
    result = result.replaceAll('<[^>]*>', '');

    // Decode common HTML character references
    result = result
      .replace('&amp;', '&')
      .replace('&lt;', '<')
      .replace('&gt;', '>')
      .replace('&nbsp;', ' ')
      .replace('&quot;', '"')
      .replace('&#39;', '\'');

    // Build CSS content value by splitting on sentinel boundaries
    List<String> parts = result.split('\u0001');
    List<String> cssParts = new List<String>();
    for (String part : parts) {
      if (part == 'P') {
        cssParts.add('counter(page)');
      } else if (part == 'Q') {
        cssParts.add('counter(pages)');
      } else {
        // Normalise whitespace runs; skip whitespace-only segments
        String normalised = part.replaceAll('\\s+', ' ');
        if (String.isNotBlank(normalised.trim())) {
          cssParts.add('"' + normalised.replace('"', '\\"') + '"');
        }
      }
    }

    return String.join(cssParts, ' ');
  }

  private void ensureState() {
    if (state != null)
      return;

    DocIntentBaseStyles resolved;
    if (this.baseStylesProvider == null) {
      resolved = new DocIntentDefaultBaseStyles();
    } else {
      resolved = new DocIntentMergedBaseStyles(
        new DocIntentDefaultBaseStyles(),
        this.baseStylesProvider
      );
    }

    // Resolve header/footer HTML — either from a pre-rendered String or by
    // invoking the deferred node renderer (JSON path, preserves node structure
    // until build time so the DnD builder can roundtrip the JSON).
    String resolvedHeaderHtml = headerHtml;
    if (
      headerNodes != null &&
      !headerNodes.isEmpty() &&
      headerNodeRenderer != null
    ) {
      resolvedHeaderHtml = headerNodeRenderer.renderNodesToHtml(headerNodes);
    }
    String resolvedFooterHtml = footerHtml;
    if (
      footerNodes != null &&
      !footerNodes.isEmpty() &&
      footerNodeRenderer != null
    ) {
      resolvedFooterHtml = footerNodeRenderer.renderNodesToHtml(footerNodes);
    }

    // Pre-compute @page counter content for header/footer.
    // Flying Saucer does not update counter(page/pages) per-page inside
    // position:running() elements via ::before. When a running HTML contains
    // counter spans the content must be emitted as an @page margin box content
    // string instead of as a running element pulled via content:element().
    String headerCounterContent = buildPageCounterContent(resolvedHeaderHtml);
    String footerCounterContent = buildPageCounterContent(resolvedFooterHtml);
    Boolean headerUsesMarginBox = String.isNotBlank(headerCounterContent);
    Boolean footerUsesMarginBox = String.isNotBlank(footerCounterContent);

    state = new DocIntentRenderState(resolved);
    state.pushNode(DocIntentNodeType.DOCUMENT);

    // Document head with @page CSS and page counter utility classes
    state.add('<!DOCTYPE html>');
    state.add('<html>');
    state.add('<head>');
    state.add('<style>');

    // Page size and margins (@page rule)
    DocIntentPageSetup resolvedSetup = (pageSetup != null)
      ? pageSetup
      : DocIntentPageSetup.letter();
    state.add(resolvedSetup.toPageCss());

    // Base styles as CSS classes — body{} for document.base, .zx-xxx{} for all others.
    // Elements carry only their override inline styles; the base comes from the class.
    state.add(state.buildStyleBlock());

    // CSS counter rules for page number / page count spans in normal flow.
    // These use attribute selectors — no CSS classes — consistent with the
    // inline-style approach used throughout the engine.
    state.add(
      'span[data-docintent-counter="page"]::before{content:counter(page);}' +
      'span[data-docintent-counter="pages"]::before{content:counter(pages);}'
    );

    // Flying Saucer CSS for repeating table headers and clean cell borders.
    // paginate mode repeats <thead> on each page; separate+border-spacing:0
    // simulates collapsed borders without triggering the Flying Saucer bug
    // where border-collapse:collapse is ignored in paginate mode.
    // :first-child selectors restore the top and left outer edges that the
    // directional-border approach omits from interior cells.
    state.add(
      'table{-fs-table-paginate:paginate;}' +
        'thead{display:table-header-group;}' +
        '.zx-table td,.zx-table th{border-bottom:1px solid #d1d5db;border-right:1px solid #d1d5db;}' +
        '.zx-table tr:first-child td,.zx-table tr:first-child th{border-top:1px solid #d1d5db;}' +
        '.zx-table tr td:first-child,.zx-table tr th:first-child{border-left:1px solid #d1d5db;}'
    );

    // Header: use @page margin box when counter spans present (Flying Saucer
    // caveat); otherwise use the standard running element model.
    if (!String.isBlank(resolvedHeaderHtml)) {
      if (headerUsesMarginBox) {
        state.add('@page{@top-center{content:' + headerCounterContent + ';}}');
      } else {
        state.add(
          '#docintent-header{position:running(docintent-header);}' +
          '@page{@top-center{content:element(docintent-header);}}'
        );
      }
    }

    // Footer: same caveat applies.
    if (!String.isBlank(resolvedFooterHtml)) {
      if (footerUsesMarginBox) {
        state.add(
          '@page{@bottom-center{content:' + footerCounterContent + ';}}'
        );
      } else {
        state.add(
          '#docintent-footer{position:running(docintent-footer);}' +
          '@page{@bottom-center{content:element(docintent-footer);}}'
        );
      }
    }

    state.add('</style>');
    state.add('</head>');

    // Document body — document.base styles come from the body{} rule in the <style> block.
    state.add('<body>');

    // Running element divs — placed at top of body; position:running() removes
    // them from normal flow so they appear only in the @page margin boxes.
    // Skipped when the header/footer uses @page margin box directly (counter
    // path) since there is no running element to embed.
    if (!String.isBlank(resolvedHeaderHtml) && !headerUsesMarginBox) {
      state.add('<div id="docintent-header">' + resolvedHeaderHtml + '</div>');
    }
    if (!String.isBlank(resolvedFooterHtml) && !footerUsesMarginBox) {
      state.add('<div id="docintent-footer">' + resolvedFooterHtml + '</div>');
    }
  }

  // ===== Document Structure =====

  public DocIntentDocument section() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'section() cannot be called after document is built'
      );
    }
    ensureState();
    state.addOpenTag('div', 'zx-section', null);
    state.pushNode(DocIntentNodeType.SECTION);
    return this;
  }

  public DocIntentDocument section(DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'section() cannot be called after document is built'
      );
    }
    ensureState();
    state.addOpenTag('div', 'zx-section', style != null ? style.toCss() : null);
    state.pushNode(DocIntentNodeType.SECTION);
    return this;
  }

  public DocIntentDocument endSection() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'endSection() cannot be called after document is built'
      );
    }
    state.closeCurrentSection();
    return this;
  }

  // ===== Text Content =====

  public DocIntentDocument text(String value) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'text() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddText(state.peekStackOrDocument());

    state.add('<span>');
    state.add(
      DocIntentInlineContentRenderer.escapeWithSafeAnchors(state, value)
    );
    state.add('</span>');
    return this;
  }

  public DocIntentDocument text(String value, DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'text() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddText(state.peekStackOrDocument());

    state.addTag(
      'span',
      style,
      DocIntentInlineContentRenderer.escapeWithSafeAnchors(state, value)
    );
    return this;
  }

  public DocIntentDocument paragraph(String value) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'paragraph() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddParagraph(
      state.peekStackOrDocument()
    );

    state.addTag(
      'p',
      'zx-p',
      null,
      DocIntentInlineContentRenderer.escapeWithSafeAnchors(state, value)
    );
    return this;
  }

  public DocIntentDocument paragraph(String value, DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'paragraph() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddParagraph(
      state.peekStackOrDocument()
    );

    state.addTag(
      'p',
      'zx-p',
      style != null ? style.toCss() : null,
      DocIntentInlineContentRenderer.escapeWithSafeAnchors(state, value)
    );
    return this;
  }

  // ===== Headings =====

  public DocIntentDocument heading(String value) {
    return heading(value, DocIntentHeadingLevel.H1);
  }

  public DocIntentDocument heading(String value, DocIntentHeadingLevel level) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'heading() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddHeading(
      state.peekStackOrDocument()
    );
    DocIntentHeadingRenderer.render(state, value, level);
    return this;
  }

  public DocIntentDocument heading(
    String value,
    DocIntentHeadingLevel level,
    DocIntentStyle style
  ) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'heading() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddHeading(
      state.peekStackOrDocument()
    );
    DocIntentHeadingRenderer.render(state, value, level, style);
    return this;
  }

  // ===== Lists =====

  public DocIntentDocument ul() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'ul() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.openUl(state);
    return this;
  }

  public DocIntentDocument ul(DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'ul() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.openUl(state, style);
    return this;
  }

  public DocIntentDocument ol() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'ol() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.openOl(state);
    return this;
  }

  public DocIntentDocument ol(DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'ol() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.openOl(state, style);
    return this;
  }

  public DocIntentDocument li() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'li() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.openLi(state);
    return this;
  }

  public DocIntentDocument endLi() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'endLi() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.closeLi(state);
    return this;
  }

  public DocIntentDocument endUl() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'endUl() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.closeUl(state);
    return this;
  }

  public DocIntentDocument endOl() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'endOl() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentListRenderer.closeOl(state);
    return this;
  }

  // ===== Image =====

  public DocIntentDocument image(String src, String alt, DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'image() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentImageRenderer.render(state, src, alt, style);
    return this;
  }

  // ===== Layout =====

  public DocIntentDocument layout() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'layout() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentLayoutRenderer.openLayout(state);
    return this;
  }

  public DocIntentDocument endLayout() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'endLayout() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentLayoutRenderer.closeLayout(state);
    return this;
  }

  public DocIntentDocument fragment(Integer span) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'fragment() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentLayoutRenderer.openFragment(
      state,
      DocIntentLayoutScale.span(span),
      'fragment()'
    );
    return this;
  }

  public DocIntentDocument fragmentWidth(String widthPercent) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'fragmentWidth() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentLayoutRenderer.openFragment(
      state,
      widthPercent,
      'fragmentWidth()'
    );
    return this;
  }

  public DocIntentDocument fragmentWidth(
    String widthPercent,
    String backgroundColor
  ) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'fragmentWidth() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentLayoutRenderer.openFragment(
      state,
      widthPercent,
      backgroundColor,
      'fragmentWidth()'
    );
    return this;
  }

  public DocIntentDocument endFragment() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'endFragment() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentLayoutRenderer.closeFragment(state);
    return this;
  }

  // ===== Primitives =====

  public DocIntentDocument pageBreak() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'pageBreak() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentPrimitiveRenderer.pageBreak(state);
    return this;
  }

  public DocIntentDocument lineBreak() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'lineBreak() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentPrimitiveRenderer.lineBreak(state);
    return this;
  }

  public DocIntentDocument divider() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'divider() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentPrimitiveRenderer.divider(state);
    return this;
  }

  /**
   * Emits a span whose CSS ::before pseudo-element resolves to the current
   * page number via the CSS counter(page) function.
   * Requires Flying Saucer / Blob.toPdf() to render — not meaningful in HTML preview.
   */
  public DocIntentDocument pageNumber() {
    return pageNumber(null);
  }

  public DocIntentDocument pageNumber(DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'pageNumber() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddPrimitive(
      state.peekStackOrDocument()
    );
    DocIntentPrimitiveRenderer.pageNumber(state, style);
    return this;
  }

  /**
   * Emits a span whose CSS ::before pseudo-element resolves to the total page
   * count via the CSS counter(pages) function.
   * Requires Flying Saucer / Blob.toPdf() to render — not meaningful in HTML preview.
   */
  public DocIntentDocument pageCount() {
    return pageCount(null);
  }

  public DocIntentDocument pageCount(DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'pageCount() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanAddPrimitive(
      state.peekStackOrDocument()
    );
    DocIntentPrimitiveRenderer.pageCount(state, style);
    return this;
  }

  public DocIntentDocument caption(String value) {
    return caption(value, null);
  }

  public DocIntentDocument caption(String value, DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'caption() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentPrimitiveRenderer.caption(state, value, style);
    return this;
  }

  public DocIntentDocument link(String text, String href) {
    return link(text, href, null, null);
  }

  public DocIntentDocument link(String text, String href, String target) {
    return link(text, href, target, null);
  }

  public DocIntentDocument link(
    String text,
    String href,
    DocIntentStyle style
  ) {
    return link(text, href, null, style);
  }

  public DocIntentDocument link(
    String text,
    String href,
    String target,
    DocIntentStyle style
  ) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'link() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentPrimitiveRenderer.link(state, text, href, target, style);
    return this;
  }

  // ===== Tables =====

  public DocIntentDocument table() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'table() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.openTable(state);
    return this;
  }

  public DocIntentDocument table(DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'table() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.openTable(state, style);
    return this;
  }

  public DocIntentDocument row() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'row() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.openRow(state);
    return this;
  }

  public DocIntentDocument row(DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'row() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.openRow(state, style);
    return this;
  }

  public DocIntentDocument cell(String value) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'cell() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanOpenCell(
      state.peekStackOrDocument()
    );
    DocIntentTableRenderer.cell(state, value);
    return this;
  }

  public DocIntentDocument cell(String value, DocIntentStyle style) {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'cell() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentStructureValidator.validateCanOpenCell(
      state.peekStackOrDocument()
    );
    DocIntentTableRenderer.cell(state, value, style);
    return this;
  }

  public DocIntentDocument openTableHeader() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'openTableHeader() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.openTableHeader(state);
    return this;
  }

  public DocIntentDocument closeTableHeader() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'closeTableHeader() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.closeTableHeader(state);
    return this;
  }

  public DocIntentDocument openTableBody() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'openTableBody() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.openTableBody(state);
    return this;
  }

  public DocIntentDocument closeTableBody() {
    if (isBuilt) {
      throw new DocIntentRenderException(
        'closeTableBody() cannot be called after document is built'
      );
    }
    ensureState();
    DocIntentTableRenderer.closeTableBody(state);
    return this;
  }

  // ===== Output =====

  private void ensureBuilt() {
    if (isBuilt)
      return;
    ensureState();
    state.closeAllUntil(DocIntentNodeType.DOCUMENT);
    state.add('</body>');
    state.add('</html>');
    cachedHtml = state.buildHtml();
    isBuilt = true;
  }

  public Blob toPdf() {
    ensureBuilt();
    return Blob.toPdf(cachedHtml);
  }

  public String toHtml() {
    ensureBuilt();
    return cachedHtml;
  }
}