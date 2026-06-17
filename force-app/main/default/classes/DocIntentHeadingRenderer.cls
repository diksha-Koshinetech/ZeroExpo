public class DocIntentHeadingRenderer {
  public static void render(
    DocIntentRenderState state,
    String value,
    DocIntentHeadingLevel level
  ) {
    state.addTag(
      toTag(level),
      state.getStyleClass('heading.' + level.name()),
      null,
      DocIntentInlineContentRenderer.escapeWithSafeAnchors(state, value)
    );
  }

  public static void render(
    DocIntentRenderState state,
    String value,
    DocIntentHeadingLevel level,
    DocIntentStyle style
  ) {
    state.addTag(
      toTag(level),
      state.getStyleClass('heading.' + level.name()),
      style != null ? style.toCss() : null,
      DocIntentInlineContentRenderer.escapeWithSafeAnchors(state, value)
    );
  }

  private static String toTag(DocIntentHeadingLevel level) {
    switch on level {
      when H1 {
        return 'h1';
      }
      when H2 {
        return 'h2';
      }
      when H3 {
        return 'h3';
      }
      when H4 {
        return 'h4';
      }
      when H5 {
        return 'h5';
      }
      when H6 {
        return 'h6';
      }
    }
    // logically unreachable
    return 'h1';
  }
}