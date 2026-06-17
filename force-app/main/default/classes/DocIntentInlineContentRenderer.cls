public with sharing class DocIntentInlineContentRenderer {
  private static final Pattern SAFE_ANCHOR_PATTERN = Pattern.compile(
    '(?i)<a\\s+href="([^"]*)"\\s+target="_blank"\\s+style="[^"]*">(.*?)</a>'
  );

  public static String escapeWithSafeAnchors(
    DocIntentRenderState state,
    String value
  ) {
    String source = value == null ? '' : value;
    return renderFormattedChunk(state, source);
  }

  private static String renderFormattedChunk(
    DocIntentRenderState state,
    String source
  ) {
    if (String.isEmpty(source)) {
      return '';
    }

    List<String> chunks = new List<String>();
    Integer cursor = 0;
    Integer length = source.length();

    while (cursor < length) {
      InlineMatch match = findNextInlineMatch(source, cursor);

      if (match == null) {
        chunks.add(state.escape(source.substring(cursor)));
        break;
      }

      if (match.startIndex > cursor) {
        chunks.add(state.escape(source.substring(cursor, match.startIndex)));
      }

      if (match.isAnchor) {
        chunks.add(renderAnchorMatch(state, match));
      } else {
        chunks.add(
          '<' +
            match.tag +
            '>' +
            renderFormattedChunk(state, match.content) +
            '</' +
            match.tag +
            '>'
        );
      }
      cursor = match.endIndex;
    }

    return String.join(chunks, '');
  }

  private static InlineMatch findNextInlineMatch(
    String source,
    Integer cursor
  ) {
    Integer length = source.length();
    String lowerSource = source.toLowerCase();

    for (Integer i = cursor; i < length; i++) {
      InlineMatch match;

      if (startsWithAt(source, '<', i)) {
        match = matchSafeAnchor(source, i);
        if (match != null) {
          return match;
        }

        match = matchHtmlTag(lowerSource, source, i, '<u>', '</u>', 'u');
        if (match != null) {
          return match;
        }

        match = matchHtmlTag(lowerSource, source, i, '<ins>', '</ins>', 'u');
        if (match != null) {
          return match;
        }

        match = matchHtmlTag(lowerSource, source, i, '<s>', '</s>', 's');
        if (match != null) {
          return match;
        }

        match = matchHtmlTag(lowerSource, source, i, '<del>', '</del>', 's');
        if (match != null) {
          return match;
        }
      } else if (startsWithAt(source, '*', i)) {
        match = matchDelimited(source, i, '**', 'strong');
        if (match != null) {
          return match;
        }

        match = matchDelimited(source, i, '*', 'em');
        if (match != null) {
          return match;
        }
      } else if (startsWithAt(source, '_', i)) {
        match = matchDelimited(source, i, '__', 'strong');
        if (match != null) {
          return match;
        }

        match = matchDelimited(source, i, '_', 'em');
        if (match != null) {
          return match;
        }
      } else if (startsWithAt(source, '~', i)) {
        match = matchDelimited(source, i, '~~', 's');
        if (match != null) {
          return match;
        }
      } else if (startsWithAt(source, '+', i)) {
        match = matchDelimited(source, i, '++', 'u');
        if (match != null) {
          return match;
        }
      }
    }

    return null;
  }

  private static InlineMatch matchSafeAnchor(String source, Integer start) {
    String candidate = source.substring(start);
    Matcher matcher = SAFE_ANCHOR_PATTERN.matcher(candidate);

    if (!matcher.find() || matcher.start() != 0) {
      return null;
    }

    return new InlineMatch(
      start,
      start + matcher.end(),
      null,
      matcher.group(2),
      matcher.group(1)
    );
  }

  private static String renderAnchorMatch(
    DocIntentRenderState state,
    InlineMatch match
  ) {
    String safeLabel = renderFormattedChunk(state, match.content);

    if (String.isBlank(match.href) || !isSupportedHref(match.href)) {
      return safeLabel;
    }

    return '<a href="' +
      state.escapeAttribute(match.href) +
      '" target="_blank" style="color:#007bff; text-decoration:underline;">' +
      safeLabel +
      '</a>';
  }

  private static InlineMatch matchDelimited(
    String source,
    Integer start,
    String delimiter,
    String tag
  ) {
    if (!startsWithAt(source, delimiter, start)) {
      return null;
    }

    Integer contentStart = start + delimiter.length();
    Integer contentEnd = source.indexOf(delimiter, contentStart);
    if (contentEnd <= contentStart) {
      return null;
    }

    if (
      delimiter.length() == 1 &&
      contentStart < source.length() &&
      startsWithAt(source, delimiter, contentStart)
    ) {
      return null;
    }

    return new InlineMatch(
      start,
      contentEnd + delimiter.length(),
      tag,
      source.substring(contentStart, contentEnd)
    );
  }

  private static InlineMatch matchHtmlTag(
    String lowerSource,
    String source,
    Integer start,
    String openTag,
    String closeTag,
    String outputTag
  ) {
    if (!startsWithAt(lowerSource, openTag, start)) {
      return null;
    }

    Integer contentStart = start + openTag.length();
    Integer contentEnd = lowerSource.indexOf(closeTag, contentStart);
    if (contentEnd <= contentStart) {
      return null;
    }

    return new InlineMatch(
      start,
      contentEnd + closeTag.length(),
      outputTag,
      source.substring(contentStart, contentEnd)
    );
  }

  private static Boolean startsWithAt(
    String source,
    String token,
    Integer start
  ) {
    Integer endIndex = start + token.length();
    return start >= 0 &&
      endIndex <= source.length() &&
      source.substring(start, endIndex) == token;
  }

  private static Boolean isSupportedHref(String href) {
    String normalized = href == null ? '' : href.trim().toLowerCase();
    if (String.isBlank(normalized)) {
      return false;
    }

    return (normalized.startsWith('http://') ||
    normalized.startsWith('https://') ||
    normalized.startsWith('mailto:'));
  }

  private class InlineMatch {
    private Integer startIndex;
    private Integer endIndex;
    private String tag;
    private String content;
    private String href;
    private Boolean isAnchor;

    private InlineMatch(
      Integer startIndex,
      Integer endIndex,
      String tag,
      String content
    ) {
      this.startIndex = startIndex;
      this.endIndex = endIndex;
      this.tag = tag;
      this.content = content;
      this.href = null;
      this.isAnchor = false;
    }

    private InlineMatch(
      Integer startIndex,
      Integer endIndex,
      String tag,
      String content,
      String href
    ) {
      this.startIndex = startIndex;
      this.endIndex = endIndex;
      this.tag = tag;
      this.content = content;
      this.href = href;
      this.isAnchor = true;
    }
  }
}