/**
 * Centralized formatter for merge field values.
 *
 * Formatting rules:
 *   Date        → user's locale (Date.format() is locale-aware in Apex)
 *   Datetime    → user's locale + timezone (Datetime.format() uses context user's TZ)
 *   Boolean     → [X] or [ ]
 *   Currency    → locale-aware number + currency symbol (requires fieldType='CURRENCY')
 *   MultiPicklist → semicolon-separated → comma-separated (requires fieldType='MULTIPICKLIST')
 *   Everything else → String.valueOf()
 */
public with sharing class DocIntentMergeFieldFormatter {
  // PDF-safe currency symbols. Unicode-only glyphs (₹ ₩ ₺ ₽ ₱ ฿ ﷼ etc.) are absent
  // from most PDF renderer default fonts and render as blank boxes — ASCII/Latin
  // alternatives are used for those currencies.
  private static final Map<String, String> CURRENCY_SYMBOLS = new Map<String, String>{
    'USD' => '$',
    'CAD' => 'CA$',
    'AUD' => 'A$',
    'NZD' => 'NZ$',
    'HKD' => 'HK$',
    'SGD' => 'S$',
    'EUR' => '€', // € — widely supported in PDF fonts
    'GBP' => '£', // £ — widely supported
    'JPY' => '¥', // ¥ — widely supported
    'CNY' => '¥', // ¥ — widely supported
    'INR' => 'Rs. ', // ₹ (U+20B9) not in most PDF fonts; use ASCII form
    'BRL' => 'R$',
    'MXN' => 'MX$',
    'CHF' => 'CHF ',
    'SEK' => 'kr ',
    'NOK' => 'kr ',
    'DKK' => 'kr ',
    'PLN' => 'PLN ', // zł not reliably in PDF fonts
    'HUF' => 'Ft ',
    'CZK' => 'CZK ', // Kč not reliably in PDF fonts
    'ZAR' => 'R',
    'AED' => 'AED ', // Arabic script not in most PDF fonts
    'SAR' => 'SAR ', // Arabic script not in most PDF fonts
    'THB' => 'THB ', // ฿ not reliably in PDF fonts
    'IDR' => 'Rp ',
    'MYR' => 'RM ',
    'PHP' => 'PHP ', // ₱ (U+20B1) not in most PDF fonts
    'KRW' => 'KRW ', // ₩ (U+20A9) not reliably in PDF fonts
    'TRY' => 'TRY ', // ₺ (U+20BA) not in most PDF fonts
    'RUB' => 'RUB ' // ₽ (U+20BD) not in most PDF fonts
  };

  /**
   * Format a raw field value for display in a merged document.
   *
   * @param value     The raw Apex value from SObject population (Date, Datetime, Boolean, Decimal, String, …)
   * @param fieldType Schema.DisplayType string for the field, or null/empty when unknown.
   *                  Expected values: 'CURRENCY', 'MULTIPICKLIST'. Other types are inferred from
   *                  the runtime type of value.
   */
  public static String formatValue(Object value, String fieldType) {
    return formatValue(value, fieldType, null);
  }

  /**
   * @param recordCurrency  CurrencyIsoCode from the source record (multi-currency orgs).
   *                        When provided, overrides UserInfo.getDefaultCurrency() for
   *                        CURRENCY fields so the record's own currency symbol is used.
   */
  public static String formatValue(
    Object value,
    String fieldType,
    String recordCurrency
  ) {
    if (value == null) {
      return '';
    }

    if (value instanceof Boolean) {
      return formatBoolean((Boolean) value);
    }

    if (value instanceof Date) {
      return formatDate((Date) value);
    }

    if (value instanceof Datetime) {
      return formatDatetime((Datetime) value);
    }

    if (value instanceof Decimal) {
      if ('CURRENCY'.equalsIgnoreCase(fieldType)) {
        return formatCurrency((Decimal) value, recordCurrency);
      }
      return String.valueOf(value);
    }

    if (value instanceof Integer) {
      return String.valueOf(value);
    }

    if (value instanceof Long) {
      return String.valueOf(value);
    }

    if (value instanceof String) {
      // Date/Datetime values lose their Apex type after JSON round-trip
      // (getRecordDataByVersion serializes to JSON; mergeTemplate deserializes
      // with deserializeUntyped, turning them into plain strings).
      // __types__ metadata restored from DataFetcher lets us re-parse and format.
      if ('DATE'.equalsIgnoreCase(fieldType)) {
        return formatDateFromIsoString((String) value);
      }
      if ('DATETIME'.equalsIgnoreCase(fieldType)) {
        return formatDatetimeFromIsoString((String) value);
      }
      if ('MULTIPICKLIST'.equalsIgnoreCase(fieldType)) {
        return formatMultiPicklist((String) value);
      }
      return (String) value;
    }

    // Compound fields arrive as Map after JSON round-trip.
    // Gate each path by shape so geolocation maps are not swallowed by formatAddress().
    if (value instanceof Map<String, Object>) {
      Map<String, Object> m = (Map<String, Object>) value;
      if (isAddressShaped(m)) {
        return formatAddress(m);
      }
      if (isGeoShaped(m)) {
        return formatGeolocation(m);
      }
      return String.valueOf(value);
    }

    return String.valueOf(value);
  }

  // Formats compound address map as street\ncity, state postalCode\ncountry; omits blank parts.
  private static String formatAddress(Map<String, Object> addr) {
    if (addr == null || addr.isEmpty()) {
      return '';
    }
    List<String> lines = new List<String>();

    String street = stringOrBlank(addr.get('street'));
    if (String.isNotBlank(street)) {
      lines.add(street);
    }

    String city = stringOrBlank(addr.get('city'));
    String state = stringOrBlank(addr.get('state'));
    String postalCode = stringOrBlank(addr.get('postalCode'));
    String cityLine = '';
    if (String.isNotBlank(city) && String.isNotBlank(state)) {
      cityLine = city + ', ' + state;
    } else if (String.isNotBlank(city)) {
      cityLine = city;
    } else if (String.isNotBlank(state)) {
      cityLine = state;
    }
    if (String.isNotBlank(postalCode)) {
      cityLine = String.isNotBlank(cityLine)
        ? cityLine + ' ' + postalCode
        : postalCode;
    }
    if (String.isNotBlank(cityLine)) {
      lines.add(cityLine);
    }

    String country = stringOrBlank(addr.get('country'));
    if (String.isNotBlank(country)) {
      lines.add(country);
    }

    return String.join(lines, '\n');
  }

  private static final Set<String> ADDRESS_KEYS = new Set<String>{
    'street',
    'city',
    'state',
    'postalCode',
    'country'
  };
  private static final Set<String> GEO_KEYS = new Set<String>{
    'latitude',
    'longitude'
  };

  private static Boolean isAddressShaped(Map<String, Object> m) {
    Integer matches = 0;
    for (String k : ADDRESS_KEYS) {
      if (m.containsKey(k) && ++matches >= 2) {
        return true;
      }
    }
    return false;
  }

  private static Boolean isGeoShaped(Map<String, Object> m) {
    return m.containsKey('latitude') && m.containsKey('longitude');
  }

  // Formats a geolocation map as "lat, lon" — omits blank/null coordinates.
  private static String formatGeolocation(Map<String, Object> geo) {
    String lat = stringOrBlank(geo.get('latitude'));
    String lon = stringOrBlank(geo.get('longitude'));
    if (String.isBlank(lat) && String.isBlank(lon)) {
      return '';
    }
    if (String.isBlank(lat)) {
      return lon;
    }
    if (String.isBlank(lon)) {
      return lat;
    }
    return lat + ', ' + lon;
  }

  private static String stringOrBlank(Object val) {
    if (val == null) {
      return '';
    }
    String s = String.valueOf(val);
    return s == 'null' ? '' : s;
  }

  @TestVisible
  private static String formatBoolean(Boolean b) {
    return b ? '[X]' : '[ ]';
  }

  /**
   * Date.format() returns the date as a string using the locale of the context user.
   * e.g., en_US → "3/15/2026", en_IN → "15/03/2026"
   */
  @TestVisible
  private static String formatDate(Date d) {
    return d.format();
  }

  /**
   * Datetime.format() converts to the context user's time zone and formats using
   * the user's locale.
   */
  @TestVisible
  private static String formatDatetime(Datetime dt) {
    return dt.format();
  }

  /**
   * Decimal.format() is locale-aware for separators (e.g., 1,234.50 vs 1.234,50).
   * We then prepend/append the org currency symbol.
   *
   * Note: Decimal.format() can drop trailing zeros (e.g., 1212000.00 → "12,12,000").
   * We detect the locale's decimal separator and force exactly 2 decimal places when
   * the formatted string has none or only one decimal digit.
   */
  /**
   * @param recordCurrency  CurrencyIsoCode from the record (multi-currency orgs).
   *                        Falls back to UserInfo.getDefaultCurrency() when null/blank.
   */
  @TestVisible
  private static String formatCurrency(Decimal amount, String recordCurrency) {
    Decimal scaled = amount.setScale(2);
    String formatted = scaled.format();

    // Ensure exactly 2 decimal places regardless of locale.
    // Locale determines whether the decimal separator is '.' or ','
    // by comparing the formatted output of a known value (0.1).
    String decSep = Decimal.valueOf('0.1').format().substring(1, 2); // '.' or ','
    Integer sepIdx = formatted.lastIndexOf(decSep);
    if (sepIdx == -1) {
      // No decimal separator — append separator + 2 zeros
      formatted = formatted + decSep + '00';
    } else {
      Integer decimalsPresent = formatted.length() - sepIdx - 1;
      if (decimalsPresent == 0) {
        formatted = formatted + '00';
      } else if (decimalsPresent == 1) {
        formatted = formatted + '0';
      }
      // decimalsPresent >= 2: already correct
    }

    String isoCode = String.isNotBlank(recordCurrency)
      ? recordCurrency
      : UserInfo.getDefaultCurrency();
    String symbol = getCurrencySymbol(isoCode);

    // Suffix placement for common European currencies
    Set<String> suffixCurrencies = new Set<String>{
      'EUR',
      'SEK',
      'NOK',
      'DKK',
      'PLN',
      'HUF',
      'CZK'
    };
    if (suffixCurrencies.contains(isoCode)) {
      return formatted + ' ' + symbol;
    }
    return symbol + formatted;
  }

  /**
   * Parse an ISO date string ("2026-03-15") produced by JSON serialization of a
   * Salesforce Date field, then format it using the context user's locale.
   */
  @TestVisible
  private static String formatDateFromIsoString(String iso) {
    if (String.isBlank(iso)) {
      return iso;
    }
    try {
      return Date.valueOf(iso).format();
    } catch (Exception e) {
      return iso; // return raw value if unparseable
    }
  }

  /**
   * Parse an ISO datetime string ("2026-05-07T07:13:47.000Z") produced by JSON
   * serialization of a Salesforce Datetime field, then format it using the
   * context user's locale and timezone.
   *
   * JSON serialization always produces UTC ("Z") — Datetime.format() then
   * converts to the running user's timezone automatically.
   */
  @TestVisible
  private static String formatDatetimeFromIsoString(String iso) {
    if (String.isBlank(iso)) {
      return iso;
    }
    try {
      // Salesforce JSON produces "2026-05-07T07:13:47.000Z"
      // Datetime.valueOf expects "2026-05-07 07:13:47" (space, no T/Z)
      String normalized = iso.replace('T', ' ').removeEnd('Z');
      // Strip milliseconds if present ("2026-05-07 07:13:47.000" → "2026-05-07 07:13:47")
      if (normalized.contains('.')) {
        normalized = normalized.substringBefore('.');
      }
      return Datetime.valueOfGmt(normalized).format();
    } catch (Exception e) {
      return iso; // return raw value if unparseable
    }
  }

  @TestVisible
  private static String formatMultiPicklist(String raw) {
    if (String.isBlank(raw)) {
      return raw;
    }
    return raw.replace(';', ', ').trim();
  }

  private static String getCurrencySymbol(String isoCode) {
    return CURRENCY_SYMBOLS.containsKey(isoCode)
      ? CURRENCY_SYMBOLS.get(isoCode)
      : isoCode + ' ';
  }
}