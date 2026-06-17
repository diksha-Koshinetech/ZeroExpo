/**
 * Immutable-by-convention page setup configuration for PDF output.
 *
 * Uses a fluent builder pattern consistent with DocIntentStyle.
 * Provides static factory methods for common paper presets.
 *
 * Produces a CSS @page rule consumed by DocIntentDocument.withPageSetup().
 */
public class DocIntentPageSetup {
  private String pageWidth = '8.5in';
  private String pageHeight = '11in';
  private String marginTop = '1in';
  private String marginRight = '1in';
  private String marginBottom = '1in';
  private String marginLeft = '1in';
  private String orientation = null; // null = no keyword emitted (default portrait)

  private Boolean pageNumberingEnabled = false;
  private String pageNumberingPosition = 'footer-center';
  private String pageNumberingFormat = 'page-x-of-y';
  private Integer pageNumberingStartFrom = 1;

  // Static presets

  /** US Letter (8.5×11 in), 1 in margins. Default for Blob.toPdf(). */
  public static DocIntentPageSetup letter() {
    return new DocIntentPageSetup();
  }

  /** ISO A4 (210×297 mm ≈ 8.27×11.69 in), 1 in margins. */
  public static DocIntentPageSetup a4() {
    return new DocIntentPageSetup().size('8.27in', '11.69in');
  }

  /** US Legal (8.5×14 in), 1 in margins. */
  public static DocIntentPageSetup legal() {
    return new DocIntentPageSetup().size('8.5in', '14in');
  }

  // Orientation

  /**
   * Rotate the page to landscape by swapping width and height.
   * Flying Saucer (CSS 2.1) derives orientation from dimensions alone — emitting
   * the 'landscape' keyword causes the entire @page size declaration to be
   * discarded, so no keyword is written to CSS. Width > height signals landscape.
   *
   * Throws DocIntentRenderException if landscape() has already been called.
   * Chain portrait() first to switch back.
   */
  public DocIntentPageSetup landscape() {
    if ('landscape'.equals(this.orientation)) {
      throw new DocIntentRenderException(
        'landscape() has already been called. Chain portrait() first to change orientation.'
      );
    }
    String tmp = this.pageWidth;
    this.pageWidth = this.pageHeight;
    this.pageHeight = tmp;
    this.orientation = 'landscape';
    return this;
  }

  /**
   * Restore portrait orientation. Ensures height > width by swapping back
   * any prior landscape() swap. No orientation keyword is written to CSS —
   * Flying Saucer CSS 2.1 discards the @page size rule when a keyword is present.
   *
   * Throws DocIntentRenderException if portrait() has already been called.
   * Chain landscape() first to switch back.
   */
  public DocIntentPageSetup portrait() {
    if ('portrait'.equals(this.orientation)) {
      throw new DocIntentRenderException(
        'portrait() has already been called. Chain landscape() first to change orientation.'
      );
    }
    // Ensure width < height — if a prior landscape() call was made, swap back
    Decimal w = tryParseDimension(this.pageWidth);
    Decimal h = tryParseDimension(this.pageHeight);
    if (w != null && h != null && w > h) {
      String tmp = this.pageWidth;
      this.pageWidth = this.pageHeight;
      this.pageHeight = tmp;
    }
    this.orientation = 'portrait';
    return this;
  }

  /** Returns the orientation keyword, or null if not explicitly set. */
  public String getOrientation() {
    return orientation;
  }

  // Page numbering

  /**
   * Configure auto page numbering via a CSS @page margin box.
   * The content string is built from format and placed in the named margin box
   * that corresponds to position (e.g. footer-center → @bottom-center).
   *
   * Supported positions: header-left, header-center, header-right,
   *                      footer-left, footer-center, footer-right
   * Supported formats:  1, page-x, x-of-y, page-x-of-y
   */
  public DocIntentPageSetup pageNumbering(
    Boolean enabled,
    String position,
    String format,
    Integer startFrom
  ) {
    this.pageNumberingEnabled = enabled != null && enabled;
    this.pageNumberingPosition = String.isBlank(position)
      ? 'footer-center'
      : position;
    this.pageNumberingFormat = String.isBlank(format) ? 'page-x-of-y' : format;
    this.pageNumberingStartFrom = (startFrom != null &&
      startFrom >= 1)
      ? startFrom
      : 1;
    return this;
  }

  // Fluent builder

  /**
   * Override page width and height.
   * Values must be CSS length strings (e.g. '8.5in', '210mm', '595pt').
   */
  public DocIntentPageSetup size(String width, String height) {
    this.pageWidth = width;
    this.pageHeight = height;
    return this;
  }

  /** Apply a single margin value to all four sides. */
  public DocIntentPageSetup margin(String all) {
    this.marginTop = all;
    this.marginRight = all;
    this.marginBottom = all;
    this.marginLeft = all;
    return this;
  }

  /** Apply vertical margin to top/bottom and horizontal margin to left/right. */
  public DocIntentPageSetup margin(String vertical, String horizontal) {
    this.marginTop = vertical;
    this.marginBottom = vertical;
    this.marginRight = horizontal;
    this.marginLeft = horizontal;
    return this;
  }

  /** Apply independent top, right, bottom, left margins. */
  public DocIntentPageSetup margin(
    String top,
    String right,
    String bottom,
    String left
  ) {
    this.marginTop = top;
    this.marginRight = right;
    this.marginBottom = bottom;
    this.marginLeft = left;
    return this;
  }

  // Internal

  /**
   * Serializes this setup to a CSS @page rule string.
   * Used by DocIntentDocument when building the document head.
   */
  public String toPageCss() {
    // Flying Saucer (CSS 2.1) derives orientation from the dimensions alone.
    // Emitting the 'landscape' / 'portrait' keyword causes the size declaration
    // to be discarded entirely, reverting to the default letter portrait size.
    String sizeValue = pageWidth + ' ' + pageHeight;
    String css =
      '@page{size:' +
      sizeValue +
      ';margin:' +
      marginTop +
      ' ' +
      marginRight +
      ' ' +
      marginBottom +
      ' ' +
      marginLeft +
      ';}';

    if (pageNumberingEnabled) {
      String marginBox = resolveMarginBox(pageNumberingPosition);
      String content = resolveNumberingContent(pageNumberingFormat);
      css += '@page{' + marginBox + '{content:' + content + ';}}';
      if (pageNumberingStartFrom > 1) {
        css += 'body{counter-reset:page ' + (pageNumberingStartFrom - 1) + ';}';
      }
    }

    return css;
  }

  private static String resolveMarginBox(String position) {
    if (position == 'header-left')
      return '@top-left';
    if (position == 'header-center')
      return '@top-center';
    if (position == 'header-right')
      return '@top-right';
    if (position == 'footer-left')
      return '@bottom-left';
    if (position == 'footer-right')
      return '@bottom-right';
    return '@bottom-center';
  }

  private static String resolveNumberingContent(String format) {
    if (format == '1')
      return 'counter(page)';
    if (format == 'page-x')
      return '"Page " counter(page)';
    if (format == 'x-of-y')
      return 'counter(page) " / " counter(pages)';
    return '"Page " counter(page) " of " counter(pages)';
  }

  public String getPageWidth() {
    return pageWidth;
  }

  public String getPageHeight() {
    return pageHeight;
  }

  public String getMarginTop() {
    return marginTop;
  }

  public String getMarginRight() {
    return marginRight;
  }

  public String getMarginBottom() {
    return marginBottom;
  }

  public String getMarginLeft() {
    return marginLeft;
  }

  // Internal helpers

  /** Parse the numeric portion of a CSS dimension string (e.g. '8.5in' → 8.5). */
  private static Decimal tryParseDimension(String cssValue) {
    if (String.isBlank(cssValue)) {
      return null;
    }
    try {
      // Strip any trailing unit characters
      String num = cssValue.trim().replaceAll('[^0-9.]', '');
      return String.isBlank(num) ? null : Decimal.valueOf(num);
    } catch (Exception e) {
      return null;
    }
  }
}