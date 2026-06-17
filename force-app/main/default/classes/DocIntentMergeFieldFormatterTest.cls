@IsTest
private class DocIntentMergeFieldFormatterTest {
  @IsTest
  static void testFormatBoolean_true() {
    System.assertEquals(
      '[X]',
      DocIntentMergeFieldFormatter.formatBoolean(true)
    );
  }

  @IsTest
  static void testFormatBoolean_false() {
    System.assertEquals(
      '[ ]',
      DocIntentMergeFieldFormatter.formatBoolean(false)
    );
  }

  @IsTest
  static void testFormatValue_booleanTrue() {
    System.assertEquals(
      '[X]',
      DocIntentMergeFieldFormatter.formatValue(true, null)
    );
  }

  @IsTest
  static void testFormatValue_booleanFalse() {
    System.assertEquals(
      '[ ]',
      DocIntentMergeFieldFormatter.formatValue(false, null)
    );
  }

  @IsTest
  static void testFormatDate_returnsNonBlank() {
    Date d = Date.newInstance(2026, 3, 15);
    // Date.format() output depends on running user's locale — we just assert
    // it is non-blank and does not contain 'T' (not an ISO datetime).
    String result = DocIntentMergeFieldFormatter.formatDate(d);
    System.assertNotEquals('', result);
    System.assert(
      !result.contains('T'),
      'Date should not contain T: ' + result
    );
  }

  @IsTest
  static void testFormatValue_date() {
    Date d = Date.newInstance(2026, 3, 15);
    String result = DocIntentMergeFieldFormatter.formatValue(d, null);
    System.assertNotEquals('', result);
  }

  @IsTest
  static void testFormatDatetime_returnsNonBlank() {
    Datetime dt = Datetime.newInstanceGmt(2026, 3, 15, 10, 30, 0);
    String result = DocIntentMergeFieldFormatter.formatDatetime(dt);
    System.assertNotEquals('', result);
  }

  @IsTest
  static void testFormatValue_datetime() {
    Datetime dt = Datetime.newInstanceGmt(2026, 3, 15, 10, 30, 0);
    String result = DocIntentMergeFieldFormatter.formatValue(dt, null);
    System.assertNotEquals('', result);
  }

  @IsTest
  static void testFormatMultiPicklist_replacesAllSemicolons() {
    System.assertEquals(
      'A, B, C',
      DocIntentMergeFieldFormatter.formatMultiPicklist('A;B;C')
    );
  }

  @IsTest
  static void testFormatMultiPicklist_singleValue() {
    System.assertEquals(
      'A',
      DocIntentMergeFieldFormatter.formatMultiPicklist('A')
    );
  }

  @IsTest
  static void testFormatMultiPicklist_blank() {
    System.assertEquals(
      '',
      DocIntentMergeFieldFormatter.formatMultiPicklist('')
    );
  }

  @IsTest
  static void testFormatValue_multiPicklist() {
    System.assertEquals(
      'Red, Green, Blue',
      DocIntentMergeFieldFormatter.formatValue(
        'Red;Green;Blue',
        'MULTIPICKLIST'
      )
    );
  }

  @IsTest
  static void testFormatValue_stringWithoutFieldTypePassedThrough() {
    System.assertEquals(
      'Red;Green;Blue',
      DocIntentMergeFieldFormatter.formatValue('Red;Green;Blue', null)
    );
  }

  @IsTest
  static void testFormatCurrency_returnsNonBlank() {
    Decimal amount = 1234.50;
    String result = DocIntentMergeFieldFormatter.formatCurrency(amount, null);
    System.assertNotEquals('', result);
    // Strip all non-digit characters so the assertion is locale-neutral.
    // 1234.50 → "$1,234.50" (en_US) or "Rs. 1,234.50" (en_IN) → digits "123450"
    String digitsOnly = result.replaceAll('[^0-9]', '');
    System.assert(
      digitsOnly.contains('123450'),
      'Expected digit sequence 123450 in: ' + result
    );
  }

  @IsTest
  static void testFormatValue_currencyViaFieldType() {
    Decimal amount = 999.99;
    String result = DocIntentMergeFieldFormatter.formatValue(
      amount,
      'CURRENCY'
    );
    System.assertNotEquals('', result);
  }

  @IsTest
  static void testFormatValue_decimalWithoutCurrencyFieldType() {
    Decimal amount = 999.99;
    String result = DocIntentMergeFieldFormatter.formatValue(amount, null);
    // Plain String.valueOf — no currency symbol
    System.assertEquals('999.99', result);
  }

  @IsTest
  static void testFormatDateFromIsoString_returnsLocaleDate() {
    String result = DocIntentMergeFieldFormatter.formatDateFromIsoString(
      '2026-03-15'
    );
    System.assertNotEquals('', result);
    System.assert(!result.contains('T'), 'Should not be ISO: ' + result);
    // Result contains "2026" regardless of locale format
    System.assert(result.contains('2026'), result);
  }

  @IsTest
  static void testFormatDateFromIsoString_blank() {
    System.assertEquals(
      '',
      DocIntentMergeFieldFormatter.formatDateFromIsoString('')
    );
  }

  @IsTest
  static void testFormatDatetimeFromIsoString_returnsLocaleDateTime() {
    // Simulates what JSON.deserializeUntyped produces for a Datetime field
    String result = DocIntentMergeFieldFormatter.formatDatetimeFromIsoString(
      '2026-05-07T07:13:47.000Z'
    );
    System.assertNotEquals('', result);
    System.assert(!result.endsWith('Z'), 'Should not end with Z: ' + result);
    System.assert(result.contains('2026'), result);
  }

  @IsTest
  static void testFormatDatetimeFromIsoString_noMilliseconds() {
    String result = DocIntentMergeFieldFormatter.formatDatetimeFromIsoString(
      '2026-05-07T07:13:47Z'
    );
    System.assertNotEquals('', result);
  }

  @IsTest
  static void testFormatValue_isoDateStringWithFieldType() {
    // After JSON round-trip, Date field value arrives as String + fieldType='DATE'
    String result = DocIntentMergeFieldFormatter.formatValue(
      '2026-03-15',
      'DATE'
    );
    System.assertNotEquals('', result);
    System.assert(!result.contains('T'), result);
  }

  @IsTest
  static void testFormatValue_isoDatetimeStringWithFieldType() {
    // After JSON round-trip, Datetime field value arrives as String + fieldType='DATETIME'
    String result = DocIntentMergeFieldFormatter.formatValue(
      '2026-05-07T07:13:47.000Z',
      'DATETIME'
    );
    System.assertNotEquals('', result);
    System.assert(!result.endsWith('Z'), result);
  }

  @IsTest
  static void testFormatValue_addressMap_fullAddress() {
    Map<String, Object> addr = new Map<String, Object>{
      'street' => '200 Main Street',
      'city' => 'San Francisco',
      'state' => 'CA',
      'postalCode' => '94102',
      'country' => 'USA',
      'geocodeAccuracy' => null,
      'latitude' => null,
      'longitude' => null
    };
    System.assertEquals(
      '200 Main Street\nSan Francisco, CA 94102\nUSA',
      DocIntentMergeFieldFormatter.formatValue(addr, null)
    );
  }

  @IsTest
  static void testFormatValue_addressMap_cityStateOnly() {
    Map<String, Object> addr = new Map<String, Object>{
      'street' => null,
      'city' => 'Austin',
      'state' => 'TX',
      'postalCode' => null,
      'country' => null
    };
    System.assertEquals(
      'Austin, TX',
      DocIntentMergeFieldFormatter.formatValue(addr, null)
    );
  }

  @IsTest
  static void testFormatValue_emptyMap_fallsThrough() {
    // Empty map has no address/geo keys — must not crash.
    String result = DocIntentMergeFieldFormatter.formatValue(
      new Map<String, Object>(),
      null
    );
    System.assert(result != null, 'Should not throw for empty map');
  }

  @IsTest
  static void testFormatValue_addressMap() {
    Map<String, Object> addr = new Map<String, Object>{
      'street' => '1 Infinite Loop',
      'city' => 'Cupertino',
      'state' => 'CA',
      'postalCode' => '95014',
      'country' => 'USA'
    };
    String result = DocIntentMergeFieldFormatter.formatValue(addr, null);
    System.assert(result.contains('1 Infinite Loop'), result);
    System.assert(result.contains('Cupertino'), result);
    System.assert(
      !result.contains('{'),
      'Should not contain raw map braces: ' + result
    );
  }

  @IsTest
  static void testFormatValue_geolocation_latAndLon() {
    Map<String, Object> geo = new Map<String, Object>{
      'latitude' => '37.7749',
      'longitude' => '-122.4194'
    };
    String result = DocIntentMergeFieldFormatter.formatValue(geo, null);
    System.assert(result.contains('37.7749'), result);
    System.assert(result.contains('-122.4194'), result);
    System.assert(!result.startsWith('{'), 'Should not be raw map: ' + result);
  }

  @IsTest
  static void testFormatValue_geolocation_nullCoordinates() {
    Map<String, Object> geo = new Map<String, Object>{
      'latitude' => null,
      'longitude' => null
    };
    System.assertEquals(
      '',
      DocIntentMergeFieldFormatter.formatValue(geo, null)
    );
  }

  @IsTest
  static void testFormatValue_geolocation_latOnly() {
    Map<String, Object> geo = new Map<String, Object>{
      'latitude' => '37.7749',
      'longitude' => null
    };
    String result = DocIntentMergeFieldFormatter.formatValue(geo, null);
    System.assert(result.contains('37.7749'), result);
    System.assert(
      !result.contains(', '),
      'Should not contain separator: ' + result
    );
  }

  @IsTest
  static void testFormatValue_geolocation_lonOnly() {
    Map<String, Object> geo = new Map<String, Object>{
      'latitude' => null,
      'longitude' => '-122.4194'
    };
    String result = DocIntentMergeFieldFormatter.formatValue(geo, null);
    System.assert(result.contains('-122.4194'), result);
    System.assert(
      !result.contains(', '),
      'Should not contain separator: ' + result
    );
  }

  @IsTest
  static void testFormatValue_geolocationMapNotSwallowedByAddress() {
    Map<String, Object> geo = new Map<String, Object>{
      'latitude' => '37.7749',
      'longitude' => '-122.4194'
    };
    String result = DocIntentMergeFieldFormatter.formatValue(geo, null);
    System.assert(result.contains('37.7749'), result);
    System.assert(result.contains('-122.4194'), result);
    System.assert(!result.startsWith('{'), 'Should not be raw map: ' + result);
  }

  @IsTest
  static void testFormatValue_unknownMap_fallsThrough() {
    // A map with no recognized address/geo keys must fall through to String.valueOf — not crash.
    Map<String, Object> m = new Map<String, Object>{ 'customKey' => 'value' };
    String result = DocIntentMergeFieldFormatter.formatValue(m, null);
    System.assert(
      result != null,
      'Should not throw for unrecognized map shape'
    );
  }

  @IsTest
  static void testFormatValue_null() {
    System.assertEquals(
      '',
      DocIntentMergeFieldFormatter.formatValue(null, null)
    );
  }

  @IsTest
  static void testFormatValue_integer() {
    System.assertEquals(
      '42',
      DocIntentMergeFieldFormatter.formatValue(42, null)
    );
  }

  @IsTest
  static void testFormatValue_plainString() {
    System.assertEquals(
      'hello',
      DocIntentMergeFieldFormatter.formatValue('hello', null)
    );
  }
}