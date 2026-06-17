public class DocIntentStyle {
  private Map<String, String> props = new Map<String, String>();
  private DocIntentSpacing spacingObj;
  private String cachedCss;

  public DocIntentStyle() {
  }

  // ===== Core API =====

  // Spacing composition - replaces previous spacing
  public DocIntentStyle spacing(DocIntentSpacing s) {
    this.spacingObj = s;
    return this;
  }

  public DocIntentSpacing getSpacing() {
    if (spacingObj == null) {
      return null;
    }
    return spacingObj.mergeWith(null);
  }

  public DocIntentStyle set(String key, String value) {
    props.put(key, value);
    cachedCss = null;
    return this;
  }

  public Map<String, String> properties() {
    return new Map<String, String>(props);
  }

  // Serializes props to a CSS string. Result is cached — subsequent calls on
  // the same (unmodified) instance return the cached string at zero cost.
  public String toCss() {
    if (cachedCss != null) {
      return cachedCss;
    }
    if (props.isEmpty()) {
      cachedCss = '';
      return cachedCss;
    }
    List<String> parts = new List<String>();
    for (String key : props.keySet()) {
      parts.add(key + ':' + props.get(key));
    }
    cachedCss = String.join(parts, ';');
    return cachedCss;
  }

  // Creates a style whose toCss() returns the given string at O(1) cost.
  // props is intentionally left empty — only safe for the class-based render
  // path where mergeWith() is never called on the returned instance.
  public static DocIntentStyle fromCss(String css) {
    DocIntentStyle s = new DocIntentStyle();
    s.cachedCss = String.isBlank(css) ? '' : css;
    return s;
  }

  public DocIntentStyle mergeWith(DocIntentStyle other) {
    DocIntentStyle merged = new DocIntentStyle();
    // Merge strategy: start with this instance as the base, then override
    // with properties from 'other' if provided. This allows callers to
    // layer styles, with the argument taking precedence over the receiver.
    merged.props.putAll(this.props);
    merged.spacingObj = this.spacingObj;
    // If another style is provided, let its properties and spacing override.
    if (other != null) {
      merged.props.putAll(other.props);
      if (other.spacingObj != null) {
        merged.spacingObj = other.spacingObj;
      }
    }
    return merged;
  }

  // ===== Typography =====

  public DocIntentStyle fontFamily(String v) {
    return set('font-family', v);
  }

  public DocIntentStyle fontSize(String v) {
    return set('font-size', v);
  }

  public DocIntentStyle fontWeight(String v) {
    return set('font-weight', v);
  }

  public DocIntentStyle lineHeight(String v) {
    return set('line-height', v);
  }

  public DocIntentStyle textAlign(String v) {
    return set('text-align', v);
  }

  // ===== Text Decoration =====

  public DocIntentStyle bold() {
    return set('font-weight', 'bold');
  }

  public DocIntentStyle italic() {
    return set('font-style', 'italic');
  }

  public DocIntentStyle underline() {
    addTextDecoration('underline');
    return this;
  }

  public DocIntentStyle strike() {
    addTextDecoration('line-through');
    return this;
  }

  // Helper to combine multiple text-decoration values (e.g., "underline line-through").
  private void addTextDecoration(String decoration) {
    String existing = props.get('text-decoration');
    if (String.isBlank(existing)) {
      set('text-decoration', decoration);
      return;
    }
    // Avoid adding duplicate decorations.
    List<String> parts = existing.split('\\s+');
    Boolean alreadyPresent = false;
    for (String part : parts) {
      if (part.equals(decoration)) {
        alreadyPresent = true;
        break;
      }
    }
    if (!alreadyPresent) {
      set('text-decoration', existing + ' ' + decoration);
    }
  }

  // ===== Color =====

  public DocIntentStyle color(String v) {
    return set('color', v);
  }

  public DocIntentStyle backgroundColor(String v) {
    return set('background-color', v);
  }

  // ===== Spacing =====

  // Margin
  public DocIntentStyle margin(String v) {
    return set('margin', v);
  }

  public DocIntentStyle marginTop(String v) {
    return set('margin-top', v);
  }

  public DocIntentStyle marginBottom(String v) {
    return set('margin-bottom', v);
  }

  public DocIntentStyle marginLeft(String v) {
    return set('margin-left', v);
  }

  public DocIntentStyle marginRight(String v) {
    return set('margin-right', v);
  }

  // Padding
  public DocIntentStyle padding(String v) {
    return set('padding', v);
  }

  public DocIntentStyle paddingTop(String v) {
    return set('padding-top', v);
  }

  public DocIntentStyle paddingBottom(String v) {
    return set('padding-bottom', v);
  }

  public DocIntentStyle paddingLeft(String v) {
    return set('padding-left', v);
  }

  public DocIntentStyle paddingRight(String v) {
    return set('padding-right', v);
  }

  // ===== Border =====

  public DocIntentStyle border(String v) {
    return set('border', v);
  }

  public DocIntentStyle borderTop(String v) {
    return set('border-top', v);
  }

  public DocIntentStyle borderBottom(String v) {
    return set('border-bottom', v);
  }

  public DocIntentStyle borderColor(String v) {
    return set('border-color', v);
  }

  public DocIntentStyle borderWidth(String v) {
    return set('border-width', v);
  }

  public DocIntentStyle borderStyle(String v) {
    return set('border-style', v);
  }

  // ===== Layout =====

  public DocIntentStyle width(String v) {
    return set('width', v);
  }

  public DocIntentStyle height(String v) {
    return set('height', v);
  }

  public DocIntentStyle verticalAlign(String v) {
    return set('vertical-align', v);
  }

  public DocIntentStyle whiteSpace(String v) {
    return set('white-space', v);
  }
}