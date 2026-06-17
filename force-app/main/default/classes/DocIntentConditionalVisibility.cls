/**
 * Conditional visibility evaluation engine for DocIntent document nodes.
 *
 * Evaluates structured visibility rules (AND / OR / CUSTOM) stored as JSON
 * on each document node and decides whether the node should be rendered.
 *
 * Design constraints (see docs/architecture_decisions.md):
 *   - No recursion — all evaluation is iterative
 *   - Fail-closed: malformed rules or missing fields hide the element
 *   - No dynamic SOQL, no scripting, no external callouts
 *   - CUSTOM logic uses Shunting-Yard (infix → postfix) to avoid a recursive
 *     descent parser while still supporting arbitrary AND/OR/parentheses combos
 */
public with sharing class DocIntentConditionalVisibility {
  /** Maximum number of conditions allowed per visibility rule. */
  public static final Integer MAX_CONDITIONS = 10;

  /** Maximum nesting depth for parentheses in a CUSTOM logic expression. */
  public static final Integer MAX_PAREN_DEPTH = 5;

  // Public entry point

  /**
   * Returns true when the node should be rendered given the data context.
   * Resolves global condition references ({ conditionId }) from the supplied map.
   *
   * Called for every node during iterative merge in DocIntentMergeController.
   * Returns true (render) when:
   *   - the node has no visibility key
   *   - the visibility object is null
   *   - all conditions pass (AND) / any condition passes (OR) / CUSTOM logic is truthy
   *
   * Returns false (hide) when:
   *   - conditionId is provided but not found in globalConditions
   *   - conditions list is empty
   *   - any required condition fails (AND short-circuit)
   *   - CUSTOM logic expression is blank or malformed
   *   - any internal error (fail-closed)
   */
  public static Boolean shouldRender(
    Map<String, Object> node,
    Map<String, Object> data,
    Map<String, Map<String, Object>> globalConditions
  ) {
    if (node == null || !node.containsKey('visibility')) {
      return true;
    }

    Map<String, Object> visibility;
    try {
      visibility = (Map<String, Object>) node.get('visibility');
    } catch (Exception e) {
      return false;
    }
    if (visibility == null) {
      return true;
    }

    // Global condition reference — resolve by ID then evaluate
    if (visibility.containsKey('conditionId')) {
      String condId = String.valueOf(visibility.get('conditionId')).trim();
      if (
        String.isBlank(condId) ||
        globalConditions == null ||
        !globalConditions.containsKey(condId)
      ) {
        return false;
      }
      Map<String, Object> resolved = globalConditions.get(condId);
      Boolean result = evaluateConditionMap(resolved, data);
      Boolean isInverse = visibility.get('inverse') == true;
      return isInverse ? !result : result;
    }

    return evaluateConditionMap(visibility, data);
  }

  /** Backward-compatible overload — no global conditions. */
  public static Boolean shouldRender(
    Map<String, Object> node,
    Map<String, Object> data
  ) {
    return shouldRender(node, data, null);
  }

  /**
   * Evaluates a fully-resolved condition map (label, type, logic, conditions[])
   * against the data context. Called after resolving a conditionId reference
   * or directly for inline visibility blocks.
   */
  @TestVisible
  private static Boolean evaluateConditionMap(
    Map<String, Object> visibility,
    Map<String, Object> data
  ) {
    if (visibility == null) {
      return true;
    }

    List<Object> rawConditions;
    try {
      Object conditionsValue = visibility.containsKey('conditions')
        ? visibility.get('conditions')
        : null;
      rawConditions = conditionsValue instanceof List<Object>
        ? (List<Object>) conditionsValue
        : null;
    } catch (Exception e) {
      return false;
    }
    if (rawConditions == null || rawConditions.isEmpty()) {
      System.debug(
        LoggingLevel.FINE,
        'DocIntentConditionalVisibility.shouldRender: no conditions defined — hiding node'
      );
      return false;
    }

    if (rawConditions.size() > MAX_CONDITIONS) {
      System.debug(
        LoggingLevel.WARN,
        'DocIntentConditionalVisibility.shouldRender: conditions count ' +
          rawConditions.size() +
          ' exceeds MAX_CONDITIONS (' +
          MAX_CONDITIONS +
          ') — hiding node (fail-closed)'
      );
      return false;
    }

    String type = resolveType(visibility);

    List<Boolean> results = new List<Boolean>();
    for (Integer i = 0; i < rawConditions.size(); i++) {
      Map<String, Object> condition;
      try {
        condition = (Map<String, Object>) rawConditions[i];
      } catch (Exception e) {
        // CUSTOM: a malformed entry could be silently skipped if the logic
        // expression never references its index — fail-closed instead.
        if (type == 'AND' || type == 'CUSTOM') {
          return false;
        }
        results.add(false);
        continue;
      }

      Boolean result = evaluateCondition(condition, data);

      if (type == 'AND' && !result) {
        return false;
      }
      if (type == 'OR' && result) {
        return true;
      }

      results.add(result);
    }

    if (type == 'CUSTOM') {
      String logic = visibility.containsKey('logic')
        ? String.valueOf(visibility.get('logic'))
        : null;
      return evaluateCustomLogic(logic, results);
    }

    return type != 'OR';
  }

  // Condition evaluation

  /**
   * Evaluates a single atomic condition { field, operator, value } against data.
   * Returns false for any null/blank required field (fail-closed).
   *
   * Handles both standard operators and date-specific comparisons:
   *   Standard: is null, is not null, in, not in, contains, not contains, =, !=, >, <, >=, <=
   *   Date: compares DateTime values in UTC timezone
   *   Date-only: compares Date portion only, ignoring time
   */
  @TestVisible
  private static Boolean evaluateCondition(
    Map<String, Object> condition,
    Map<String, Object> data
  ) {
    if (condition == null) {
      return false;
    }

    Object rawField = condition.get('field');
    Object rawOperator = condition.get('operator');
    if (rawField == null || rawOperator == null) {
      return false;
    }

    String fieldPath = String.valueOf(rawField).trim();
    String operator = String.valueOf(rawOperator).trim().toLowerCase();

    if (String.isBlank(fieldPath) || String.isBlank(operator)) {
      return false;
    }

    Object leftValue = resolveFieldValue(fieldPath, data);
    Object rightValue = condition.containsKey('value')
      ? condition.get('value')
      : null;

    if (operator == 'is null') {
      return isNullOrEmpty(leftValue);
    }
    if (operator == 'is not null') {
      return !isNullOrEmpty(leftValue);
    }

    // Missing fields fail-closed for most operators, but explicit null
    // equality checks are still valid and deterministic.
    if (leftValue == null) {
      if (operator == '=' || operator == '!=') {
        Object right = coerce(rightValue);
        return operator == '=' ? right == null : right != null;
      }
      return false;
    }

    if (operator == 'in') {
      return evaluateIn(leftValue, rightValue);
    }
    if (operator == 'not in') {
      if (leftValue == null || rightValue == null) {
        return false;
      }
      return !evaluateIn(leftValue, rightValue);
    }
    if (operator == 'contains') {
      return evaluateContains(leftValue, rightValue);
    }
    if (operator == 'not contains') {
      if (leftValue == null || rightValue == null) {
        return false;
      }
      return !evaluateContains(leftValue, rightValue);
    }

    // Boolean/Checkbox fields — must route before coerce() which stringifies them
    if (isBooleanType(leftValue) || isBooleanType(rightValue)) {
      return evaluateBooleanCondition(leftValue, rightValue, operator);
    }

    // Date / DateTime fields (including ISO strings from JSON.deserializeUntyped)
    if (isDateType(leftValue) || isDateType(rightValue)) {
      return evaluateDateCondition(leftValue, rightValue, operator);
    }

    // Numeric, text, picklist, ID, email, phone, URL, percent, currency
    Object left = coerce(leftValue);
    Object right = coerce(rightValue);

    if (operator == '=') {
      return left == right;
    }
    if (operator == '!=') {
      return left != right;
    }

    Integer cmp = compareAsDecimal(left, right);
    if (cmp == null) {
      // One or both values are non-numeric; ordering comparison is not defined — fail-closed.
      return false;
    }
    if (operator == '>') {
      return cmp > 0;
    }
    if (operator == '<') {
      return cmp < 0;
    }
    if (operator == '>=') {
      return cmp >= 0;
    }
    if (operator == '<=') {
      return cmp <= 0;
    }

    return false;
  }

  // CUSTOM logic (Shunting-Yard)

  /**
   * Evaluates a custom logic expression like "1 AND (2 OR 3)" against a
   * pre-evaluated list of condition results (1-indexed).
   *
   * Uses the Shunting-Yard algorithm (iterative, no recursion):
   *   - Tokenize the expression
   *   - Convert infix to postfix (Reverse Polish Notation)
   *   - Evaluate postfix with a Boolean stack
   *
   * Operator precedence: AND (2) > OR (1)
   * Supports parentheses for grouping.
   * Returns false for blank, malformed, or out-of-range expressions (fail-closed).
   */
  @TestVisible
  private static Boolean evaluateCustomLogic(
    String logic,
    List<Boolean> results
  ) {
    if (String.isBlank(logic) || results == null || results.isEmpty()) {
      return false;
    }

    List<String> tokens = tokenize(logic);
    if (tokens.isEmpty()) {
      return false;
    }

    List<Object> output = new List<Object>();
    List<String> opStack = new List<String>();
    Integer parenDepth = 0;

    for (String token : tokens) {
      if (String.isBlank(token)) {
        continue;
      }

      String upper = token.trim().toUpperCase();

      if (isNumericToken(token)) {
        Integer idx = Integer.valueOf(token) - 1;
        if (idx < 0 || idx >= results.size()) {
          return false;
        }
        output.add(results[idx]);
        continue;
      }

      if (upper == 'AND' || upper == 'OR') {
        while (
          !opStack.isEmpty() &&
          opStack[opStack.size() - 1] != '(' &&
          precedence(opStack[opStack.size() - 1]) >= precedence(upper)
        ) {
          if (!applyOp(output, opStack.remove(opStack.size() - 1))) {
            return false;
          }
        }
        opStack.add(upper);
        continue;
      }

      if (token == '(') {
        parenDepth++;
        if (parenDepth > MAX_PAREN_DEPTH) {
          return false;
        }
        opStack.add('(');
        continue;
      }

      if (token == ')') {
        parenDepth--;
        if (parenDepth < 0) {
          return false;
        }
        while (!opStack.isEmpty() && opStack[opStack.size() - 1] != '(') {
          if (!applyOp(output, opStack.remove(opStack.size() - 1))) {
            return false;
          }
        }
        if (opStack.isEmpty()) {
          return false;
        }
        opStack.remove(opStack.size() - 1);
        continue;
      }

      return false;
    }

    if (parenDepth != 0) {
      return false;
    }

    while (!opStack.isEmpty()) {
      String op = opStack.remove(opStack.size() - 1);
      if (op == '(') {
        return false;
      }
      if (!applyOp(output, op)) {
        return false;
      }
    }

    return output.size() == 1 && output[0] instanceof Boolean
      ? (Boolean) output[0]
      : false;
  }

  // Field resolution

  /**
   * Walks a dot-notation field path through the data map.
   * Example: "Account.Industry" → data['Account']['Industry']
   * Returns null for any missing intermediate key.
   */
  @TestVisible
  private static Object resolveFieldValue(
    String path,
    Map<String, Object> data
  ) {
    if (String.isBlank(path) || data == null) {
      return null;
    }

    List<String> parts = path.split('\\.');
    Object current = data;

    for (String rawPart : parts) {
      String part = rawPart == null ? '' : rawPart.trim();
      if (String.isBlank(part)) {
        return null;
      }
      if (!(current instanceof Map<String, Object>)) {
        return null;
      }
      Map<String, Object> currentMap = (Map<String, Object>) current;
      if (!currentMap.containsKey(part)) {
        return null;
      }
      current = currentMap.get(part);
    }

    return current;
  }

  // Helpers

  private static String resolveType(Map<String, Object> visibility) {
    if (!visibility.containsKey('type')) {
      return 'AND';
    }
    Object typeObj = visibility.get('type');
    if (typeObj == null) {
      return 'AND';
    }
    String type = String.valueOf(typeObj).trim().toUpperCase();
    if (type == 'OR' || type == 'CUSTOM') {
      return type;
    }
    return 'AND';
  }

  private static Boolean isNullOrEmpty(Object value) {
    if (value == null) {
      return true;
    }
    // Compound fields (Address, Geolocation) arrive as Maps after JSON.deserializeUntyped().
    // An empty Map (all sub-fields null) counts as empty for visibility purposes.
    if (value instanceof Map<String, Object>) {
      Map<String, Object> m = (Map<String, Object>) value;
      for (Object v : m.values()) {
        if (v != null) {
          return false;
        }
      }
      return true;
    }
    String s = String.valueOf(value).trim();
    return s == '' || s == 'null';
  }

  /**
   * Detects if a value is a Date, DateTime, or a string that looks like a date.
   * Used to route to date-specific comparison logic.
   *
   * String patterns detected:
   *   YYYY-MM-DD          (Salesforce JSON-serialized Date)
   *   YYYY-MM-DDTHH:mm:ss (ISO 8601 DateTime)
   *   DD/MM/YYYY          (locale display format)
   */
  @TestVisible
  private static Boolean isDateType(Object value) {
    if (value instanceof Date || value instanceof DateTime) {
      return true;
    }
    if (value instanceof String) {
      String s = ((String) value).trim();
      // YYYY-MM-DD or YYYY-MM-DDTHH:mm:ss
      if (
        s.length() >= 10 &&
        s.substring(4, 5) == '-' &&
        s.substring(7, 8) == '-'
      ) {
        return true;
      }
      // DD/MM/YYYY
      if (
        s.length() == 10 &&
        s.substring(2, 3) == '/' &&
        s.substring(5, 6) == '/'
      ) {
        return true;
      }
    }
    return false;
  }

  /**
   * Evaluates date/datetime conditions with UTC timezone normalization.
   *
   * Routing logic:
   *   - If either side carries a time component (DateTime instance or string with T/space+time),
   *     both sides are parsed as DateTime and compared with time precision.
   *   - Otherwise both sides are parsed as Date and compared date-only (time ignored).
   *
   * String formats accepted: YYYY-MM-DD, DD/MM/YYYY, YYYY-MM-DDTHH:mm:ss[.SSS][Z/±HHmm]
   * Returns false for invalid parsing or missing values (fail-closed).
   */
  @TestVisible
  private static Boolean evaluateDateCondition(
    Object leftValue,
    Object rightValue,
    String operator
  ) {
    if (leftValue == null || rightValue == null) {
      return false;
    }

    try {
      // When either side has time info, do DateTime comparison to preserve precision
      if (hasTimeInfo(leftValue) || hasTimeInfo(rightValue)) {
        DateTime leftDt = parseDateTimeOrNull(leftValue);
        DateTime rightDt = parseDateTimeOrNull(rightValue);
        if (leftDt != null && rightDt != null) {
          return compareDateTimes(leftDt, rightDt, operator);
        }
      }

      // Date-only comparison (ignores time portion)
      Date leftDate = parseDateOrNull(leftValue);
      Date rightDate = parseDateOrNull(rightValue);
      if (leftDate != null && rightDate != null) {
        return compareDates(leftDate, rightDate, operator);
      }

      return false;
    } catch (Exception e) {
      return false;
    }
  }

  /**
   * Returns true when the value carries time information.
   * Used to decide whether to use DateTime or Date-only comparison.
   *   - DateTime instance: always has time
   *   - String containing T (ISO 8601 datetime)
   *   - String with a space at position 10 followed by HH:mm (space-separated datetime)
   */
  private static Boolean hasTimeInfo(Object value) {
    if (value instanceof DateTime) {
      return true;
    }
    if (value instanceof String) {
      String s = ((String) value).trim();
      if (s.contains('T')) {
        return true;
      }
      if (s.length() > 11 && s.substring(10, 11) == ' ' && s.contains(':')) {
        return true;
      }
    }
    return false;
  }

  /**
   * Parses a value as a Date. Returns null if parsing fails or value is not a date type.
   * Accepts:
   *   - Date instances
   *   - DateTime instances (extracts date portion)
   *   - ISO date strings (YYYY-MM-DD)
   */
  @TestVisible
  private static Date parseDateOrNull(Object value) {
    if (value == null) {
      return null;
    }
    if (value instanceof Date && !(value instanceof DateTime)) {
      return (Date) value;
    }
    if (value instanceof DateTime) {
      return ((DateTime) value).date();
    }
    try {
      String dateStr = String.valueOf(value).trim();
      if (dateStr.length() >= 10) {
        // ISO format: YYYY-MM-DD
        if (dateStr.substring(4, 5) == '-') {
          return Date.valueOf(dateStr.substring(0, 10));
        }
        // Locale format: DD/MM/YYYY — reorder to ISO before parsing
        if (dateStr.substring(2, 3) == '/') {
          String iso =
            dateStr.substring(6, 10) +
            '-' +
            dateStr.substring(3, 5) +
            '-' +
            dateStr.substring(0, 2);
          return Date.valueOf(iso);
        }
      }
    } catch (Exception e) {
      // Fall through to return null
    }
    return null;
  }

  /**
   * Parses a value as a DateTime. Returns null if parsing fails or value is not a datetime type.
   * Accepts:
   *   - DateTime instances
   *   - ISO 8601: YYYY-MM-DDTHH:mm:ssZ
   *   - ISO 8601 with millis: YYYY-MM-DDTHH:mm:ss.SSSZ
   *   - Salesforce JSON format: YYYY-MM-DDTHH:mm:ss.SSS+0000 / -0530
   *   - Space-separated: YYYY-MM-DD HH:mm:ss
   *
   * All strings are treated as UTC. DateTime.valueOfGmt() requires "yyyy-MM-dd HH:mm:ss".
   */
  @TestVisible
  private static DateTime parseDateTimeOrNull(Object value) {
    if (value == null) {
      return null;
    }
    // Actual DateTime instance — already UTC-based in Apex
    if (value instanceof DateTime) {
      return (DateTime) value;
    }
    // Pure Date instance — treat as midnight UTC so it's usable in DateTime comparisons
    if (value instanceof Date) {
      Date d = (Date) value;
      return DateTime.newInstanceGmt(d.year(), d.month(), d.day(), 0, 0, 0);
    }
    try {
      String dtStr = String.valueOf(value).trim();
      // DD/MM/YYYY → convert to YYYY-MM-DD before further processing
      if (dtStr.length() == 10 && dtStr.substring(2, 3) == '/') {
        dtStr =
          dtStr.substring(6, 10) +
          '-' +
          dtStr.substring(3, 5) +
          '-' +
          dtStr.substring(0, 2);
      }
      // Date-only string (YYYY-MM-DD) → treat as midnight UTC
      if (dtStr.length() == 10 && dtStr.substring(4, 5) == '-') {
        return DateTime.valueOfGmt(dtStr + ' 00:00:00');
      }
      // Strip milliseconds (.SSS) — must happen before stripping timezone
      Integer dotIdx = dtStr.indexOf('.');
      if (dotIdx >= 19) {
        dtStr = dtStr.substring(0, dotIdx);
      }
      // Extract and apply timezone offset before discarding it.
      // Supported suffixes: Z, +HH:mm, -HH:mm, +HHmm, -HHmm (after the 19-char datetime)
      Integer offsetMinutes = 0;
      if (dtStr.length() > 19) {
        String suffix = dtStr.substring(19);
        if (suffix == 'Z' || suffix == 'z') {
          offsetMinutes = 0;
        } else if (suffix.length() >= 5) {
          String sign = suffix.substring(0, 1);
          // Remove colon separator if present (+05:30 → +0530)
          String digits = suffix.substring(1).replace(':', '');
          if (
            (sign == '+' ||
            sign == '-') &&
            digits.length() >= 4 &&
            digits.substring(0, 4).isNumeric()
          ) {
            Integer offsetHours = Integer.valueOf(digits.substring(0, 2));
            Integer offsetMins = Integer.valueOf(digits.substring(2, 4));
            offsetMinutes = offsetHours * 60 + offsetMins;
            if (sign == '-') {
              offsetMinutes = -offsetMinutes;
            }
          }
        }
        dtStr = dtStr.substring(0, 19);
      }
      dtStr = dtStr.removeEnd('Z');
      dtStr = dtStr.replace('T', ' '); // ISO T → space for valueOfGmt
      DateTime parsed = DateTime.valueOfGmt(dtStr);
      if (parsed != null && offsetMinutes != 0) {
        // Subtract the offset to convert local time → UTC
        parsed = parsed.addMinutes(-offsetMinutes);
      }
      return parsed;
    } catch (Exception e) {
      // Fall through to return null
    }
    return null;
  }

  private static Boolean compareDates(Date left, Date right, String op) {
    String o = op.trim().toLowerCase();
    if (o == '=')
      return left == right;
    if (o == '!=')
      return left != right;
    if (o == '>')
      return left > right;
    if (o == '<')
      return left < right;
    if (o == '>=')
      return left >= right;
    if (o == '<=')
      return left <= right;
    return false;
  }

  private static Boolean compareDateTimes(
    DateTime left,
    DateTime right,
    String op
  ) {
    String o = op.trim().toLowerCase();
    if (o == '=')
      return left == right;
    if (o == '!=')
      return left != right;
    if (o == '>')
      return left > right;
    if (o == '<')
      return left < right;
    if (o == '>=')
      return left >= right;
    if (o == '<=')
      return left <= right;
    return false;
  }

  /**
   * Converts a compareTo result (1, 0, -1) to a boolean based on the operator.
   * cmp > 0 means left > right
   * cmp == 0 means left == right
   * cmp < 0 means left < right
   */
  @TestVisible
  private static Boolean compareResult(Integer cmp, String operator) {
    String op = operator.trim().toLowerCase();
    if (op == '=') {
      return cmp == 0;
    }
    if (op == '!=') {
      return cmp != 0;
    }
    if (op == '>') {
      return cmp > 0;
    }
    if (op == '<') {
      return cmp < 0;
    }
    if (op == '>=') {
      return cmp >= 0;
    }
    if (op == '<=') {
      return cmp <= 0;
    }
    return false;
  }

  private static Boolean evaluateIn(Object leftValue, Object rightValue) {
    if (rightValue == null) {
      return false;
    }
    // Build candidate list from right side (comma-separated string or List)
    List<String> candidates = new List<String>();
    if (rightValue instanceof List<Object>) {
      for (Object v : (List<Object>) rightValue) {
        candidates.add(String.valueOf(v).trim().toLowerCase());
      }
    } else {
      for (String s : String.valueOf(rightValue).split(',')) {
        candidates.add(s.trim().toLowerCase());
      }
    }
    // Expand left side: multi-select picklist values are semicolon-separated
    List<String> leftItems = new List<String>();
    if (leftValue != null) {
      for (String s : String.valueOf(leftValue).split(';')) {
        leftItems.add(s.trim().toLowerCase());
      }
    }
    for (String item : leftItems) {
      for (String candidate : candidates) {
        if (item == candidate) {
          return true;
        }
      }
    }
    return false;
  }

  /**
   * Evaluates `contains` / `not contains`.
   *
   * For multi-select picklist fields (semicolon-separated values like "Tech;Finance"),
   * checks for an exact item match first (case-insensitive).
   * Falls back to substring match for text/textarea fields.
   */
  private static Boolean evaluateContains(Object leftValue, Object rightValue) {
    if (leftValue == null || rightValue == null) {
      return false;
    }
    String left = String.valueOf(leftValue);
    String needle = String.valueOf(rightValue).trim().toLowerCase();
    // Exact item match for multi-select picklist (semicolon-delimited)
    if (left.contains(';')) {
      for (String item : left.split(';')) {
        if (item.trim().toLowerCase() == needle) {
          return true;
        }
      }
    }
    // Substring match for text, textarea, picklist, etc.
    return left.toLowerCase().contains(needle);
  }

  /**
   * Returns true when the value is a Checkbox/Boolean field.
   * After JSON.deserializeUntyped(), checkbox fields are actual Boolean instances.
   * Also recognises "true"/"false" strings to handle user-entered condition values.
   */
  @TestVisible
  private static Boolean isBooleanType(Object value) {
    if (value instanceof Boolean) {
      return true;
    }
    if (value instanceof String) {
      String s = ((String) value).trim().toLowerCase();
      return s == 'true' || s == 'false';
    }
    return false;
  }

  /**
   * Coerces a value to Boolean. Accepts:
   *   - Boolean instances
   *   - "true" / "false" (case-insensitive)
   *   - "1" / "0"
   *   - "yes" / "no"
   * Returns null for unrecognised values (fail-closed).
   */
  @TestVisible
  private static Boolean toBoolean(Object value) {
    if (value instanceof Boolean) {
      return (Boolean) value;
    }
    if (value instanceof String) {
      String s = ((String) value).trim().toLowerCase();
      if (s == 'true' || s == '1' || s == 'yes') {
        return true;
      }
      if (s == 'false' || s == '0' || s == 'no') {
        return false;
      }
    }
    return null;
  }

  /**
   * Evaluates a condition where at least one side is a Boolean/Checkbox field.
   * Only = and != are meaningful for booleans; all other operators return false.
   */
  @TestVisible
  private static Boolean evaluateBooleanCondition(
    Object leftValue,
    Object rightValue,
    String operator
  ) {
    Boolean left = toBoolean(leftValue);
    Boolean right = toBoolean(rightValue);
    if (left == null || right == null) {
      return false;
    }
    if (operator == '=') {
      return left == right;
    }
    if (operator == '!=') {
      return left != right;
    }
    return false;
  }

  /**
   * Coerces a value to Decimal when possible, otherwise returns it as a
   * trimmed String. Used for equality and numeric comparisons.
   *
   * Strips common user-entered formatting before parsing:
   *   commas (thousands separator): "50,000"  → 50000
   *   currency symbols:             "₹36,900" → 36900
   *   leading/trailing whitespace
   *
   * Dates and DateTimes are preserved as-is and handled by date-specific logic.
   */
  @TestVisible
  private static Object coerce(Object value) {
    if (value == null) {
      return null;
    }
    // Preserve Date and DateTime objects for date-specific comparisons.
    if (value instanceof Date || value instanceof DateTime) {
      return value;
    }
    // Normalize all numeric types to Decimal so that Object == Object
    // comparisons work correctly regardless of source type.
    // Without this, Decimal(5000.0) == Long(5000) returns false in Apex.
    if (value instanceof Decimal) {
      return value;
    }
    if (value instanceof Integer) {
      return Decimal.valueOf((Integer) value);
    }
    if (value instanceof Long) {
      return Decimal.valueOf((Long) value);
    }
    if (value instanceof Double) {
      return Decimal.valueOf(String.valueOf(value));
    }
    String text = String.valueOf(value).trim();
    if (String.isBlank(text)) {
      return '';
    }
    String cleaned = stripNumericFormatting(text);
    try {
      return Decimal.valueOf(cleaned);
    } catch (Exception e) {
      return text;
    }
  }

  /**
   * Strips thousands commas and leading currency/symbol characters so that
   * user-entered values like "50,000" or "₹36,900.00" parse as Decimals.
   * Only strips if the result looks numeric — avoids corrupting plain strings.
   */
  private static String stripNumericFormatting(String text) {
    if (String.isBlank(text)) {
      return text;
    }
    String s = text.trim();
    // Strip one leading currency/symbol character ($, £, ₹, €, ¥ …)
    // Guard: keep '-' (negative) and '.' (leading decimal like ".5")
    String first = s.substring(0, 1);
    if (s.length() > 1 && !first.isNumeric() && first != '-' && first != '.') {
      s = s.substring(1).trim();
    }
    // Strip commas used as thousands separators
    s = s.replace(',', '');
    return s;
  }

  /**
   * Compares left and right as Decimal values.
   * Returns null when either operand is not numeric (fail-closed for callers).
   * Only coerce()-produced Decimal instances are treated as numeric;
   * String operands are rejected so that non-numeric comparisons never
   * silently coerce to 0 and produce a false-truthy result.
   */
  private static Integer compareAsDecimal(Object left, Object right) {
    if (!(left instanceof Decimal) || !(right instanceof Decimal)) {
      return null;
    }
    Decimal l = (Decimal) left;
    Decimal r = (Decimal) right;
    Decimal diff = l - r;
    if (diff > 0) {
      return 1;
    }
    if (diff < 0) {
      return -1;
    }
    return 0;
  }

  private static List<String> tokenize(String logic) {
    List<String> tokens = new List<String>();
    String s = logic.trim();
    Integer i = 0;
    while (i < s.length()) {
      String ch = s.substring(i, i + 1);
      if (ch == ' ') {
        i++;
        continue;
      }
      if (ch == '(' || ch == ')') {
        tokens.add(ch);
        i++;
        continue;
      }
      Integer j = i;
      while (j < s.length()) {
        String nc = s.substring(j, j + 1);
        if (nc == ' ' || nc == '(' || nc == ')') {
          break;
        }
        j++;
      }
      tokens.add(s.substring(i, j));
      i = j;
    }
    return tokens;
  }

  private static Boolean isNumericToken(String token) {
    return !String.isBlank(token) && Pattern.matches('^\\d+$', token.trim());
  }

  private static Integer precedence(String op) {
    String u = String.valueOf(op).trim().toUpperCase();
    if (u == 'AND') {
      return 2;
    }
    if (u == 'OR') {
      return 1;
    }
    return 0;
  }

  private static Boolean applyOp(List<Object> stack, String op) {
    if (stack.size() < 2) {
      return false;
    }
    Object right = stack.remove(stack.size() - 1);
    Object left = stack.remove(stack.size() - 1);
    Boolean l = left instanceof Boolean ? (Boolean) left : false;
    Boolean r = right instanceof Boolean ? (Boolean) right : false;
    String u = String.valueOf(op).trim().toUpperCase();
    if (u == 'AND') {
      stack.add(l && r);
      return true;
    }
    if (u == 'OR') {
      stack.add(l || r);
      return true;
    }
    return false;
  }
}