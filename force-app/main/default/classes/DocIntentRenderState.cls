public class DocIntentRenderState {
  private List<String> chunks = new List<String>();
  private DocIntentRenderStack stack = new DocIntentRenderStack();
  private Map<String, DocIntentStyle> styles = new Map<String, DocIntentStyle>();
  private Map<String, DocIntentSpacing> spacings = new Map<String, DocIntentSpacing>();
  // Pre-computed spacing-as-style per registered spacing name for zero-alloc merge fast path
  private Map<String, DocIntentStyle> spacingStyleCache = new Map<String, DocIntentStyle>();
  private Integer listDepth = 0;

  // Maps registered style names to their CSS class selectors emitted in the <style> block.
  // 'document.base' maps to the body element selector (not a class).
  private static final Map<String, String> STYLE_CLASS_MAP = new Map<String, String>{
    'document.base' => 'body',
    'heading.H1' => 'zx-h1',
    'heading.H2' => 'zx-h2',
    'heading.H3' => 'zx-h3',
    'heading.H4' => 'zx-h4',
    'heading.H5' => 'zx-h5',
    'heading.H6' => 'zx-h6',
    'section.base' => 'zx-section',
    'paragraph.base' => 'zx-p',
    'table.base' => 'zx-table',
    'row.base' => 'zx-row',
    'cell.base' => 'zx-cell',
    'link.base' => 'zx-link',
    'image.base' => 'zx-img',
    'list.ul' => 'zx-ul',
    'list.ol' => 'zx-ol',
    'list.li' => 'zx-li'
  };

  public static final Integer MAX_LIST_DEPTH = 3;

  public DocIntentRenderState(DocIntentBaseStyles baseStyles) {
    if (baseStyles != null && baseStyles.styles() != null) {
      for (String k : baseStyles.styles().keySet()) {
        styles.put(k, baseStyles.styles().get(k));
      }
    }

    registerSpacing(
      'paragraph.base',
      new DocIntentSpacing().marginBottom('8px')
    );
    // Register empty spacing for section.base so the cache covers section() calls too
    registerSpacing('section.base', new DocIntentSpacing());
  }

  // ===== Buffer Management =====

  public void add(String chunk) {
    chunks.add(chunk);
  }

  public String buildHtml() {
    return String.join(chunks, '');
  }

  // ===== Style Registry =====

  public void registerStyle(String name, DocIntentStyle style) {
    styles.put(name, style);
  }

  public DocIntentStyle resolveStyle(String name) {
    if (!styles.containsKey(name)) {
      throw new DocIntentRenderException('Unknown style: ' + name);
    }
    return styles.get(name);
  }

  // Returns null when the style name is not registered, avoiding try/catch overhead.
  public DocIntentStyle resolveStyleOrNull(String name) {
    return styles.get(name);
  }

  public String getDocumentStyleString() {
    DocIntentStyle documentStyle = null;
    try {
      documentStyle = resolveStyle('document.base');
    } catch (Exception e) {
      return null;
    }
    return serializeStyle(documentStyle);
  }

  // ===== Spacing Registry =====

  public void registerSpacing(String name, DocIntentSpacing spacing) {
    spacings.put(name, spacing);
    DocIntentStyle asStyle = new DocIntentStyle();
    for (String k : spacing.properties().keySet()) {
      asStyle.set(k, spacing.properties().get(k));
    }
    spacingStyleCache.put(name, asStyle);
  }

  public DocIntentSpacing resolveSpacing(String name) {
    if (!spacings.containsKey(name)) {
      return new DocIntentSpacing();
    }
    return spacings.get(name);
  }

  // Returns the CSS class name for a registered style name (e.g. 'heading.H1' -> 'zx-h1').
  public String getStyleClass(String name) {
    return STYLE_CLASS_MAP.get(name);
  }

  // Generates the CSS rule block for all registered base styles.
  // Called once during document head construction; result goes inside the <style> tag.
  public String buildStyleBlock() {
    List<String> rules = new List<String>();
    for (String name : STYLE_CLASS_MAP.keySet()) {
      String selector = STYLE_CLASS_MAP.get(name);
      DocIntentStyle baseStyle = styles.get(name);
      DocIntentStyle spacingStyle = spacingStyleCache.get(name);

      DocIntentStyle combined;
      if (spacingStyle != null && baseStyle != null) {
        combined = spacingStyle.mergeWith(baseStyle);
      } else if (baseStyle != null) {
        combined = baseStyle;
      } else if (spacingStyle != null) {
        combined = spacingStyle;
      } else {
        continue;
      }

      String css = combined.toCss();
      if (String.isBlank(css)) {
        continue;
      }
      // document.base → body{...}, everything else → .zx-xxx{...}
      rules.add(
        (selector == 'body' ? 'body' : ('.' + selector)) + '{' + css + '}'
      );
    }
    return String.join(rules, '');
  }

  // ===== Style Merging =====

  public DocIntentStyle mergeStyles(
    DocIntentStyle base,
    DocIntentStyle overridden
  ) {
    if (base == null) {
      return overridden;
    }
    if (overridden == null) {
      return base;
    }
    return base.mergeWith(overridden);
  }

  public DocIntentStyle mergeStyleAndSpacing(
    DocIntentStyle style,
    DocIntentSpacing registeredSpacing
  ) {
    DocIntentSpacing callerSpacing = (style != null)
      ? style.getSpacing()
      : null;
    DocIntentSpacing mergedSpacing = new DocIntentSpacing();

    if (registeredSpacing != null) {
      for (String k : registeredSpacing.properties().keySet()) {
        mergedSpacing.set(k, registeredSpacing.properties().get(k));
      }
    }

    if (callerSpacing != null) {
      for (String k : callerSpacing.properties().keySet()) {
        mergedSpacing.set(k, callerSpacing.properties().get(k));
      }
    }

    DocIntentStyle spacingAsStyle = new DocIntentStyle();
    for (String k : mergedSpacing.properties().keySet()) {
      spacingAsStyle.set(k, mergedSpacing.properties().get(k));
    }

    if (style == null)
      return spacingAsStyle;
    return style.mergeWith(spacingAsStyle);
  }

  // Cached overload: avoids allocating intermediate DocIntentSpacing/DocIntentStyle
  // objects for the common case where the caller style has no spacing override.
  // When style is null and spacingName maps to the cached style, returns it directly
  // (safe — callers never mutate the returned style).
  public DocIntentStyle mergeStyleAndSpacing(
    DocIntentStyle style,
    String spacingName
  ) {
    DocIntentStyle cachedSpacingStyle = spacingStyleCache.get(spacingName);
    if (cachedSpacingStyle == null) {
      return mergeStyleAndSpacing(style, resolveSpacing(spacingName));
    }
    if (style == null) {
      return cachedSpacingStyle;
    }
    DocIntentSpacing callerSpacing = style.getSpacing();
    if (callerSpacing == null || callerSpacing.properties().isEmpty()) {
      return style.mergeWith(cachedSpacingStyle);
    }
    // Caller has explicit spacing overrides — fall back to the full merge path
    return mergeStyleAndSpacing(style, resolveSpacing(spacingName));
  }

  // ===== HTML Generation =====

  public void addOpenTag(String tag, DocIntentStyle style) {
    if (style != null) {
      add(
        '<' + tag + ' style="' + escapeAttribute(serializeStyle(style)) + '">'
      );
      return;
    }
    add('<' + tag + '>');
  }

  // Class-based overload: emits class attribute and optional override inline style.
  public void addOpenTag(String tag, String cssClass, String overrideCss) {
    add('<' + tag + ' class="' + cssClass + '"');
    if (String.isNotBlank(overrideCss)) {
      add(' style="' + escapeAttribute(overrideCss) + '"');
    }
    add('>');
  }

  public void addCloseTag(String tag) {
    add('</' + tag + '>');
  }

  public void addTag(String tag, DocIntentStyle style, String content) {
    add('<' + tag);

    if (style != null) {
      add(' style="' + escapeAttribute(serializeStyle(style)) + '"');
    }

    add('>');
    add(content);
    add('</' + tag + '>');
  }

  // Class-based overload: emits class attribute and optional override inline style.
  public void addTag(
    String tag,
    String cssClass,
    String overrideCss,
    String content
  ) {
    add('<' + tag + ' class="' + cssClass + '"');
    if (String.isNotBlank(overrideCss)) {
      add(' style="' + escapeAttribute(overrideCss) + '"');
    }
    add('>');
    add(content);
    add('</' + tag + '>');
  }

  public String serializeStyle(DocIntentStyle style) {
    if (style == null) {
      return '';
    }
    return style.toCss();
  }

  public String escape(String value) {
    if (value == null)
      return '';
    return value
      .replace('&', '&amp;')
      .replace('<', '&lt;')
      .replace('>', '&gt;')
      .replace('\n', '<br/>')
      .replace('\r', '');
  }

  public String escapeAttribute(String value) {
    if (value == null)
      return '';
    return escape(value).replace('"', '&quot;');
  }

  /**
   * Escape a value for use inside an HTML attribute where the value must not
   * contain literal newlines (e.g. the src attribute of an <img> tag).
   * Unlike escapeAttribute(), this method strips \n and \r instead of
   * converting them to <br/> tags, which would corrupt URLs or base64 data URIs.
   */
  public String escapeAttributeForSrc(String value) {
    if (value == null)
      return '';
    return value
      .replace('&', '&amp;')
      .replace('<', '&lt;')
      .replace('>', '&gt;')
      .replace('\n', '')
      .replace('\r', '')
      .replace('"', '&quot;');
  }
  public Integer currentListDepth() {
    return listDepth;
  }
  public Integer nextListDepth() {
    return listDepth + 1;
  }
  public Integer maxListDepth() {
    return MAX_LIST_DEPTH;
  }
  public void incrementListDepth() {
    listDepth++;
  }
  public void decrementListDepth() {
    if (listDepth > 0) {
      listDepth--;
    }
  }

  // ===== Stack Management =====

  public void pushNode(DocIntentNodeType type) {
    stack.push(type);
  }

  public DocIntentNodeType peekStack() {
    return stack.peek();
  }

  public DocIntentNodeType peekStackOrDocument() {
    return stack.peekOrDocument();
  }

  public void popNode(DocIntentNodeType expected) {
    DocIntentNodeType actual = stack.peek();
    if (actual != expected) {
      String expectedName = expected != null ? expected.name() : 'null';
      String actualName = actual != null ? actual.name() : 'null';
      throw new DocIntentRenderException(
        'Stack mismatch: expected ' + expectedName + ' but was ' + actualName
      );
    }
    stack.pop();
  }

  private void close(DocIntentNodeType type) {
    switch on type {
      when SECTION {
        add('</div>');
      }
      when TABLE {
        add('</table>');
      }
      when ROW {
        add('</tr>');
      }
      when DOCUMENT {
        throw new DocIntentRenderException(
          'Attempted to close DOCUMENT node explicitly'
        );
      }
      when LIST_UL {
        add('</ul>');
        decrementListDepth();
      }
      when LIST_OL {
        add('</ol>');
        decrementListDepth();
      }
      when LIST_ITEM {
        add('</li>');
      }
      when LAYOUT {
        add('</div>');
      }
      when FRAGMENT {
        add('</div>');
      }
    }
  }

  public void closeAllUntil(DocIntentNodeType boundary) {
    while (true) {
      DocIntentNodeType current = stack.peek();

      if (current == null) {
        throw new DocIntentRenderException(
          'Document stack underflow while closing nodes'
        );
      }

      if (current == boundary) {
        return;
      }

      if (current == DocIntentNodeType.DOCUMENT) {
        throw new DocIntentRenderException(
          'Document stack underflow while closing nodes'
        );
      }

      close(stack.pop());
    }
  }

  public void closeCurrentSection() {
    while (true) {
      DocIntentNodeType current = stack.peek();

      if (current == null) {
        throw new DocIntentRenderException('No open section to close');
      }

      if (current == DocIntentNodeType.SECTION) {
        stack.pop();
        add('</div>');
        return;
      }

      if (current == DocIntentNodeType.DOCUMENT) {
        throw new DocIntentRenderException('No open section to close');
      }

      close(stack.pop());
    }
  }
}