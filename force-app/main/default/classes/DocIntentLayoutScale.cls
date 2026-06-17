public class DocIntentLayoutScale {
  public static String span(Integer n) {
    if (n == null || n < 1 || n > 12) {
      throw new DocIntentRenderException(
        'fragment() requires span between 1 and 12'
      );
    }

    Decimal pct = (Decimal.valueOf(n) * 100) / 12;
    return String.valueOf(pct.setScale(2)) + '%';
  }

  public static Boolean isValidPercent(String width) {
    if (String.isBlank(width)) {
      return false;
    }
    String normalized = width.trim().toLowerCase();
    if (!normalized.endsWith('%')) {
      return false;
    }

    String numeric = normalized.substring(0, normalized.length() - 1).trim();
    Decimal v;
    try {
      v = Decimal.valueOf(numeric);
    } catch (Exception e) {
      return false;
    }

    return v > 0 && v <= 100;
  }
}