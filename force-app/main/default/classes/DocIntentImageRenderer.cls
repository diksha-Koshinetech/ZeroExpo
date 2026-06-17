public class DocIntentImageRenderer {
  public static void render(
    DocIntentRenderState state,
    String src,
    String alt,
    DocIntentStyle style
  ) {
    DocIntentStructureValidator.validateCanOpenImage(
      state.peekStackOrDocument()
    );

    if (String.isBlank(src)) {
      throw new DocIntentRenderException('image() requires non-empty src');
    }

    if (alt == null) {
      throw new DocIntentRenderException(
        'image() requires non-null alt (use empty string "" for decorative images)'
      );
    }

    String safeSrc = state.escapeAttributeForSrc(src);
    String safeAlt = state.escapeAttribute(alt);
    String cssClass = state.getStyleClass('image.base');
    String overrideCss = style != null ? style.toCss() : null;

    String html =
      '<img src="' +
      safeSrc +
      '" alt="' +
      safeAlt +
      '" class="' +
      cssClass +
      '"';
    if (String.isNotBlank(overrideCss)) {
      html += ' style="' + state.escapeAttribute(overrideCss) + '"';
    }
    html += ' />';
    state.add(html);
  }
}