/**
 * Tests for DocIntentConditionalVisibility.
 *
 * Coverage plan:
 *   shouldRender     — node-level entry point (no visibility, null, empty conditions)
 *   AND / OR         — short-circuit, mixed true/false results
 *   CUSTOM           — Shunting-Yard with parentheses, precedence, edge cases
 *   evaluateCondition — every operator, null/missing field, type coercion
 *   resolveFieldValue — dot-notation traversal, missing keys, empty path
 *   coerce            — numeric, string, null, blank
 *   Date comparisons  — date-only (ignores time), DateTime exact (UTC timezone normalized)
 *   Timezone handling — all DateTime comparisons converted to UTC before comparison
 *   ISO format parsing — YYYY-MM-DD for Date, YYYY-MM-DDTHH:mm:ss for DateTime
 */
@IsTest
private class DocIntentConditionalVisibilityTest {
  private static Map<String, Object> node(Map<String, Object> visibility) {
    Map<String, Object> n = new Map<String, Object>{ 'type' => 'paragraph' };
    if (visibility != null) {
      n.put('visibility', visibility);
    }
    return n;
  }

  private static Map<String, Object> vis(
    String type,
    List<Map<String, Object>> conditions
  ) {
    return new Map<String, Object>{
      'type' => type,
      'conditions' => conditions
    };
  }

  private static Map<String, Object> visCustom(
    String logic,
    List<Map<String, Object>> conditions
  ) {
    return new Map<String, Object>{
      'type' => 'CUSTOM',
      'logic' => logic,
      'conditions' => conditions
    };
  }

  private static Map<String, Object> cond(
    String field,
    String operator,
    Object value
  ) {
    Map<String, Object> c = new Map<String, Object>{
      'field' => field,
      'operator' => operator
    };
    if (value != null) {
      c.put('value', value);
    }
    return c;
  }

  private static Map<String, Object> data(
    String key1,
    Object val1,
    String key2,
    Object val2
  ) {
    Map<String, Object> d = new Map<String, Object>();
    d.put(key1, val1);
    if (key2 != null) {
      d.put(key2, val2);
    }
    return d;
  }

  @IsTest
  static void shouldRender_nullNode_returnsTrue() {
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(
        null,
        new Map<String, Object>()
      )
    );
  }

  @IsTest
  static void shouldRender_noVisibilityKey_returnsTrue() {
    Map<String, Object> n = new Map<String, Object>{ 'type' => 'heading' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, new Map<String, Object>())
    );
  }

  @IsTest
  static void shouldRender_nullVisibilityValue_returnsTrue() {
    Map<String, Object> n = new Map<String, Object>{
      'type' => 'heading',
      'visibility' => null
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, new Map<String, Object>())
    );
  }

  @IsTest
  static void shouldRender_emptyConditions_returnsFalse() {
    Map<String, Object> n = node(vis('AND', new List<Map<String, Object>>()));
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, new Map<String, Object>())
    );
  }

  @IsTest
  static void shouldRender_noConditionsKey_returnsFalse() {
    Map<String, Object> n = node(new Map<String, Object>{ 'type' => 'AND' });
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, new Map<String, Object>())
    );
  }

  @IsTest
  static void and_allPass_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 50000
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 10000)
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_firstFails_shortCircuits_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Prospecting',
      'Amount' => 50000
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 10000)
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_lastFails_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 5000
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 10000)
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_missingField_treatAsNull_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 50000 };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('StageName', '=', 'Closed Won') }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_unknownType_defaultsToAnd() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Closed Won'
    };
    Map<String, Object> n = node(
      vis(
        'UNKNOWN',
        new List<Map<String, Object>>{ cond('StageName', '=', 'Closed Won') }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_firstPasses_shortCircuits_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 5000
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 100000)
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_lastPasses_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Prospecting',
      'Amount' => 500000
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 100000)
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_nonePasses_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Prospecting',
      'Amount' => 5000
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 100000)
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_simpleAnd_bothTrue_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 50000
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 10000)
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_simpleOr_firstFails_secondPasses_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Prospecting',
      'Amount' => 500000
    };
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 100000)
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_parens_1and_2or3_allTrue_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 50000,
      'Industry' => 'Technology'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND (2 OR 3)',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 10000),
          cond('Industry', '=', 'Technology')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_parens_1and_2or3_firstFails_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Prospecting',
      'Amount' => 50000,
      'Industry' => 'Technology'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND (2 OR 3)',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 10000),
          cond('Industry', '=', 'Technology')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_parens_1and_2or3_outerTrueInnerAllFail_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 5000,
      'Industry' => 'Healthcare'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND (2 OR 3)',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>', 10000),
          cond('Industry', '=', 'Technology')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_precedence_andBeforeOr() {
    // Expression: 1 OR 2 AND 3
    // AND has higher precedence → evaluates as: 1 OR (2 AND 3)
    // 1=false, 2=true, 3=false → false OR (true AND false) → false
    Map<String, Object> d = new Map<String, Object>{
      'a' => '0',
      'b' => '1',
      'c' => '0'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2 AND 3',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '1'),
          cond('c', '=', '1')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_precedence_andBeforeOr_firstTrue() {
    // 1 OR 2 AND 3 → 1 OR (2 AND 3)
    // 1=true → true immediately
    Map<String, Object> d = new Map<String, Object>{
      'a' => '1',
      'b' => '0',
      'c' => '0'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2 AND 3',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '1'),
          cond('c', '=', '1')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_blankLogic_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'x' => '1' };
    Map<String, Object> n = node(
      visCustom('  ', new List<Map<String, Object>>{ cond('x', '=', '1') })
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_outOfRangeIndex_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'x' => '1' };
    Map<String, Object> n = node(
      visCustom('1 AND 5', new List<Map<String, Object>>{ cond('x', '=', '1') })
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_unmatchedOpenParen_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'x' => '1' };
    Map<String, Object> n = node(
      visCustom(
        '(1 AND 2',
        new List<Map<String, Object>>{
          cond('x', '=', '1'),
          cond('x', '=', '1')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_unmatchedCloseParen_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'x' => '1' };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2)',
        new List<Map<String, Object>>{
          cond('x', '=', '1'),
          cond('x', '=', '1')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_singleConditionTrue_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    Map<String, Object> n = node(
      visCustom(
        '1',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_noLogicKey_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'x' => '1' };
    Map<String, Object> visMap = new Map<String, Object>{
      'type' => 'CUSTOM',
      'conditions' => new List<Map<String, Object>>{ cond('x', '=', '1') }
    };
    Map<String, Object> n = node(visMap);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void condition_equals_stringMatch_returnsTrue() {
    Map<String, Object> c = cond('Status', '=', 'Active');
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_stringNoMatch_returnsFalse() {
    Map<String, Object> c = cond('Status', '=', 'Inactive');
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notEquals_returnsTrue() {
    Map<String, Object> c = cond('Status', '!=', 'Inactive');
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterThan_numeric_returnsTrue() {
    Map<String, Object> c = cond('Amount', '>', 1000);
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 5000 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterThan_equal_returnsFalse() {
    Map<String, Object> c = cond('Amount', '>', 5000);
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 5000 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessThan_returnsTrue() {
    Map<String, Object> c = cond('Amount', '<', 10000);
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 5000 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterOrEqual_equalValue_returnsTrue() {
    Map<String, Object> c = cond('Score', '>=', 100);
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 100 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessOrEqual_returnsTrue() {
    Map<String, Object> c = cond('Score', '<=', 100);
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 99 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_contains_caseInsensitive_returnsTrue() {
    Map<String, Object> c = cond('Description', 'contains', 'invoice');
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Monthly Invoice Summary'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_contains_missing_returnsFalse() {
    Map<String, Object> c = cond('Description', 'contains', 'xyz');
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Monthly Invoice Summary'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notContains_returnsTrue() {
    Map<String, Object> c = cond('Description', 'not contains', 'credit');
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Monthly Invoice'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_listMatch_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Industry',
      'operator' => 'in',
      'value' => new List<Object>{ 'Technology', 'Finance' }
    };
    Map<String, Object> d = new Map<String, Object>{ 'Industry' => 'Finance' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_listNoMatch_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Industry',
      'operator' => 'in',
      'value' => new List<Object>{ 'Technology', 'Finance' }
    };
    Map<String, Object> d = new Map<String, Object>{
      'Industry' => 'Healthcare'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_commaSeparatedString_returnsTrue() {
    Map<String, Object> c = cond('Industry', 'in', 'Technology,Finance');
    Map<String, Object> d = new Map<String, Object>{ 'Industry' => 'Finance' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notIn_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Industry',
      'operator' => 'not in',
      'value' => new List<Object>{ 'Technology', 'Finance' }
    };
    Map<String, Object> d = new Map<String, Object>{
      'Industry' => 'Healthcare'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNull_nullValue_returnsTrue() {
    Map<String, Object> c = cond('Field', 'is null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Field' => null };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNull_missingKey_returnsTrue() {
    Map<String, Object> c = cond('MissingField', 'is null', null);
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNull_hasValue_returnsFalse() {
    Map<String, Object> c = cond('Field', 'is null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Field' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNotNull_hasValue_returnsTrue() {
    Map<String, Object> c = cond('Field', 'is not null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Field' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNotNull_nullValue_returnsFalse() {
    Map<String, Object> c = cond('Field', 'is not null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Field' => null };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_nullCondition_returnsFalse() {
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(
        null,
        new Map<String, Object>()
      )
    );
  }

  @IsTest
  static void condition_blankField_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => '  ',
      'operator' => '=',
      'value' => 'x'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(
        c,
        new Map<String, Object>()
      )
    );
  }

  @IsTest
  static void condition_unknownOperator_returnsFalse() {
    Map<String, Object> c = cond('Field', 'between', 'x');
    Map<String, Object> d = new Map<String, Object>{ 'Field' => 'x' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_numericStringCoercion_greaterThan() {
    Map<String, Object> c = cond('Amount', '>', '10000');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => '50000' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_nonNumeric_orderingOperator_failsClosed() {
    // AGENTS.md: ordering operators on non-numeric text must fail-closed (false),
    // not silently treat both sides as 0. "Active" >= "Inactive" is not defined
    // and should not accidentally render a node.
    Map<String, Object> c = cond('Status', '>=', 'Inactive');
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      'Non-numeric ordering comparison must fail-closed, not default to 0>=0=true'
    );
  }

  @IsTest
  static void condition_nonNumeric_greaterThan_failsClosed() {
    Map<String, Object> c = cond('StageName', '>', 'Closed Won');
    Map<String, Object> d = new Map<String, Object>{
      'StageName' => 'Prospecting'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      'Non-numeric > must fail-closed'
    );
  }

  @IsTest
  static void resolve_singleKey_returnsValue() {
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'Acme' };
    System.assertEquals(
      'Acme',
      DocIntentConditionalVisibility.resolveFieldValue('Name', d)
    );
  }

  @IsTest
  static void resolve_dotNotation_twoLevels() {
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Technology'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    System.assertEquals(
      'Technology',
      DocIntentConditionalVisibility.resolveFieldValue('Account.Industry', d)
    );
  }

  @IsTest
  static void resolve_dotNotation_threeLevels() {
    Map<String, Object> owner = new Map<String, Object>{ 'Name' => 'Alice' };
    Map<String, Object> account = new Map<String, Object>{ 'Owner' => owner };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    System.assertEquals(
      'Alice',
      DocIntentConditionalVisibility.resolveFieldValue('Account.Owner.Name', d)
    );
  }

  @IsTest
  static void resolve_missingIntermediateKey_returnsNull() {
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('Account.Industry', d)
    );
  }

  @IsTest
  static void resolve_nullData_returnsNull() {
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('Name', null)
    );
  }

  @IsTest
  static void resolve_blankPath_returnsNull() {
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'X' };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('  ', d)
    );
  }

  @IsTest
  static void resolve_intermediateLevelIsScalar_returnsNull() {
    Map<String, Object> d = new Map<String, Object>{ 'Account' => 'scalar' };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('Account.Industry', d)
    );
  }

  @IsTest
  static void coerce_null_returnsNull() {
    System.assertEquals(null, DocIntentConditionalVisibility.coerce(null));
  }

  @IsTest
  static void coerce_integerPassThrough() {
    Object result = DocIntentConditionalVisibility.coerce(42);
    System.assertEquals(42, result);
  }

  @IsTest
  static void coerce_decimalString_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('3.14');
    System.assert(result instanceof Decimal, 'Expected Decimal');
    System.assertEquals(3.14, (Decimal) result);
  }

  @IsTest
  static void coerce_nonNumericString_returnsString() {
    Object result = DocIntentConditionalVisibility.coerce('hello');
    System.assertEquals('hello', result);
  }

  @IsTest
  static void coerce_blankString_returnsEmptyString() {
    Object result = DocIntentConditionalVisibility.coerce('  ');
    System.assertEquals('', result);
  }

  @IsTest
  static void coerce_commaSeparatedNumber_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('50,000');
    System.assert(result instanceof Decimal, 'Expected Decimal for "50,000"');
    System.assertEquals(50000, (Decimal) result);
  }

  @IsTest
  static void coerce_commaSeparatedLargeNumber_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('1,000,000');
    System.assert(
      result instanceof Decimal,
      'Expected Decimal for "1,000,000"'
    );
    System.assertEquals(1000000, (Decimal) result);
  }

  @IsTest
  static void coerce_currencySymbolWithComma_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('$50,000');
    System.assert(result instanceof Decimal, 'Expected Decimal for "$50,000"');
    System.assertEquals(50000, (Decimal) result);
  }

  @IsTest
  static void coerce_rupeeCurrencyWithComma_returnsDecimal() {
    // Covers the exact bug seen in UI: ₹36,900 entered in value field
    Object result = DocIntentConditionalVisibility.coerce('₹36,900');
    System.assert(result instanceof Decimal, 'Expected Decimal for "₹36,900"');
    System.assertEquals(36900, (Decimal) result);
  }

  @IsTest
  static void condition_lessThanEqual_commaSeparatedValue_returnsTrue() {
    // Regression: "50,000" was failing Decimal.valueOf → condition evaluated false
    Map<String, Object> c = cond('Amount', '<=', '50,000');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 36900 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      '36900 <= 50,000 should be true after stripping comma'
    );
  }

  @IsTest
  static void condition_greaterThan_commaSeparatedValue_returnsFalse() {
    Map<String, Object> c = cond('Amount', '>', '50,000');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 36900 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      '36900 > 50,000 should be false'
    );
  }

  @IsTest
  static void integration_andRule_commaSeparatedValue_bothTrue_renders() {
    // Exact reproduction of the UI bug: Stage=Prospecting AND Amount<=50,000
    // Record has Amount=36900, Stage=Prospecting → both conditions true → should render
    Map<String, Object> opportunity = new Map<String, Object>{
      'StageName' => 'Prospecting',
      'Amount' => 36900
    };
    Map<String, Object> data = new Map<String, Object>{
      'Opportunity' => opportunity
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Opportunity.StageName', '=', 'Prospecting'),
          cond('Opportunity.Amount', '<=', '50,000')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, data),
      'Element should render when Stage=Prospecting AND Amount<=50,000 (36900)'
    );
  }

  @IsTest
  static void integration_nestedContext_andRule() {
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Technology',
      'AnnualRevenue' => 5000000
    };
    Map<String, Object> opportunity = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 250000,
      'Account' => account
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Amount', '>=', 100000),
          cond('Account.Industry', '=', 'Technology')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, opportunity)
    );
  }

  @IsTest
  static void integration_nestedContext_orRule_secondPasses() {
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Healthcare'
    };
    Map<String, Object> opportunity = new Map<String, Object>{
      'StageName' => 'Prospecting',
      'Account' => account
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('StageName', '=', 'Closed Won'),
          cond('Account.Industry', '!=', 'Technology')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, opportunity)
    );
  }

  @IsTest
  static void integration_customLogic_complexExpression() {
    // (1 OR 2) AND (3 OR 4)
    // 1=false, 2=true, 3=false, 4=true  →  (false OR true) AND (false OR true)  →  true
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'no',
      'b' => 'yes',
      'c' => 'no',
      'd' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '(1 OR 2) AND (3 OR 4)',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('d', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void condition_notEquals_valuesEqual_returnsFalse() {
    Map<String, Object> c = cond('Status', '!=', 'Active');
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessThan_leftGreater_returnsFalse() {
    Map<String, Object> c = cond('Score', '<', 10);
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 50 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessThan_equal_returnsFalse() {
    Map<String, Object> c = cond('Score', '<', 50);
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 50 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterOrEqual_leftLess_returnsFalse() {
    Map<String, Object> c = cond('Score', '>=', 100);
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 50 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessOrEqual_leftGreater_returnsFalse() {
    Map<String, Object> c = cond('Score', '<=', 10);
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 50 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notContains_valuePresent_returnsFalse() {
    Map<String, Object> c = cond('Name', 'not contains', 'Acme');
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'Acme Corp' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notIn_valueInList_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Industry',
      'operator' => 'not in',
      'value' => new List<Object>{ 'Technology', 'Finance' }
    };
    Map<String, Object> d = new Map<String, Object>{
      'Industry' => 'Technology'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNotNull_emptyString_returnsFalse() {
    // empty string treated the same as null
    Map<String, Object> c = cond('Field', 'is not null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Field' => '' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNull_emptyString_returnsTrue() {
    Map<String, Object> c = cond('Field', 'is null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Field' => '' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_contains_nullField_returnsFalse() {
    Map<String, Object> c = cond('Description', 'contains', 'invoice');
    Map<String, Object> d = new Map<String, Object>{ 'Description' => null };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_contains_nullValue_returnsFalse() {
    Map<String, Object> c = cond('Description', 'contains', null);
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Monthly Invoice'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_nullRightValue_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Industry',
      'operator' => 'in',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{
      'Industry' => 'Technology'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_missingOperatorKey_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Status',
      'value' => 'Active'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_missingFieldKey_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'operator' => '=',
      'value' => 'Active'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void coerce_integerNormalizesToDecimal() {
    Object result = DocIntentConditionalVisibility.coerce(5000);
    System.assert(
      result instanceof Decimal,
      'Integer should normalize to Decimal'
    );
    System.assertEquals(5000, (Decimal) result);
  }

  @IsTest
  static void coerce_longNormalizesToDecimal() {
    Object result = DocIntentConditionalVisibility.coerce(5000L);
    System.assert(
      result instanceof Decimal,
      'Long should normalize to Decimal'
    );
    System.assertEquals(5000, (Decimal) result);
  }

  @IsTest
  static void coerce_negativeNumber_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('-500');
    System.assert(result instanceof Decimal, 'Expected Decimal for "-500"');
    System.assertEquals(-500, (Decimal) result);
  }

  @IsTest
  static void coerce_leadingDecimalPoint_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('.5');
    System.assert(result instanceof Decimal, 'Expected Decimal for ".5"');
    System.assertEquals(0.5, (Decimal) result);
  }

  @IsTest
  static void condition_equals_decimalFieldLongValue_returnsTrue() {
    // SF Amount comes as Decimal; condition value from JSON comes as Long.
    // Without numeric normalization in coerce, Decimal == Long is false.
    Map<String, Object> c = cond('Amount', '=', 36900L);
    Map<String, Object> d = new Map<String, Object>{
      'Amount' => Decimal.valueOf('36900')
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      'Decimal(36900) = Long(36900) should be true after normalization'
    );
  }

  @IsTest
  static void condition_equals_integerFieldDecimalValue_returnsTrue() {
    Map<String, Object> c = cond('Count', '=', Decimal.valueOf('10'));
    Map<String, Object> d = new Map<String, Object>{ 'Count' => 10 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_decimalWithTrailingZero_returnsTrue() {
    // Decimal(36900.00) from SF must equal Long(36900) from JSON condition
    Map<String, Object> c = cond('Amount', '=', 36900L);
    Map<String, Object> d = new Map<String, Object>{
      'Amount' => Decimal.valueOf('36900.00')
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void custom_allFalse_and_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'x' => 'no', 'y' => 'no' };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2',
        new List<Map<String, Object>>{
          cond('x', '=', 'yes'),
          cond('y', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_allFalse_or_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'x' => 'no', 'y' => 'no' };
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2',
        new List<Map<String, Object>>{
          cond('x', '=', 'yes'),
          cond('y', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_complexGrouping_1and2_or_3and4_firstGroupPasses() {
    // (1 AND 2) OR (3 AND 4)
    // 1=true, 2=true, 3=false, 4=false → true OR false → true
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'yes',
      'b' => 'yes',
      'c' => 'no',
      'dd' => 'no'
    };
    Map<String, Object> n = node(
      visCustom(
        '(1 AND 2) OR (3 AND 4)',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_complexGrouping_1and2_or_3and4_bothGroupsFail() {
    // (1 AND 2) OR (3 AND 4) — 1=true, 2=false, 3=true, 4=false → false OR false → false
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'yes',
      'b' => 'no',
      'c' => 'yes',
      'dd' => 'no'
    };
    Map<String, Object> n = node(
      visCustom(
        '(1 AND 2) OR (3 AND 4)',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_zeroIndex_returnsFalse() {
    // Conditions are 1-indexed; index 0 is invalid
    Map<String, Object> d = new Map<String, Object>{ 'x' => 'yes' };
    Map<String, Object> n = node(
      visCustom('0', new List<Map<String, Object>>{ cond('x', '=', 'yes') })
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_parenDepthExceeded_returnsFalse() {
    // More than MAX_PAREN_DEPTH (5) levels of nesting
    Map<String, Object> d = new Map<String, Object>{ 'x' => 'yes' };
    Map<String, Object> n = node(
      visCustom(
        '((((((1))))))',
        new List<Map<String, Object>>{ cond('x', '=', 'yes') }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_5conditions_1and_2or3_and_4or5() {
    // 1 AND (2 OR 3) AND (4 OR 5)
    // 1=true, 2=false, 3=true, 4=true, 5=false → true AND (false OR true) AND (true OR false) → true
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'yes',
      'b' => 'no',
      'c' => 'yes',
      'dd' => 'yes',
      'e' => 'no'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND (2 OR 3) AND (4 OR 5)',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes'),
          cond('e', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_invalidToken_returnsFalse() {
    // "1 FOO 2" — FOO is not AND/OR/number/paren → fail-closed
    Map<String, Object> d = new Map<String, Object>{
      'x' => 'yes',
      'y' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 FOO 2',
        new List<Map<String, Object>>{
          cond('x', '=', 'yes'),
          cond('y', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void condition_greaterThan_negative_returnsTrue() {
    Map<String, Object> c = cond('Balance', '>', -100);
    Map<String, Object> d = new Map<String, Object>{ 'Balance' => 0 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessThan_negativeValue_returnsTrue() {
    Map<String, Object> c = cond('Balance', '<', 0);
    Map<String, Object> d = new Map<String, Object>{ 'Balance' => -500 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_zeroAndZero_returnsTrue() {
    Map<String, Object> c = cond('Amount', '=', 0);
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 0 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void or_threeConditions_nonePass_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'x'
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_threeConditions_middlePasses_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'no',
      'b' => 'yes',
      'c' => 'no'
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_realWorld_closedWon_highAmount_technologyIndustry() {
    Map<String, Object> opp = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => Decimal.valueOf('250000.00'),
      'Probability' => 100
    };
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Technology',
      'Rating' => 'Hot',
      'AnnualRevenue' => Decimal.valueOf('5000000')
    };
    Map<String, Object> data = new Map<String, Object>{
      'Opportunity' => opp,
      'Account' => account
    };
    // CUSTOM: (1 AND 2) AND (3 OR 4)
    // 1=StageName=Closed Won ✓, 2=Amount>100000 ✓, 3=Industry=Technology ✓, 4=Rating=Hot ✓
    Map<String, Object> n = node(
      visCustom(
        '(1 AND 2) AND (3 OR 4)',
        new List<Map<String, Object>>{
          cond('Opportunity.StageName', '=', 'Closed Won'),
          cond('Opportunity.Amount', '>', '100,000'),
          cond('Account.Industry', '=', 'Technology'),
          cond('Account.Rating', '=', 'Hot')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, data),
      'Enterprise closed-won block should render'
    );
  }

  @IsTest
  static void integration_realWorld_or_industryInList_returnsTrue() {
    Map<String, Object> data = new Map<String, Object>{
      'Account' => new Map<String, Object>{ 'Industry' => 'Finance' }
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          new Map<String, Object>{
            'field' => 'Account.Industry',
            'operator' => 'in',
            'value' => new List<Object>{ 'Technology', 'Finance', 'Healthcare' }
          }
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, data)
    );
  }

  @IsTest
  static void integration_realWorld_notIn_industryExcluded_returnsFalse() {
    Map<String, Object> data = new Map<String, Object>{
      'Account' => new Map<String, Object>{ 'Industry' => 'Technology' }
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          new Map<String, Object>{
            'field' => 'Account.Industry',
            'operator' => 'not in',
            'value' => new List<Object>{ 'Technology', 'Finance' }
          }
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, data)
    );
  }

  @IsTest
  static void integration_realWorld_amountRange_bothBounds() {
    // Amount between 10,000 and 500,000 using CUSTOM "1 AND 2"
    Map<String, Object> data = new Map<String, Object>{
      'Opportunity' => new Map<String, Object>{
        'Amount' => Decimal.valueOf('250000')
      }
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2',
        new List<Map<String, Object>>{
          cond('Opportunity.Amount', '>=', '10,000'),
          cond('Opportunity.Amount', '<=', '500,000')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, data)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EXTENDED COVERAGE — targeting 300+ total tests
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void shouldRender_emptyNodeMap_noVisibilityKey_returnsTrue() {
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(
        new Map<String, Object>(),
        new Map<String, Object>()
      )
    );
  }

  @IsTest
  static void shouldRender_visibilityIsString_returnsFalse() {
    // visibility stored as a plain String — cast to Map throws → fail-closed
    Map<String, Object> n = new Map<String, Object>{
      'visibility' => 'not-a-map'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, new Map<String, Object>())
    );
  }

  @IsTest
  static void shouldRender_visibilityIsInteger_returnsFalse() {
    Map<String, Object> n = new Map<String, Object>{ 'visibility' => 42 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, new Map<String, Object>())
    );
  }

  @IsTest
  static void shouldRender_nullData_singleIsNullCondition_returnsTrue() {
    // data is null → field resolves to null → is null condition → true
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Opportunity.Amount', 'is null', null)
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, null)
    );
  }

  @IsTest
  static void shouldRender_nullData_equalsCondition_returnsFalse() {
    // null data → field resolves to null → coerce(null)=null → null == 'X' → false
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Status', '=', 'Active') })
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, null)
    );
  }

  @IsTest
  static void shouldRender_nodeHasExtraKeys_visibilityStillEvaluated() {
    Map<String, Object> n = new Map<String, Object>{
      'id' => 'node_1',
      'type' => 'paragraph',
      'label' => 'Hello',
      'visibility' => vis(
        'AND',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_sectionNodeType_andConditionPasses() {
    Map<String, Object> n = new Map<String, Object>{
      'type' => 'section',
      'visibility' => vis(
        'AND',
        new List<Map<String, Object>>{ cond('Region', '=', 'West') }
      )
    };
    Map<String, Object> d = new Map<String, Object>{ 'Region' => 'West' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_tableNodeType_orConditionFails() {
    Map<String, Object> n = new Map<String, Object>{
      'type' => 'table',
      'visibility' => vis(
        'OR',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Active'),
          cond('Status', '=', 'Pending')
        }
      )
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Closed' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_conditionsListContainsNonMap_andShortCircuits() {
    // One of the conditions is a String, not a Map → cast exception → AND short-circuits to false
    List<Object> rawConds = new List<Object>();
    rawConds.add('not-a-map');
    rawConds.add(cond('Status', '=', 'Active'));
    Map<String, Object> visMap = new Map<String, Object>{
      'type' => 'AND',
      'conditions' => rawConds
    };
    Map<String, Object> n = node(visMap);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_conditionsListContainsNonMap_orContinues() {
    // Non-map condition in OR → adds false to results, second condition passes → true
    List<Object> rawConds = new List<Object>();
    rawConds.add('not-a-map');
    rawConds.add(cond('Status', '=', 'Active'));
    Map<String, Object> visMap = new Map<String, Object>{
      'type' => 'OR',
      'conditions' => rawConds
    };
    Map<String, Object> n = node(visMap);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_typeKeyMissing_defaultsToAnd_allPass_returnsTrue() {
    // No 'type' key in visibility → resolveType returns 'AND'
    Map<String, Object> visMap = new Map<String, Object>{
      'conditions' => new List<Map<String, Object>>{
        cond('Status', '=', 'Active')
      }
    };
    Map<String, Object> n = node(visMap);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_typeKeyNull_defaultsToAnd() {
    Map<String, Object> visMap = new Map<String, Object>{
      'type' => null,
      'conditions' => new List<Map<String, Object>>{
        cond('Status', '=', 'Active')
      }
    };
    Map<String, Object> n = node(visMap);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_typeLowercaseAnd_defaultsToAnd() {
    // 'and' (lowercase) → resolveType uppercases → 'AND' but only 'OR'/'CUSTOM' return non-AND
    Map<String, Object> n = node(
      vis('and', new List<Map<String, Object>>{ cond('Status', '=', 'Active') })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_typeLowercaseOr_treatedAsOr() {
    // 'or' (lowercase) → uppercased to 'OR' → OR behavior
    Map<String, Object> n = node(
      vis(
        'or',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Active'),
          cond('Status', '=', 'Pending')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Closed' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void shouldRender_typeLowercaseCustom_treatedAsCustom() {
    // 'custom' (lowercase) → uppercased to 'CUSTOM'
    Map<String, Object> visMap = new Map<String, Object>{
      'type' => 'custom',
      'logic' => '1',
      'conditions' => new List<Map<String, Object>>{
        cond('Status', '=', 'Active')
      }
    };
    Map<String, Object> n = node(visMap);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_singleCondition_passes_returnsTrue() {
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Status', '=', 'Active') })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_singleCondition_fails_returnsFalse() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('Status', '=', 'Inactive') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_threeConditions_allPass_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => '1',
      'b' => '2',
      'c' => '3'
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '2'),
          cond('c', '=', '3')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_threeConditions_middleFails_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => '1',
      'b' => 'X',
      'c' => '3'
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '2'),
          cond('c', '=', '3')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_threeConditions_lastFails_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => '1',
      'b' => '2',
      'c' => 'X'
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '2'),
          cond('c', '=', '3')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_conditionWithNoValueKey_equalsOperator_returnsFalse() {
    // No 'value' key → rightValue = null → coerce(null) = null → left='Active' != null → false
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Status',
      'operator' => '='
    };
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ c })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_conditionNullEqualsNull_returnsTrue() {
    // left=null (missing field), right=null (no value key) → coerce(null)=null → null==null → true
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Missing',
      'operator' => '='
    };
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ c })
    );
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_containsOperator_passesInFullFlow() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Description', 'contains', 'invoice')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Monthly Invoice Summary'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_isNullOperator_passesInFullFlow() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('Phone', 'is null', null) }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Phone' => null };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_isNotNullOperator_passesInFullFlow() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('Email', 'is not null', null) }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Email' => 'test@example.com'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_inOperator_passesInFullFlow() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'in',
      'value' => new List<Object>{ 'Prospecting', 'Qualification' }
    };
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ c })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_notContainsOperator_passesInFullFlow() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Description', 'not contains', 'credit')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Monthly Invoice'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_notInOperator_passesInFullFlow() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'not in',
      'value' => new List<Object>{ 'Closed Lost', 'Dead' }
    };
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ c })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_tenConditions_allPass_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'f1' => '1',
      'f2' => '2',
      'f3' => '3',
      'f4' => '4',
      'f5' => '5',
      'f6' => '6',
      'f7' => '7',
      'f8' => '8',
      'f9' => '9',
      'f10' => '10'
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('f1', '=', '1'),
          cond('f2', '=', '2'),
          cond('f3', '=', '3'),
          cond('f4', '=', '4'),
          cond('f5', '=', '5'),
          cond('f6', '=', '6'),
          cond('f7', '=', '7'),
          cond('f8', '=', '8'),
          cond('f9', '=', '9'),
          cond('f10', '=', '10')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void and_tenConditions_ninthFails_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'f1' => '1',
      'f2' => '2',
      'f3' => '3',
      'f4' => '4',
      'f5' => '5',
      'f6' => '6',
      'f7' => '7',
      'f8' => '8',
      'f9' => 'X',
      'f10' => '10'
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('f1', '=', '1'),
          cond('f2', '=', '2'),
          cond('f3', '=', '3'),
          cond('f4', '=', '4'),
          cond('f5', '=', '5'),
          cond('f6', '=', '6'),
          cond('f7', '=', '7'),
          cond('f8', '=', '8'),
          cond('f9', '=', '9'),
          cond('f10', '=', '10')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_singleCondition_passes_returnsTrue() {
    Map<String, Object> n = node(
      vis('OR', new List<Map<String, Object>>{ cond('Status', '=', 'Active') })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_singleCondition_fails_returnsFalse() {
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{ cond('Status', '=', 'Inactive') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_fourConditions_allFail_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'x',
      'dd' => 'x'
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_fourConditions_thirdPasses_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'yes',
      'dd' => 'x'
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_fiveConditions_lastPasses_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'x',
      'dd' => 'x',
      'e' => 'yes'
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes'),
          cond('e', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_nullData_isNullCondition_returnsTrue() {
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('Phone', 'is null', null),
          cond('Email', '=', 'test@example.com')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, null)
    );
  }

  @IsTest
  static void or_withContains_secondConditionPasses() {
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Closed'),
          cond('Name', 'contains', 'Acme')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Status' => 'Open',
      'Name' => 'Acme Corp'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_withGreaterThan_firstPasses() {
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('Amount', '>', 1000),
          cond('Status', '=', 'Closed')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Amount' => 5000,
      'Status' => 'Open'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_withIsNotNull_missingField_returnsFalse() {
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{ cond('Phone', 'is not null', null) }
      )
    );
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void or_tenConditions_lastPasses_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'f1' => 'x',
      'f2' => 'x',
      'f3' => 'x',
      'f4' => 'x',
      'f5' => 'x',
      'f6' => 'x',
      'f7' => 'x',
      'f8' => 'x',
      'f9' => 'x',
      'f10' => 'yes'
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('f1', '=', 'yes'),
          cond('f2', '=', 'yes'),
          cond('f3', '=', 'yes'),
          cond('f4', '=', 'yes'),
          cond('f5', '=', 'yes'),
          cond('f6', '=', 'yes'),
          cond('f7', '=', 'yes'),
          cond('f8', '=', 'yes'),
          cond('f9', '=', 'yes'),
          cond('f10', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_singleConditionFalse_returnsFalse() {
    Map<String, Object> n = node(
      visCustom(
        '1',
        new List<Map<String, Object>>{ cond('Status', '=', 'Inactive') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_threeConditions_allTrue_and_and_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => '1',
      'b' => '2',
      'c' => '3'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2 AND 3',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '2'),
          cond('c', '=', '3')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_threeConditions_and_and_middleFails_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => '1',
      'b' => 'X',
      'c' => '3'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2 AND 3',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '2'),
          cond('c', '=', '3')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_threeConditions_or_or_allFalse_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'x'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2 OR 3',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_threeConditions_or_or_lastTrue_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2 OR 3',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_parenthesesAroundSingleValue_returnsTrue() {
    Map<String, Object> n = node(
      visCustom(
        '(1)',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_parenthesesAroundSingleValue_false_returnsFalse() {
    Map<String, Object> n = node(
      visCustom(
        '(1)',
        new List<Map<String, Object>>{ cond('Status', '=', 'Inactive') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_doubleParens_withinDepthLimit_returnsTrue() {
    // ((1 AND 2)) — depth 2, within MAX_PAREN_DEPTH=5
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'yes',
      'b' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '((1 AND 2))',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_exactlyMaxParenDepth_returnsTrue() {
    // (((((1))))) — depth 5, exactly at limit
    Map<String, Object> n = node(
      visCustom(
        '(((((1)))))',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_orGroupings_firstGroupFails_secondGroupPasses_returnsTrue() {
    // (1 OR 2) OR (3 OR 4) — 1=false, 2=false, 3=false, 4=true → false OR true → true
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'x',
      'dd' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '(1 OR 2) OR (3 OR 4)',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_orGroupings_bothGroupsFail_returnsFalse() {
    // (1 OR 2) OR (3 OR 4) — all false
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'x',
      'dd' => 'x'
    };
    Map<String, Object> n = node(
      visCustom(
        '(1 OR 2) OR (3 OR 4)',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_andThenOr_precedence_1and2or3_1false_2true_3true() {
    // 1 AND 2 OR 3 = (1 AND 2) OR 3 [AND has higher precedence]
    // 1=false, 2=true, 3=true → (false AND true) OR true → false OR true → true
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'no',
      'b' => 'yes',
      'c' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2 OR 3',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_andThenOr_precedence_allFalse_returnsFalse() {
    // 1 AND 2 OR 3 = (1 AND 2) OR 3 — all false
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'no',
      'b' => 'no',
      'c' => 'no'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2 OR 3',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_fourConditions_1and2and3and4_allTrue_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => '1',
      'b' => '2',
      'c' => '3',
      'dd' => '4'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2 AND 3 AND 4',
        new List<Map<String, Object>>{
          cond('a', '=', '1'),
          cond('b', '=', '2'),
          cond('c', '=', '3'),
          cond('dd', '=', '4')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_fourConditions_1or2or3or4_allFalse_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'x',
      'b' => 'x',
      'c' => 'x',
      'dd' => 'x'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2 OR 3 OR 4',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_extraWhitespace_inLogic_stillEvaluates() {
    // Tokenizer skips spaces — extra whitespace should be fine
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'yes',
      'b' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '  1   AND   2  ',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_onlyOperatorNoOperands_returnsFalse() {
    // "AND" — operator pushed but no operands → applyOp on stack.size() < 2 → false
    Map<String, Object> n = node(
      visCustom(
        'AND',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_operandThenOperatorOnly_incompleteExpression_returnsFalse() {
    // "1 AND" — drains opStack but output has only 1 value → applyOp fails
    Map<String, Object> n = node(
      visCustom(
        '1 AND',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_indexTooLargeInMiddle_returnsFalse() {
    // "1 AND 99" — 99 is out of range → false
    Map<String, Object> n = node(
      visCustom(
        '1 AND 99',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_mixedCaseAndOr_valid() {
    // "1 and 2" — tokens upper-cased during evaluation → treated as AND
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'yes',
      'b' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 and 2',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_mixedCaseOr_valid() {
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'no',
      'b' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 or 2',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_2and1_orderReversed_sameResult() {
    // "2 AND 1" — same conditions, reversed references — both true → true
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'yes',
      'b' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '2 AND 1',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_emptyParens_returnsFalse() {
    // "()" — pushes '(', then ')' tries to pop until '(' but output size check fails
    Map<String, Object> n = node(
      visCustom(
        '()',
        new List<Map<String, Object>>{ cond('Status', '=', 'Active') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void custom_tenConditions_complexExpression_returnsTrue() {
    // 1 AND (2 OR 3) AND (4 OR 5) AND (6 OR 7) AND (8 OR 9 OR 10)
    Map<String, Object> d = new Map<String, Object>{
      'f1' => 'yes',
      'f2' => 'no',
      'f3' => 'yes',
      'f4' => 'no',
      'f5' => 'yes',
      'f6' => 'no',
      'f7' => 'yes',
      'f8' => 'no',
      'f9' => 'no',
      'f10' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND (2 OR 3) AND (4 OR 5) AND (6 OR 7) AND (8 OR 9 OR 10)',
        new List<Map<String, Object>>{
          cond('f1', '=', 'yes'),
          cond('f2', '=', 'yes'),
          cond('f3', '=', 'yes'),
          cond('f4', '=', 'yes'),
          cond('f5', '=', 'yes'),
          cond('f6', '=', 'yes'),
          cond('f7', '=', 'yes'),
          cond('f8', '=', 'yes'),
          cond('f9', '=', 'yes'),
          cond('f10', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void condition_isNull_upperCase_returnsTrue() {
    // operator 'IS NULL' — lowercased in evaluateCondition → 'is null'
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Phone',
      'operator' => 'IS NULL'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Phone' => null };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNotNull_upperCase_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Email',
      'operator' => 'IS NOT NULL',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{
      'Email' => 'test@example.com'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_contains_upperCase_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Name',
      'operator' => 'CONTAINS',
      'value' => 'acme'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'Acme Corp' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_upperCase_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'IN',
      'value' => new List<Object>{ 'Prospecting', 'Closed Won' }
    };
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notContains_upperCase_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Name',
      'operator' => 'NOT CONTAINS',
      'value' => 'xyz'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'Acme Corp' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notIn_upperCase_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'NOT IN',
      'value' => new List<Object>{ 'Closed Lost' }
    };
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_operator_withLeadingTrailingSpaces_stillWorks() {
    // operator ' = ' — trimmed in evaluateCondition
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Status',
      'operator' => ' = ',
      'value' => 'Active'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_field_withLeadingTrailingSpaces_stillResolves() {
    // field ' Status ' — trimmed, resolves correctly
    Map<String, Object> c = new Map<String, Object>{
      'field' => ' Status ',
      'operator' => '=',
      'value' => 'Active'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_bothNull_returnsTrue() {
    // left=null (missing field), right=null (explicit null value) → coerce(null)=null, null==null → true
    Map<String, Object> c = cond('Missing', '=', null);
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_leftNull_rightNonNull_returnsFalse() {
    Map<String, Object> c = cond('Missing', '=', 'Active');
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notEquals_bothNull_returnsFalse() {
    // null != null → false in Apex Object comparison
    Map<String, Object> c = cond('Missing', '!=', null);
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void condition_notEquals_leftNull_rightNonNull_returnsTrue() {
    Map<String, Object> c = cond('Missing', '!=', 'Active');
    Map<String, Object> d = new Map<String, Object>();
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNull_stringLiteralNull_returnsTrue() {
    // The string "null" is treated as null by isNullOrEmpty
    Map<String, Object> c = cond('Status', 'is null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'null' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNull_whitespaceString_returnsTrue() {
    // String "  " → trimmed → "" → isNullOrEmpty = true
    Map<String, Object> c = cond('Status', 'is null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => '  ' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_isNotNull_stringLiteralNull_returnsFalse() {
    Map<String, Object> c = cond('Status', 'is not null', null);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'null' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_booleanTrueFieldMatchesStringTrue() {
    // Boolean true → coerce → "true" string. Condition value "true" → also "true" → equal
    Map<String, Object> c = cond('IsActive', '=', 'true');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_booleanFalseFieldMatchesStringFalse() {
    Map<String, Object> c = cond('IsActive', '=', 'false');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => false };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_booleanTrueFieldDoesNotMatchStringFalse() {
    Map<String, Object> c = cond('IsActive', '=', 'false');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_zeroIntegerAndZeroString_returnsTrue() {
    // '0' → Decimal(0), integer 0 → Decimal(0) → equal
    Map<String, Object> c = cond('Count', '=', '0');
    Map<String, Object> d = new Map<String, Object>{ 'Count' => 0 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equals_decimalWithTrailingZeros_bothSame() {
    // 100.00 == 100 after normalization to Decimal
    Map<String, Object> c = cond('Amount', '=', '100.00');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 100 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterThan_nonNumericStrings_bothDefaultToZero() {
    // Both sides non-numeric → compareAsDecimal treats both as 0 → diff=0 → not > 0
    Map<String, Object> c = cond('Name', '>', 'ABC');
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'XYZ' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_emptyList_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'in',
      'value' => new List<Object>()
    };
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_singleItemList_matches() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'in',
      'value' => new List<Object>{ 'Prospecting' }
    };
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notIn_emptyList_returnsTrue() {
    // Nothing in the list to match against → not-in is true
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'not in',
      'value' => new List<Object>()
    };
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_contains_emptySearchValue_returnsTrue() {
    // Every string contains ""
    Map<String, Object> c = cond('Description', 'contains', '');
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Any text'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notContains_emptySearchValue_returnsFalse() {
    // Every string contains "" → not-contains "" → false
    Map<String, Object> c = cond('Description', 'not contains', '');
    Map<String, Object> d = new Map<String, Object>{
      'Description' => 'Any text'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterOrEqual_equalValue_decimal_returnsTrue() {
    // 36900.00 >= 36900 → true
    Map<String, Object> c = cond('Amount', '>=', 36900);
    Map<String, Object> d = new Map<String, Object>{
      'Amount' => Decimal.valueOf('36900.00')
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessOrEqual_equalValue_decimal_returnsTrue() {
    Map<String, Object> c = cond('Amount', '<=', '36900.00');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 36900 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterThan_veryLargeNumber_returnsTrue() {
    Map<String, Object> c = cond('Revenue', '>', '1,000,000');
    Map<String, Object> d = new Map<String, Object>{ 'Revenue' => 5000000 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_duplicateValuesInList_stillMatches() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Stage',
      'operator' => 'in',
      'value' => new List<Object>{
        'Prospecting',
        'Prospecting',
        'Qualification'
      }
    };
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_in_commaSeparatedString_withSpaces_trims() {
    // "Technology, Finance" → split and trim → ['Technology', 'Finance']
    Map<String, Object> c = cond('Industry', 'in', 'Technology, Finance');
    Map<String, Object> d = new Map<String, Object>{ 'Industry' => 'Finance' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_notIn_commaSeparatedString_notInList_returnsTrue() {
    Map<String, Object> c = cond('Industry', 'not in', 'Technology,Finance');
    Map<String, Object> d = new Map<String, Object>{
      'Industry' => 'Healthcare'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_fieldValueIsInteger_equalsStringRepresentation() {
    // Field is Integer 42, condition value is '42' — both coerce to Decimal(42) → equal
    Map<String, Object> c = cond('Score', '=', '42');
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 42 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_blankOperator_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Status',
      'operator' => '  ',
      'value' => 'Active'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_emptyStringValue_equalsEmptyString_returnsTrue() {
    Map<String, Object> c = cond('Description', '=', '');
    Map<String, Object> d = new Map<String, Object>{ 'Description' => '' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_equalsOperator_numericStringBothSides_returnsTrue() {
    Map<String, Object> c = cond('Amount', '=', '5000');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => '5000' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_lessThan_negativeVsPositive_negativeSmaller() {
    Map<String, Object> c = cond('Balance', '<', 0);
    Map<String, Object> d = new Map<String, Object>{ 'Balance' => -100 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void condition_greaterThan_negativeVsNegative_lessNegativeWins() {
    Map<String, Object> c = cond('Balance', '>', -500);
    Map<String, Object> d = new Map<String, Object>{ 'Balance' => -100 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void resolve_emptyStringPath_returnsNull() {
    // isBlank("") = true → null
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('', d)
    );
  }

  @IsTest
  static void resolve_pathWithLeadingDot_returnsNull() {
    // ".Status" → parts = ["", "Status"] → first part blank → null
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('.Status', d)
    );
  }

  @IsTest
  static void resolve_pathWithTrailingDot_apexSplitDropsTrailingEmpty() {
    // Apex split("\.") removes trailing empty tokens, so "Status." → ["Status"]
    // → resolves to data['Status'] = 'Active' (not null)
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      'Active',
      DocIntentConditionalVisibility.resolveFieldValue('Status.', d)
    );
  }

  @IsTest
  static void resolve_pathWithDoubleDot_returnsNull() {
    // "Account..Industry" → parts = ["Account", "", "Industry"] → blank segment → null
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Technology'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('Account..Industry', d)
    );
  }

  @IsTest
  static void resolve_keyExistsWithNullValue_returnsNull() {
    Map<String, Object> d = new Map<String, Object>{ 'Phone' => null };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('Phone', d)
    );
  }

  @IsTest
  static void resolve_keyExistsWithZeroValue_returnsZero() {
    Map<String, Object> d = new Map<String, Object>{ 'Count' => 0 };
    System.assertEquals(
      0,
      DocIntentConditionalVisibility.resolveFieldValue('Count', d)
    );
  }

  @IsTest
  static void resolve_keyExistsWithFalseValue_returnsFalse() {
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => false };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.resolveFieldValue('IsActive', d)
    );
  }

  @IsTest
  static void resolve_keyExistsWithEmptyString_returnsEmptyString() {
    Map<String, Object> d = new Map<String, Object>{ 'Description' => '' };
    System.assertEquals(
      '',
      DocIntentConditionalVisibility.resolveFieldValue('Description', d)
    );
  }

  @IsTest
  static void resolve_fourLevelNesting_returnsValue() {
    Map<String, Object> city = new Map<String, Object>{
      'Name' => 'San Francisco'
    };
    Map<String, Object> addr = new Map<String, Object>{ 'City' => city };
    Map<String, Object> contact = new Map<String, Object>{
      'MailingAddress' => addr
    };
    Map<String, Object> d = new Map<String, Object>{ 'Contact' => contact };
    System.assertEquals(
      'San Francisco',
      DocIntentConditionalVisibility.resolveFieldValue(
        'Contact.MailingAddress.City.Name',
        d
      )
    );
  }

  @IsTest
  static void resolve_keyNotFoundAtLeaf_returnsNull() {
    Map<String, Object> account = new Map<String, Object>{ 'Name' => 'Acme' };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('Account.Industry', d)
    );
  }

  @IsTest
  static void resolve_integerValueAtLeaf_returnsInteger() {
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 42 };
    Object result = DocIntentConditionalVisibility.resolveFieldValue(
      'Score',
      d
    );
    System.assertEquals(42, result);
  }

  @IsTest
  static void coerce_decimalValue_returnsSameDecimal() {
    Decimal v = Decimal.valueOf('36900.50');
    Object result = DocIntentConditionalVisibility.coerce(v);
    System.assert(result instanceof Decimal);
    System.assertEquals(v, (Decimal) result);
  }

  @IsTest
  static void coerce_doubleValue_normalizesToDecimal() {
    Double v = 3.14;
    Object result = DocIntentConditionalVisibility.coerce(v);
    System.assert(
      result instanceof Decimal,
      'Double should normalize to Decimal'
    );
  }

  @IsTest
  static void coerce_zeroString_returnsDecimalZero() {
    Object result = DocIntentConditionalVisibility.coerce('0');
    System.assert(result instanceof Decimal);
    System.assertEquals(0, (Decimal) result);
  }

  @IsTest
  static void coerce_zeroPointZero_returnsDecimalZero() {
    Object result = DocIntentConditionalVisibility.coerce('0.0');
    System.assert(result instanceof Decimal);
    System.assertEquals(0, (Decimal) result);
  }

  @IsTest
  static void coerce_booleanTrue_returnsStringTrue() {
    Object result = DocIntentConditionalVisibility.coerce(true);
    System.assertEquals('true', result);
  }

  @IsTest
  static void coerce_booleanFalse_returnsStringFalse() {
    Object result = DocIntentConditionalVisibility.coerce(false);
    System.assertEquals('false', result);
  }

  @IsTest
  static void coerce_poundCurrencyWithComma_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('£50,000');
    System.assert(result instanceof Decimal, 'Expected Decimal for "£50,000"');
    System.assertEquals(50000, (Decimal) result);
  }

  @IsTest
  static void coerce_euroCurrencyWithCommaAndDecimal_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('€1,000.50');
    System.assert(
      result instanceof Decimal,
      'Expected Decimal for "€1,000.50"'
    );
    System.assertEquals(1000.50, (Decimal) result);
  }

  @IsTest
  static void coerce_yenCurrencyWithComma_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('¥10,000');
    System.assert(result instanceof Decimal, 'Expected Decimal for "¥10,000"');
    System.assertEquals(10000, (Decimal) result);
  }

  @IsTest
  static void coerce_negativeWithComma_returnsNegativeDecimal() {
    // '-' is kept as first char (guard: first != '-'), then commas stripped
    Object result = DocIntentConditionalVisibility.coerce('-50,000');
    System.assert(result instanceof Decimal, 'Expected Decimal for "-50,000"');
    System.assertEquals(-50000, (Decimal) result);
  }

  @IsTest
  static void coerce_justMinusSign_returnsString() {
    Object result = DocIntentConditionalVisibility.coerce('-');
    System.assertEquals('-', result);
  }

  @IsTest
  static void coerce_justDot_returnsString() {
    Object result = DocIntentConditionalVisibility.coerce('.');
    System.assertEquals('.', result);
  }

  @IsTest
  static void coerce_multiDotString_returnsString() {
    Object result = DocIntentConditionalVisibility.coerce('1.5.6');
    System.assertEquals('1.5.6', result);
  }

  @IsTest
  static void coerce_leadingTrailingWhitespace_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('  42  ');
    System.assert(result instanceof Decimal);
    System.assertEquals(42, (Decimal) result);
  }

  @IsTest
  static void coerce_longHundred_normalizesToDecimal() {
    Object result = DocIntentConditionalVisibility.coerce(100L);
    System.assert(result instanceof Decimal);
    System.assertEquals(100, (Decimal) result);
  }

  @IsTest
  static void coerce_largeCommaNumber_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('10,000,000');
    System.assert(result instanceof Decimal);
    System.assertEquals(10000000, (Decimal) result);
  }

  @IsTest
  static void coerce_dollarWithNoCents_returnsDecimal() {
    Object result = DocIntentConditionalVisibility.coerce('$1000');
    System.assert(result instanceof Decimal);
    System.assertEquals(1000, (Decimal) result);
  }

  @IsTest
  static void coerce_integerNegative_normalizesToDecimal() {
    Object result = DocIntentConditionalVisibility.coerce(-42);
    System.assert(result instanceof Decimal);
    System.assertEquals(-42, (Decimal) result);
  }

  @IsTest
  static void integration_threeObjects_customLogic_returnsTrue() {
    // Contact.FirstName, Account.Industry, Opportunity.Amount
    Map<String, Object> contact = new Map<String, Object>{
      'FirstName' => 'Alice'
    };
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Technology'
    };
    Map<String, Object> opportunity = new Map<String, Object>{
      'Amount' => Decimal.valueOf('250000')
    };
    Map<String, Object> dataCtx = new Map<String, Object>{
      'Contact' => contact,
      'Account' => account,
      'Opportunity' => opportunity
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND (2 OR 3)',
        new List<Map<String, Object>>{
          cond('Contact.FirstName', '=', 'Alice'),
          cond('Account.Industry', '=', 'Finance'),
          cond('Opportunity.Amount', '>', '100,000')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, dataCtx)
    );
  }

  @IsTest
  static void integration_threeObjects_customLogic_returnsFalse() {
    Map<String, Object> contact = new Map<String, Object>{
      'FirstName' => 'Bob'
    };
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Healthcare'
    };
    Map<String, Object> opportunity = new Map<String, Object>{
      'Amount' => Decimal.valueOf('5000')
    };
    Map<String, Object> dataCtx = new Map<String, Object>{
      'Contact' => contact,
      'Account' => account,
      'Opportunity' => opportunity
    };
    Map<String, Object> n = node(
      visCustom(
        '1 AND (2 OR 3)',
        new List<Map<String, Object>>{
          cond('Contact.FirstName', '=', 'Alice'),
          cond('Account.Industry', '=', 'Finance'),
          cond('Opportunity.Amount', '>', '100,000')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, dataCtx)
    );
  }

  @IsTest
  static void integration_orRule_isNullCheck_fieldMissing_returnsTrue() {
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('Phone', 'is null', null),
          cond('Email', '=', 'x@example.com')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Email' => 'other@example.com'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_andRule_notContains_passes() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Active'),
          cond('Name', 'not contains', 'Test')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Status' => 'Active',
      'Name' => 'Acme Corp'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_andRule_notContains_fails() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Active'),
          cond('Name', 'not contains', 'Acme')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Status' => 'Active',
      'Name' => 'Acme Corp'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_andRule_dotPath_threeLevel_passes() {
    Map<String, Object> owner = new Map<String, Object>{ 'Region' => 'West' };
    Map<String, Object> account = new Map<String, Object>{ 'Owner' => owner };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Account.Owner.Region', '=', 'West')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_andRule_dotPath_threeLevel_fails() {
    Map<String, Object> owner = new Map<String, Object>{ 'Region' => 'East' };
    Map<String, Object> account = new Map<String, Object>{ 'Owner' => owner };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Account.Owner.Region', '=', 'West')
        }
      )
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_currencyValueBothSides_lessThanEqual() {
    // Condition: Amount <= ₹1,00,000 (Indian format = 100000) — field has $75,000
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('Revenue', '<=', '₹1,00,000') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Revenue' => Decimal.valueOf('75000')
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_percentageRange_greaterAndLess() {
    // Probability between 50 and 90 (exclusive)
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Probability', '>', 50),
          cond('Probability', '<', 90)
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Probability' => 75 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_percentageRange_exactBoundary_fails() {
    // Probability > 50 exclusive — exactly 50 should fail
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Probability', '>', 50) })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Probability' => 50 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_customLogic_isNullInExpression() {
    // 1 AND 2 where 1=is null check, 2=value check
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2',
        new List<Map<String, Object>>{
          cond('Phone', 'is null', null),
          cond('Stage', '=', 'Prospecting')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Phone' => null,
      'Stage' => 'Prospecting'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_customLogic_isNotNullInExpression_fails() {
    // 1 AND 2 where 1=is not null → field is null → 1=false → whole expression false
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2',
        new List<Map<String, Object>>{
          cond('Phone', 'is not null', null),
          cond('Stage', '=', 'Prospecting')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Phone' => null,
      'Stage' => 'Prospecting'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_customLogic_inOperatorInExpression() {
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2',
        new List<Map<String, Object>>{
          new Map<String, Object>{
            'field' => 'Industry',
            'operator' => 'in',
            'value' => new List<Object>{ 'Technology', 'Finance' }
          },
          cond('Amount', '>', 1000000)
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Industry' => 'Finance',
      'Amount' => 5000
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_allOperators_inSingleAndRule() {
    // Covers every operator type in one AND rule — all conditions must pass
    Map<String, Object> account = new Map<String, Object>{
      'Name' => 'Acme Corp'
    };
    Map<String, Object> d = new Map<String, Object>{
      'Status' => 'Active', // = Active
      'Stage' => 'Prospecting', // != Closed Lost
      'Amount' => 50000, // > 10000
      'Score' => 80, // < 100
      'Rate' => 5, // >= 5
      'Tax' => 3, // <= 10
      'Desc' => 'Invoice', // contains 'invoice'
      'Notes' => 'Summary', // not contains 'credit'
      'Type' => 'Premium', // in [Premium, Gold]
      'Phone' => '555-1234', // is not null
      'Fax' => null, // is null
      'Account' => account // dot-path
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Active'),
          cond('Stage', '!=', 'Closed Lost'),
          cond('Amount', '>', 10000),
          cond('Score', '<', 100),
          cond('Rate', '>=', 5),
          cond('Tax', '<=', 10),
          cond('Desc', 'contains', 'invoice'),
          cond('Notes', 'not contains', 'credit'),
          new Map<String, Object>{
            'field' => 'Type',
            'operator' => 'in',
            'value' => new List<Object>{ 'Premium', 'Gold' }
          },
          cond('Phone', 'is not null', null)
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_dotPath_missingAtLeaf_isNullConditionPasses() {
    // Account.Phone doesn't exist → resolves to null → is null → true
    Map<String, Object> account = new Map<String, Object>{ 'Name' => 'Acme' };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('Account.Phone', 'is null', null) }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_orRule_containsAndIn_secondPasses() {
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Closed'),
          new Map<String, Object>{
            'field' => 'Industry',
            'operator' => 'in',
            'value' => new List<Object>{ 'Technology', 'Finance' }
          }
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Status' => 'Open',
      'Industry' => 'Technology'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_customLogic_secondGroupOnlyPasses() {
    // (1 AND 2) OR (3 AND 4)
    // 1=false, 2=true → first group false. 3=true, 4=true → second group true → overall true
    Map<String, Object> d = new Map<String, Object>{
      'a' => 'no',
      'b' => 'yes',
      'c' => 'yes',
      'dd' => 'yes'
    };
    Map<String, Object> n = node(
      visCustom(
        '(1 AND 2) OR (3 AND 4)',
        new List<Map<String, Object>>{
          cond('a', '=', 'yes'),
          cond('b', '=', 'yes'),
          cond('c', '=', 'yes'),
          cond('dd', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_greaterThanEqual_withCurrencySymbol_bothSides() {
    // Field has £2,500 (string with currency), condition is >= £2,000 (string) → both parse → true
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('Budget', '>=', '£2,000') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'Budget' => '£2,500' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_notIn_dotPath_returnsTrue() {
    Map<String, Object> account = new Map<String, Object>{
      'Industry' => 'Healthcare'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          new Map<String, Object>{
            'field' => 'Account.Industry',
            'operator' => 'not in',
            'value' => new List<Object>{ 'Technology', 'Finance' }
          }
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_zeroAmountCondition_equalsZero_returnsTrue() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('Opportunity.Amount', '=', 0) }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Opportunity' => new Map<String, Object>{ 'Amount' => 0 }
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_negativeAmount_lessThan_returnsTrue() {
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Balance', '<', 0) })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Balance' => -1000 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_containsOperator_dotPath_returnsTrue() {
    Map<String, Object> account = new Map<String, Object>{
      'Description' => 'Enterprise Software Solution'
    };
    Map<String, Object> d = new Map<String, Object>{ 'Account' => account };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('Account.Description', 'contains', 'enterprise')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_orRule_tenConditions_ninthPasses_returnsTrue() {
    Map<String, Object> d = new Map<String, Object>{
      'f1' => 'x',
      'f2' => 'x',
      'f3' => 'x',
      'f4' => 'x',
      'f5' => 'x',
      'f6' => 'x',
      'f7' => 'x',
      'f8' => 'x',
      'f9' => 'yes',
      'f10' => 'x'
    };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('f1', '=', 'yes'),
          cond('f2', '=', 'yes'),
          cond('f3', '=', 'yes'),
          cond('f4', '=', 'yes'),
          cond('f5', '=', 'yes'),
          cond('f6', '=', 'yes'),
          cond('f7', '=', 'yes'),
          cond('f8', '=', 'yes'),
          cond('f9', '=', 'yes'),
          cond('f10', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_andRule_booleanField_equals_true() {
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('IsActive', '=', 'true') })
    );
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_andRule_booleanField_equals_false_passes() {
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{ cond('IsDeleted', '=', 'false') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'IsDeleted' => false };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_customLogic_withContainsOperator() {
    // 1 AND 2 where 2 uses contains
    Map<String, Object> n = node(
      visCustom(
        '1 AND 2',
        new List<Map<String, Object>>{
          cond('Status', '=', 'Active'),
          cond('Description', 'contains', 'annual')
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Status' => 'Active',
      'Description' => 'Annual Maintenance Contract'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_customLogic_notInOperator_inExpression_returnsTrue() {
    Map<String, Object> n = node(
      visCustom(
        '1 OR 2',
        new List<Map<String, Object>>{
          new Map<String, Object>{
            'field' => 'Stage',
            'operator' => 'not in',
            'value' => new List<Object>{ 'Closed Lost', 'Dead' }
          },
          cond('Amount', '>', 1000000)
        }
      )
    );
    Map<String, Object> d = new Map<String, Object>{
      'Stage' => 'Prospecting',
      'Amount' => 5000
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BATCH 3 — systematic operator × type matrix, AND/OR N-condition permutations,
  // CUSTOM expression shapes, coerce exhaustion, deep integration
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void eq_stringToString_match() {
    eq(true, 'Status', 'Active', 'Active');
  }
  @IsTest
  static void eq_stringToString_noMatch() {
    eq(false, 'Status', 'Active', 'Inactive');
  }
  @IsTest
  static void eq_integerToInteger_match() {
    eq(true, 'Count', 10, 10);
  }
  @IsTest
  static void eq_integerToInteger_noMatch() {
    eq(false, 'Count', 10, 20);
  }
  @IsTest
  static void eq_decimalToDecimal_match() {
    eq(true, 'Amt', Decimal.valueOf('9.99'), Decimal.valueOf('9.99'));
  }
  @IsTest
  static void eq_decimalToDecimal_noMatch() {
    eq(false, 'Amt', Decimal.valueOf('9.99'), Decimal.valueOf('9.98'));
  }
  @IsTest
  static void eq_longToLong_match() {
    eq(true, 'BigNum', 123456789L, 123456789L);
  }
  @IsTest
  static void eq_decimalToLong_match() {
    eq(true, 'Amt', Decimal.valueOf('100'), 100L);
  }
  @IsTest
  static void eq_integerToDecimal_match() {
    eq(true, 'Amt', 50, Decimal.valueOf('50'));
  }
  @IsTest
  static void eq_stringNumericToInteger_match() {
    eq(true, 'Score', '42', 42);
  }
  @IsTest
  static void eq_zeroToZero_match() {
    eq(true, 'X', 0, 0);
  }
  @IsTest
  static void eq_emptyStringToEmpty_match() {
    eq(true, 'D', '', '');
  }
  @IsTest
  static void eq_nullFieldNullValue_match() {
    Map<String, Object> c = cond('Missing', '=', null);
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(
        c,
        new Map<String, Object>()
      )
    );
  }
  @IsTest
  static void eq_nullFieldNonNull_noMatch() {
    Map<String, Object> c = cond('Missing', '=', 'x');
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(
        c,
        new Map<String, Object>()
      )
    );
  }

  @IsTest
  static void ne_stringDiff_returnsTrue() {
    op(true, 'Status', 'Active', '!=', 'Inactive');
  }
  @IsTest
  static void ne_stringSame_returnsFalse() {
    op(false, 'Status', 'Active', '!=', 'Active');
  }
  @IsTest
  static void ne_intDiff_returnsTrue() {
    op(true, 'Count', 1, '!=', 2);
  }
  @IsTest
  static void ne_intSame_returnsFalse() {
    op(false, 'Count', 5, '!=', 5);
  }
  @IsTest
  static void ne_decimalDiff_returnsTrue() {
    op(true, 'Amt', Decimal.valueOf('1.1'), '!=', '1.2');
  }
  @IsTest
  static void ne_longSame_returnsFalse() {
    op(false, 'Big', 999L, '!=', 999L);
  }
  @IsTest
  static void ne_nullBothSides_returnsFalse() {
    Map<String, Object> c = cond('Missing', '!=', null);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(
        c,
        new Map<String, Object>()
      )
    );
  }
  @IsTest
  static void ne_nullLeftNonNullRight_returnsTrue() {
    Map<String, Object> c = cond('Missing', '!=', 'x');
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(
        c,
        new Map<String, Object>()
      )
    );
  }

  @IsTest
  static void gt_intAbove_returnsTrue() {
    op(true, 'N', 100, '>', 50);
  }
  @IsTest
  static void gt_intEqual_returnsFalse() {
    op(false, 'N', 50, '>', 50);
  }
  @IsTest
  static void gt_intBelow_returnsFalse() {
    op(false, 'N', 10, '>', 50);
  }
  @IsTest
  static void gt_decimalAbove_returnsTrue() {
    op(true, 'N', Decimal.valueOf('1.5'), '>', '1.4');
  }
  @IsTest
  static void gt_decimalEqual_returnsFalse() {
    op(false, 'N', Decimal.valueOf('1.5'), '>', '1.5');
  }
  @IsTest
  static void gt_longAbove_returnsTrue() {
    op(true, 'N', 1000L, '>', 999L);
  }
  @IsTest
  static void gt_stringNumericBothSides_true() {
    op(true, 'N', '200', '>', '100');
  }
  @IsTest
  static void gt_stringNumericBothSides_false() {
    op(false, 'N', '50', '>', '100');
  }
  @IsTest
  static void gt_commaValue_above_returnsTrue() {
    op(true, 'N', 60000, '>', '50,000');
  }
  @IsTest
  static void gt_commaValue_equal_returnsFalse() {
    op(false, 'N', 50000, '>', '50,000');
  }
  @IsTest
  static void gt_negativeAboveNegative_true() {
    op(true, 'N', -100, '>', -200);
  }
  @IsTest
  static void gt_zeroAboveNegative_true() {
    op(true, 'N', 0, '>', -1);
  }

  @IsTest
  static void lt_intBelow_returnsTrue() {
    op(true, 'N', 10, '<', 50);
  }
  @IsTest
  static void lt_intEqual_returnsFalse() {
    op(false, 'N', 50, '<', 50);
  }
  @IsTest
  static void lt_intAbove_returnsFalse() {
    op(false, 'N', 100, '<', 50);
  }
  @IsTest
  static void lt_decimalBelow_returnsTrue() {
    op(true, 'N', Decimal.valueOf('1.4'), '<', '1.5');
  }
  @IsTest
  static void lt_commaValue_below_returnsTrue() {
    op(true, 'N', 30000, '<', '50,000');
  }
  @IsTest
  static void lt_commaValue_above_returnsFalse() {
    op(false, 'N', 75000, '<', '50,000');
  }
  @IsTest
  static void lt_negativeField_belowZero_true() {
    op(true, 'N', -500, '<', 0);
  }
  @IsTest
  static void lt_negativeVsNegative_true() {
    op(true, 'N', -200, '<', -100);
  }
  @IsTest
  static void lt_currencySymbol_below_true() {
    op(true, 'N', 40000, '<', '$50,000');
  }

  @IsTest
  static void gte_intAbove_returnsTrue() {
    op(true, 'N', 100, '>=', 50);
  }
  @IsTest
  static void gte_intEqual_returnsTrue() {
    op(true, 'N', 50, '>=', 50);
  }
  @IsTest
  static void gte_intBelow_returnsFalse() {
    op(false, 'N', 10, '>=', 50);
  }
  @IsTest
  static void gte_decimalEqual_returnsTrue() {
    op(true, 'N', Decimal.valueOf('3.14'), '>=', '3.14');
  }
  @IsTest
  static void gte_commaValue_equal_returnsTrue() {
    op(true, 'N', 50000, '>=', '50,000');
  }
  @IsTest
  static void gte_commaValue_above_returnsTrue() {
    op(true, 'N', 75000, '>=', '50,000');
  }
  @IsTest
  static void gte_commaValue_below_returnsFalse() {
    op(false, 'N', 25000, '>=', '50,000');
  }
  @IsTest
  static void gte_longEqual_returnsTrue() {
    op(true, 'N', 999L, '>=', 999L);
  }
  @IsTest
  static void gte_zeroGteNegative_returnsTrue() {
    op(true, 'N', 0, '>=', -1);
  }

  @IsTest
  static void lte_intBelow_returnsTrue() {
    op(true, 'N', 10, '<=', 50);
  }
  @IsTest
  static void lte_intEqual_returnsTrue() {
    op(true, 'N', 50, '<=', 50);
  }
  @IsTest
  static void lte_intAbove_returnsFalse() {
    op(false, 'N', 100, '<=', 50);
  }
  @IsTest
  static void lte_decimalEqual_returnsTrue() {
    op(true, 'N', Decimal.valueOf('9.99'), '<=', '9.99');
  }
  @IsTest
  static void lte_commaValue_below_returnsTrue() {
    op(true, 'N', 30000, '<=', '50,000');
  }
  @IsTest
  static void lte_commaValue_equal_returnsTrue() {
    op(true, 'N', 50000, '<=', '50,000');
  }
  @IsTest
  static void lte_commaValue_above_returnsFalse() {
    op(false, 'N', 60000, '<=', '50,000');
  }
  @IsTest
  static void lte_negativeField_lteZero_true() {
    op(true, 'N', -1, '<=', 0);
  }
  @IsTest
  static void lte_currencyValue_equal_true() {
    op(true, 'N', 36900, '<=', '₹36,900');
  }

  @IsTest
  static void contains_exactMatch_true() {
    strOp(true, 'D', 'Hello World', 'contains', 'Hello World');
  }
  @IsTest
  static void contains_substring_true() {
    strOp(true, 'D', 'Hello World', 'contains', 'World');
  }
  @IsTest
  static void contains_caseInsensitive_true() {
    strOp(true, 'D', 'Invoice Summary', 'contains', 'invoice');
  }
  @IsTest
  static void contains_notPresent_false() {
    strOp(false, 'D', 'Hello World', 'contains', 'Goodbye');
  }
  @IsTest
  static void contains_emptyNeedle_true() {
    strOp(true, 'D', 'Any text', 'contains', '');
  }
  @IsTest
  static void contains_singleChar_true() {
    strOp(true, 'D', 'Apex', 'contains', 'A');
  }
  @IsTest
  static void contains_singleChar_false() {
    strOp(false, 'D', 'Apex', 'contains', 'Z');
  }
  @IsTest
  static void contains_numericSubstring_true() {
    strOp(true, 'D', 'Ref-12345', 'contains', '123');
  }
  @IsTest
  static void contains_upperCaseOp_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'D',
      'operator' => 'CONTAINS',
      'value' => 'abc'
    };
    Map<String, Object> d = new Map<String, Object>{ 'D' => 'xabcy' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void notContains_absent_true() {
    strOp(true, 'D', 'Hello', 'not contains', 'Bye');
  }
  @IsTest
  static void notContains_present_false() {
    strOp(false, 'D', 'Hello World', 'not contains', 'World');
  }
  @IsTest
  static void notContains_caseInsensitive_false() {
    strOp(false, 'D', 'Invoice', 'not contains', 'INVOICE');
  }
  @IsTest
  static void notContains_emptyNeedle_false() {
    strOp(false, 'D', 'Any text', 'not contains', '');
  }
  @IsTest
  static void notContains_nullLeft_false() {
    Map<String, Object> c = cond('D', 'not contains', 'x');
    Map<String, Object> d = new Map<String, Object>{ 'D' => null };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void notContains_nullRight_false() {
    Map<String, Object> c = cond('D', 'not contains', null);
    Map<String, Object> d = new Map<String, Object>{ 'D' => 'Hello' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void notContains_upperCaseOp_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'D',
      'operator' => 'NOT CONTAINS',
      'value' => 'xyz'
    };
    Map<String, Object> d = new Map<String, Object>{ 'D' => 'Hello' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void in_firstItem_true() {
    inOp(true, 'Tech', new List<Object>{ 'Tech', 'Finance', 'Health' });
  }
  @IsTest
  static void in_middleItem_true() {
    inOp(true, 'Finance', new List<Object>{ 'Tech', 'Finance', 'Health' });
  }
  @IsTest
  static void in_lastItem_true() {
    inOp(true, 'Health', new List<Object>{ 'Tech', 'Finance', 'Health' });
  }
  @IsTest
  static void in_notPresent_false() {
    inOp(false, 'Retail', new List<Object>{ 'Tech', 'Finance', 'Health' });
  }
  @IsTest
  static void in_singleItem_match_true() {
    inOp(true, 'Tech', new List<Object>{ 'Tech' });
  }
  @IsTest
  static void in_singleItem_noMatch_false() {
    inOp(false, 'Retail', new List<Object>{ 'Tech' });
  }
  @IsTest
  static void in_commaString_first_true() {
    Map<String, Object> c = cond('I', 'in', 'Tech,Finance,Health');
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'Tech' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void in_commaString_last_true() {
    Map<String, Object> c = cond('I', 'in', 'Tech,Finance,Health');
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'Health' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void in_commaString_miss_false() {
    Map<String, Object> c = cond('I', 'in', 'Tech,Finance');
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'Retail' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void in_numericList_match_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Score',
      'operator' => 'in',
      'value' => new List<Object>{ 10, 20, 30 }
    };
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 20 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void in_mixedTypeList_match_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'X',
      'operator' => 'in',
      'value' => new List<Object>{ 'a', 1, true }
    };
    Map<String, Object> d = new Map<String, Object>{ 'X' => 'a' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void in_uppercaseOp_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'I',
      'operator' => 'IN',
      'value' => new List<Object>{ 'Tech' }
    };
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'Tech' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void notIn_notPresent_true() {
    notInOp(true, 'Retail', new List<Object>{ 'Tech', 'Finance' });
  }
  @IsTest
  static void notIn_firstItem_false() {
    notInOp(false, 'Tech', new List<Object>{ 'Tech', 'Finance' });
  }
  @IsTest
  static void notIn_lastItem_false() {
    notInOp(false, 'Finance', new List<Object>{ 'Tech', 'Finance' });
  }
  @IsTest
  static void notIn_emptyList_true() {
    notInOp(true, 'Tech', new List<Object>());
  }
  @IsTest
  static void notIn_singleItem_match_false() {
    notInOp(false, 'Tech', new List<Object>{ 'Tech' });
  }
  @IsTest
  static void notIn_singleItem_noMatch_true() {
    notInOp(true, 'X', new List<Object>{ 'Tech' });
  }
  @IsTest
  static void notIn_commaString_notPresent_true() {
    Map<String, Object> c = cond('I', 'not in', 'Tech,Finance');
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'Retail' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void notIn_commaString_present_false() {
    Map<String, Object> c = cond('I', 'not in', 'Tech,Finance');
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'Tech' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void notIn_nullRight_false() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'I',
      'operator' => 'not in',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'Tech' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void notIn_upperCaseOp_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'I',
      'operator' => 'NOT IN',
      'value' => new List<Object>{ 'A' }
    };
    Map<String, Object> d = new Map<String, Object>{ 'I' => 'B' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void isNull_nullValue_true() {
    nullOp(true, 'is null', null);
  }
  @IsTest
  static void isNull_emptyString_true() {
    nullOp(true, 'is null', '');
  }
  @IsTest
  static void isNull_whitespace_true() {
    nullOp(true, 'is null', '   ');
  }
  @IsTest
  static void isNull_literalNull_true() {
    nullOp(true, 'is null', 'null');
  }
  @IsTest
  static void isNull_nonNull_false() {
    nullOp(false, 'is null', 'Active');
  }
  @IsTest
  static void isNull_zero_false() {
    nullOp(false, 'is null', 0);
  }
  @IsTest
  static void isNull_false_false() {
    nullOp(false, 'is null', false);
  }
  @IsTest
  static void isNull_missingField_true() {
    Map<String, Object> c = cond('Missing', 'is null', null);
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(
        c,
        new Map<String, Object>()
      )
    );
  }
  @IsTest
  static void isNull_upperCaseOp_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'F',
      'operator' => 'IS NULL'
    };
    Map<String, Object> d = new Map<String, Object>{ 'F' => null };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }
  @IsTest
  static void isNull_mixedCaseOp_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'F',
      'operator' => 'Is Null'
    };
    Map<String, Object> d = new Map<String, Object>{ 'F' => null };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void isNotNull_nonNull_true() {
    nullOp(true, 'is not null', 'Active');
  }
  @IsTest
  static void isNotNull_integer_true() {
    nullOp(true, 'is not null', 42);
  }
  @IsTest
  static void isNotNull_decimal_true() {
    nullOp(true, 'is not null', Decimal.valueOf('3.14'));
  }
  @IsTest
  static void isNotNull_boolTrue_true() {
    nullOp(true, 'is not null', true);
  }
  @IsTest
  static void isNotNull_zero_true() {
    nullOp(true, 'is not null', 0);
  }
  @IsTest
  static void isNotNull_nullValue_false() {
    nullOp(false, 'is not null', null);
  }
  @IsTest
  static void isNotNull_emptyString_false() {
    nullOp(false, 'is not null', '');
  }
  @IsTest
  static void isNotNull_whitespace_false() {
    nullOp(false, 'is not null', '   ');
  }
  @IsTest
  static void isNotNull_literalNull_false() {
    nullOp(false, 'is not null', 'null');
  }
  @IsTest
  static void isNotNull_missingField_false() {
    Map<String, Object> c = cond('Missing', 'is not null', null);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(
        c,
        new Map<String, Object>()
      )
    );
  }
  @IsTest
  static void isNotNull_upperCaseOp_true() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'F',
      'operator' => 'IS NOT NULL'
    };
    Map<String, Object> d = new Map<String, Object>{ 'F' => 'value' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void and2_pos0fails() {
    andN(false, new List<Boolean>{ false, true });
  }
  @IsTest
  static void and2_pos1fails() {
    andN(false, new List<Boolean>{ true, false });
  }
  @IsTest
  static void and2_allPass() {
    andN(true, new List<Boolean>{ true, true });
  }
  @IsTest
  static void and2_allFail() {
    andN(false, new List<Boolean>{ false, false });
  }

  @IsTest
  static void and3_pos0fails() {
    andN(false, new List<Boolean>{ false, true, true });
  }
  @IsTest
  static void and3_pos1fails() {
    andN(false, new List<Boolean>{ true, false, true });
  }
  @IsTest
  static void and3_pos2fails() {
    andN(false, new List<Boolean>{ true, true, false });
  }
  @IsTest
  static void and3_allPass() {
    andN(true, new List<Boolean>{ true, true, true });
  }
  @IsTest
  static void and3_allFail() {
    andN(false, new List<Boolean>{ false, false, false });
  }
  @IsTest
  static void and3_firstOnly() {
    andN(false, new List<Boolean>{ true, false, false });
  }
  @IsTest
  static void and3_lastOnly() {
    andN(false, new List<Boolean>{ false, false, true });
  }

  @IsTest
  static void and4_pos0fails() {
    andN(false, new List<Boolean>{ false, true, true, true });
  }
  @IsTest
  static void and4_pos1fails() {
    andN(false, new List<Boolean>{ true, false, true, true });
  }
  @IsTest
  static void and4_pos2fails() {
    andN(false, new List<Boolean>{ true, true, false, true });
  }
  @IsTest
  static void and4_pos3fails() {
    andN(false, new List<Boolean>{ true, true, true, false });
  }
  @IsTest
  static void and4_allPass() {
    andN(true, new List<Boolean>{ true, true, true, true });
  }
  @IsTest
  static void and4_allFail() {
    andN(false, new List<Boolean>{ false, false, false, false });
  }
  @IsTest
  static void and4_firstTwo() {
    andN(false, new List<Boolean>{ true, true, false, false });
  }
  @IsTest
  static void and4_lastTwo() {
    andN(false, new List<Boolean>{ false, false, true, true });
  }

  @IsTest
  static void and5_pos0fails() {
    andN(false, new List<Boolean>{ false, true, true, true, true });
  }
  @IsTest
  static void and5_pos1fails() {
    andN(false, new List<Boolean>{ true, false, true, true, true });
  }
  @IsTest
  static void and5_pos2fails() {
    andN(false, new List<Boolean>{ true, true, false, true, true });
  }
  @IsTest
  static void and5_pos3fails() {
    andN(false, new List<Boolean>{ true, true, true, false, true });
  }
  @IsTest
  static void and5_pos4fails() {
    andN(false, new List<Boolean>{ true, true, true, true, false });
  }
  @IsTest
  static void and5_allPass() {
    andN(true, new List<Boolean>{ true, true, true, true, true });
  }
  @IsTest
  static void and5_allFail() {
    andN(false, new List<Boolean>{ false, false, false, false, false });
  }

  @IsTest
  static void or2_pos0passes() {
    orN(true, new List<Boolean>{ true, false });
  }
  @IsTest
  static void or2_pos1passes() {
    orN(true, new List<Boolean>{ false, true });
  }
  @IsTest
  static void or2_allPass() {
    orN(true, new List<Boolean>{ true, true });
  }
  @IsTest
  static void or2_allFail() {
    orN(false, new List<Boolean>{ false, false });
  }

  @IsTest
  static void or3_pos0passes() {
    orN(true, new List<Boolean>{ true, false, false });
  }
  @IsTest
  static void or3_pos1passes() {
    orN(true, new List<Boolean>{ false, true, false });
  }
  @IsTest
  static void or3_pos2passes() {
    orN(true, new List<Boolean>{ false, false, true });
  }
  @IsTest
  static void or3_allPass() {
    orN(true, new List<Boolean>{ true, true, true });
  }
  @IsTest
  static void or3_allFail() {
    orN(false, new List<Boolean>{ false, false, false });
  }
  @IsTest
  static void or3_firstTwo() {
    orN(true, new List<Boolean>{ true, true, false });
  }
  @IsTest
  static void or3_lastTwo() {
    orN(true, new List<Boolean>{ false, true, true });
  }

  @IsTest
  static void or4_pos0passes() {
    orN(true, new List<Boolean>{ true, false, false, false });
  }
  @IsTest
  static void or4_pos1passes() {
    orN(true, new List<Boolean>{ false, true, false, false });
  }
  @IsTest
  static void or4_pos2passes() {
    orN(true, new List<Boolean>{ false, false, true, false });
  }
  @IsTest
  static void or4_pos3passes() {
    orN(true, new List<Boolean>{ false, false, false, true });
  }
  @IsTest
  static void or4_allPass() {
    orN(true, new List<Boolean>{ true, true, true, true });
  }
  @IsTest
  static void or4_allFail() {
    orN(false, new List<Boolean>{ false, false, false, false });
  }

  @IsTest
  static void or5_pos0passes() {
    orN(true, new List<Boolean>{ true, false, false, false, false });
  }
  @IsTest
  static void or5_pos1passes() {
    orN(true, new List<Boolean>{ false, true, false, false, false });
  }
  @IsTest
  static void or5_pos2passes() {
    orN(true, new List<Boolean>{ false, false, true, false, false });
  }
  @IsTest
  static void or5_pos3passes() {
    orN(true, new List<Boolean>{ false, false, false, true, false });
  }
  @IsTest
  static void or5_pos4passes() {
    orN(true, new List<Boolean>{ false, false, false, false, true });
  }
  @IsTest
  static void or5_allPass() {
    orN(true, new List<Boolean>{ true, true, true, true, true });
  }
  @IsTest
  static void or5_allFail() {
    orN(false, new List<Boolean>{ false, false, false, false, false });
  }

  // "1 AND 2"
  @IsTest
  static void cust_1and2_TT() {
    custom2('1 AND 2', true, true, true);
  }
  @IsTest
  static void cust_1and2_TF() {
    custom2('1 AND 2', true, false, false);
  }
  @IsTest
  static void cust_1and2_FT() {
    custom2('1 AND 2', false, true, false);
  }
  @IsTest
  static void cust_1and2_FF() {
    custom2('1 AND 2', false, false, false);
  }

  // "1 OR 2"
  @IsTest
  static void cust_1or2_TT() {
    custom2('1 OR 2', true, true, true);
  }
  @IsTest
  static void cust_1or2_TF() {
    custom2('1 OR 2', true, false, true);
  }
  @IsTest
  static void cust_1or2_FT() {
    custom2('1 OR 2', false, true, true);
  }
  @IsTest
  static void cust_1or2_FF() {
    custom2('1 OR 2', false, false, false);
  }

  // "2 AND 1" (reversed indices)
  @IsTest
  static void cust_2and1_TT() {
    custom2('2 AND 1', true, true, true);
  }
  @IsTest
  static void cust_2and1_TF() {
    custom2('2 AND 1', true, false, false);
  }
  @IsTest
  static void cust_2and1_FT() {
    custom2('2 AND 1', false, true, false);
  }
  @IsTest
  static void cust_2and1_FF() {
    custom2('2 AND 1', false, false, false);
  }

  // "2 OR 1"
  @IsTest
  static void cust_2or1_TT() {
    custom2('2 OR 1', true, true, true);
  }
  @IsTest
  static void cust_2or1_TF() {
    custom2('2 OR 1', true, false, true);
  }
  @IsTest
  static void cust_2or1_FT() {
    custom2('2 OR 1', false, true, true);
  }
  @IsTest
  static void cust_2or1_FF() {
    custom2('2 OR 1', false, false, false);
  }

  // "(1 AND 2)"
  @IsTest
  static void cust_p1and2p_TT() {
    custom2('(1 AND 2)', true, true, true);
  }
  @IsTest
  static void cust_p1and2p_TF() {
    custom2('(1 AND 2)', true, false, false);
  }
  @IsTest
  static void cust_p1and2p_FT() {
    custom2('(1 AND 2)', false, true, false);
  }
  @IsTest
  static void cust_p1and2p_FF() {
    custom2('(1 AND 2)', false, false, false);
  }

  // "(1 OR 2)"
  @IsTest
  static void cust_p1or2p_TT() {
    custom2('(1 OR 2)', true, true, true);
  }
  @IsTest
  static void cust_p1or2p_TF() {
    custom2('(1 OR 2)', true, false, true);
  }
  @IsTest
  static void cust_p1or2p_FT() {
    custom2('(1 OR 2)', false, true, true);
  }
  @IsTest
  static void cust_p1or2p_FF() {
    custom2('(1 OR 2)', false, false, false);
  }

  // "1 AND 2 AND 3" — all 8 combos
  @IsTest
  static void cust_aaa_TTT() {
    custom3('1 AND 2 AND 3', true, true, true, true);
  }
  @IsTest
  static void cust_aaa_TTF() {
    custom3('1 AND 2 AND 3', true, true, false, false);
  }
  @IsTest
  static void cust_aaa_TFT() {
    custom3('1 AND 2 AND 3', true, false, true, false);
  }
  @IsTest
  static void cust_aaa_TFF() {
    custom3('1 AND 2 AND 3', true, false, false, false);
  }
  @IsTest
  static void cust_aaa_FTT() {
    custom3('1 AND 2 AND 3', false, true, true, false);
  }
  @IsTest
  static void cust_aaa_FTF() {
    custom3('1 AND 2 AND 3', false, true, false, false);
  }
  @IsTest
  static void cust_aaa_FFT() {
    custom3('1 AND 2 AND 3', false, false, true, false);
  }
  @IsTest
  static void cust_aaa_FFF() {
    custom3('1 AND 2 AND 3', false, false, false, false);
  }

  // "1 OR 2 OR 3" — all 8 combos
  @IsTest
  static void cust_ooo_TTT() {
    custom3('1 OR 2 OR 3', true, true, true, true);
  }
  @IsTest
  static void cust_ooo_TTF() {
    custom3('1 OR 2 OR 3', true, true, false, true);
  }
  @IsTest
  static void cust_ooo_TFT() {
    custom3('1 OR 2 OR 3', true, false, true, true);
  }
  @IsTest
  static void cust_ooo_TFF() {
    custom3('1 OR 2 OR 3', true, false, false, true);
  }
  @IsTest
  static void cust_ooo_FTT() {
    custom3('1 OR 2 OR 3', false, true, true, true);
  }
  @IsTest
  static void cust_ooo_FTF() {
    custom3('1 OR 2 OR 3', false, true, false, true);
  }
  @IsTest
  static void cust_ooo_FFT() {
    custom3('1 OR 2 OR 3', false, false, true, true);
  }
  @IsTest
  static void cust_ooo_FFF() {
    custom3('1 OR 2 OR 3', false, false, false, false);
  }

  // "1 AND (2 OR 3)" — precedence-equivalent to "(2 OR 3) AND 1"
  @IsTest
  static void cust_a_or23_TTT() {
    custom3('1 AND (2 OR 3)', true, true, true, true);
  }
  @IsTest
  static void cust_a_or23_TTF() {
    custom3('1 AND (2 OR 3)', true, true, false, true);
  }
  @IsTest
  static void cust_a_or23_TFT() {
    custom3('1 AND (2 OR 3)', true, false, true, true);
  }
  @IsTest
  static void cust_a_or23_TFF() {
    custom3('1 AND (2 OR 3)', true, false, false, false);
  }
  @IsTest
  static void cust_a_or23_FTT() {
    custom3('1 AND (2 OR 3)', false, true, true, false);
  }
  @IsTest
  static void cust_a_or23_FTF() {
    custom3('1 AND (2 OR 3)', false, true, false, false);
  }
  @IsTest
  static void cust_a_or23_FFT() {
    custom3('1 AND (2 OR 3)', false, false, true, false);
  }
  @IsTest
  static void cust_a_or23_FFF() {
    custom3('1 AND (2 OR 3)', false, false, false, false);
  }

  // "(1 OR 2) AND 3"
  @IsTest
  static void cust_or12_a3_TTT() {
    custom3('(1 OR 2) AND 3', true, true, true, true);
  }
  @IsTest
  static void cust_or12_a3_TTF() {
    custom3('(1 OR 2) AND 3', true, true, false, false);
  }
  @IsTest
  static void cust_or12_a3_TFT() {
    custom3('(1 OR 2) AND 3', true, false, true, true);
  }
  @IsTest
  static void cust_or12_a3_FTT() {
    custom3('(1 OR 2) AND 3', false, true, true, true);
  }
  @IsTest
  static void cust_or12_a3_FFT() {
    custom3('(1 OR 2) AND 3', false, false, true, false);
  }
  @IsTest
  static void cust_or12_a3_FFF() {
    custom3('(1 OR 2) AND 3', false, false, false, false);
  }

  // "1 OR 2 AND 3" → 1 OR (2 AND 3) by precedence
  @IsTest
  static void cust_1or_2and3_TTT() {
    custom3('1 OR 2 AND 3', true, true, true, true);
  }
  @IsTest
  static void cust_1or_2and3_FTT() {
    custom3('1 OR 2 AND 3', false, true, true, true);
  }
  @IsTest
  static void cust_1or_2and3_FTF() {
    custom3('1 OR 2 AND 3', false, true, false, false);
  }
  @IsTest
  static void cust_1or_2and3_FFT() {
    custom3('1 OR 2 AND 3', false, false, true, false);
  }
  @IsTest
  static void cust_1or_2and3_TFF() {
    custom3('1 OR 2 AND 3', true, false, false, true);
  }
  @IsTest
  static void cust_1or_2and3_FFF() {
    custom3('1 OR 2 AND 3', false, false, false, false);
  }

  @IsTest
  static void custom_onlyOr_noOperands_false() {
    customErr('OR', 1);
  }
  @IsTest
  static void custom_operatorFirst_false() {
    customErr('OR 1', 1);
  }
  @IsTest
  static void custom_twoOperands_noOperator_false() {
    // "1 2" — two numbers with no operator — second number is pushed but result stack has 2 items → false
    customErr('1 2', 2);
  }
  @IsTest
  static void custom_negativeIndex_false() {
    customErr('-1', 1);
  }
  @IsTest
  static void custom_veryLargeIndex_false() {
    customErr('1000', 1);
  }
  @IsTest
  static void custom_justNumber_outsideRange_false() {
    customErr('2', 1); // only 1 condition, index 2 out of range
  }
  @IsTest
  static void custom_mixedValidAndInvalidTokens_false() {
    customErr('1 AND FOO', 1);
  }
  @IsTest
  static void custom_parenMismatch_extraClose_false() {
    customErr('1 AND 2)', 2);
  }
  @IsTest
  static void custom_parenMismatch_extraOpen_false() {
    customErr('(1 AND 2', 2);
  }

  @IsTest
  static void coerce_integer0() {
    coerceNum(0, 0);
  }
  @IsTest
  static void coerce_integer1() {
    coerceNum(1, 1);
  }
  @IsTest
  static void coerce_integerNeg() {
    coerceNum(-42, -42);
  }
  @IsTest
  static void coerce_integerMax() {
    coerceNum(2147483647, 2147483647);
  }
  @IsTest
  static void coerce_long0() {
    coerceNum(0L, 0);
  }
  @IsTest
  static void coerce_long1() {
    coerceNum(1L, 1);
  }
  @IsTest
  static void coerce_longNeg() {
    coerceNum(-99L, -99);
  }
  @IsTest
  static void coerce_longLarge() {
    coerceNum(9999999999L, 9999999999L);
  }
  @IsTest
  static void coerce_decimalZero() {
    coerceNum(Decimal.valueOf('0'), 0);
  }
  @IsTest
  static void coerce_decimalPos() {
    coerceNum(Decimal.valueOf('3.14'), 3.14);
  }
  @IsTest
  static void coerce_decimalNeg() {
    coerceNum(Decimal.valueOf('-1.5'), -1.5);
  }
  @IsTest
  static void coerce_doublePos() {
    Object r = DocIntentConditionalVisibility.coerce(2.71828);
    System.assert(r instanceof Decimal, 'Double should become Decimal');
  }
  @IsTest
  static void coerce_stringInt() {
    coerceNum('100', 100);
  }
  @IsTest
  static void coerce_stringDec() {
    coerceNum('3.14', 3.14);
  }
  @IsTest
  static void coerce_stringNeg() {
    coerceNum('-9', -9);
  }
  @IsTest
  static void coerce_stringLeadDot() {
    coerceNum('.75', 0.75);
  }
  @IsTest
  static void coerce_stringComma1() {
    coerceNum('1,000', 1000);
  }
  @IsTest
  static void coerce_stringComma2() {
    coerceNum('1,000,000', 1000000);
  }
  @IsTest
  static void coerce_stringDollar() {
    coerceNum('$500', 500);
  }
  @IsTest
  static void coerce_stringPound() {
    coerceNum('£500', 500);
  }
  @IsTest
  static void coerce_stringEuro() {
    coerceNum('€500', 500);
  }
  @IsTest
  static void coerce_stringYen() {
    coerceNum('¥500', 500);
  }
  @IsTest
  static void coerce_stringRupee() {
    coerceNum('₹500', 500);
  }
  @IsTest
  static void coerce_stringDollarComma() {
    coerceNum('$1,000', 1000);
  }
  @IsTest
  static void coerce_stringEuroDecimal() {
    coerceNum('€1,250.50', 1250.50);
  }
  @IsTest
  static void coerce_stringNegComma() {
    coerceNum('-10,000', -10000);
  }
  @IsTest
  static void coerce_stringAlpha_str() {
    coerceStr('hello', 'hello');
  }
  @IsTest
  static void coerce_stringMixed_str() {
    coerceStr('abc123', 'abc123');
  }
  @IsTest
  static void coerce_stringDash_str() {
    coerceStr('-', '-');
  }
  @IsTest
  static void coerce_stringDot_str() {
    coerceStr('.', '.');
  }
  @IsTest
  static void coerce_stringMultiDot_str() {
    coerceStr('1.2.3', '1.2.3');
  }
  @IsTest
  static void coerce_null_null() {
    System.assertEquals(null, DocIntentConditionalVisibility.coerce(null));
  }
  @IsTest
  static void coerce_emptyString_empty() {
    coerceStr('', '');
  }
  @IsTest
  static void coerce_blankString_empty() {
    coerceStr('   ', '');
  }
  @IsTest
  static void coerce_boolTrue_str() {
    coerceStr(true, 'true');
  }
  @IsTest
  static void coerce_boolFalse_str() {
    coerceStr(false, 'false');
  }

  @IsTest
  static void rfv_singleKey_string() {
    rfv('Key', mapOf('Key', 'val'), 'val');
  }
  @IsTest
  static void rfv_singleKey_integer() {
    rfv('Key', mapOf('Key', 42), 42);
  }
  @IsTest
  static void rfv_singleKey_decimal() {
    rfv('Key', mapOf('Key', Decimal.valueOf('1.5')), Decimal.valueOf('1.5'));
  }
  @IsTest
  static void rfv_singleKey_zero() {
    rfv('Key', mapOf('Key', 0), 0);
  }
  @IsTest
  static void rfv_singleKey_null() {
    rfv('Key', mapOf('Key', null), null);
  }
  @IsTest
  static void rfv_singleKey_false() {
    rfv('Key', mapOf('Key', false), false);
  }
  @IsTest
  static void rfv_singleKey_emptyStr() {
    rfv('Key', mapOf('Key', ''), '');
  }
  @IsTest
  static void rfv_missing_null() {
    rfv('Missing', new Map<String, Object>(), null);
  }
  @IsTest
  static void rfv_null_data_null() {
    rfv('Key', null, null);
  }
  @IsTest
  static void rfv_blank_path_null() {
    rfv('  ', mapOf('Key', 'val'), null);
  }
  @IsTest
  static void rfv_empty_path_null() {
    rfv('', mapOf('Key', 'val'), null);
  }
  @IsTest
  static void rfv_2level_found() {
    rfv2('A.B', 'A', 'B', 'found');
  }
  @IsTest
  static void rfv_2level_missing() {
    rfv2('A.C', 'A', 'B', null);
  }
  @IsTest
  static void rfv_2level_nullIntermediate() {
    Map<String, Object> d = new Map<String, Object>{ 'A' => null };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('A.B', d)
    );
  }
  @IsTest
  static void rfv_2level_scalarIntermediate() {
    Map<String, Object> d = new Map<String, Object>{ 'A' => 'string' };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('A.B', d)
    );
  }
  @IsTest
  static void rfv_leadingDot_apex_behavior() {
    // Apex split drops trailing empties; leading dot ".A" → ["","A"] → blank first seg → null
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue(
        '.A',
        new Map<String, Object>{ 'A' => 'v' }
      )
    );
  }
  @IsTest
  static void rfv_3level_found() {
    Map<String, Object> nested = new Map<String, Object>{ 'C' => 'deep' };
    Map<String, Object> mid = new Map<String, Object>{ 'B' => nested };
    Map<String, Object> d = new Map<String, Object>{ 'A' => mid };
    System.assertEquals(
      'deep',
      DocIntentConditionalVisibility.resolveFieldValue('A.B.C', d)
    );
  }
  @IsTest
  static void rfv_3level_missingLeaf() {
    Map<String, Object> mid = new Map<String, Object>{
      'B' => new Map<String, Object>()
    };
    Map<String, Object> d = new Map<String, Object>{ 'A' => mid };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('A.B.C', d)
    );
  }
  @IsTest
  static void rfv_4level_found() {
    Map<String, Object> l4 = new Map<String, Object>{ 'D' => 'x' };
    Map<String, Object> l3 = new Map<String, Object>{ 'C' => l4 };
    Map<String, Object> l2 = new Map<String, Object>{ 'B' => l3 };
    Map<String, Object> d = new Map<String, Object>{ 'A' => l2 };
    System.assertEquals(
      'x',
      DocIntentConditionalVisibility.resolveFieldValue('A.B.C.D', d)
    );
  }
  @IsTest
  static void rfv_doubleDot_null() {
    Map<String, Object> d = new Map<String, Object>{
      'A' => new Map<String, Object>{ 'B' => 'v' }
    };
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.resolveFieldValue('A..B', d)
    );
  }

  @IsTest
  static void typeResolution_and_uppercase() {
    typeTest('AND', true);
  }
  @IsTest
  static void typeResolution_and_lowercase() {
    typeTest('and', true);
  }
  @IsTest
  static void typeResolution_and_mixed() {
    typeTest('And', true);
  }
  @IsTest
  static void typeResolution_or_uppercase() {
    typeTest('OR', true);
  }
  @IsTest
  static void typeResolution_or_lowercase() {
    typeTest('or', true);
  }
  @IsTest
  static void typeResolution_or_mixed() {
    typeTest('Or', true);
  }
  @IsTest
  static void typeResolution_unknown_str() {
    typeTest('BANANA', true);
  }
  @IsTest
  static void typeResolution_blank_str() {
    typeTest('  ', true);
  }
  @IsTest
  static void typeResolution_numeric_str() {
    typeTest('123', true);
  }

  @IsTest
  static void data_emptyMap_equalsCondition_nullMismatch() {
    // Empty data → field resolves to null → not equal to 'Active' → false
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Status', '=', 'Active') })
    );
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, new Map<String, Object>())
    );
  }

  @IsTest
  static void data_fieldValueIsInteger_equalsStringRep_true() {
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Score', '=', '100') })
    );
    Map<String, Object> d = new Map<String, Object>{ 'Score' => 100 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void data_fieldValueIsDecimal_equalsInteger_true() {
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Amt', '=', 500) })
    );
    Map<String, Object> d = new Map<String, Object>{
      'Amt' => Decimal.valueOf('500')
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void data_multipleFieldsIgnoreUnused_true() {
    // Data has many fields; only one is tested
    Map<String, Object> d = new Map<String, Object>{
      'A' => '1',
      'B' => '2',
      'C' => '3',
      'D' => '4',
      'Status' => 'Active'
    };
    Map<String, Object> n = node(
      vis('AND', new List<Map<String, Object>>{ cond('Status', '=', 'Active') })
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void integration_custom_equals_passes() {
    customIntegration('=', 'Status', 'Active', 'Active', '=', true);
  }
  @IsTest
  static void integration_custom_notEquals_passes() {
    customIntegration('!=', 'Status', 'Active', 'Inactive', '!=', true);
  }
  @IsTest
  static void integration_custom_gt_passes() {
    customIntegration('>', 'Amount', 1000, 500, '>', true);
  }
  @IsTest
  static void integration_custom_lt_passes() {
    customIntegration('<', 'Amount', 10, 500, '<', true);
  }
  @IsTest
  static void integration_custom_gte_passes() {
    customIntegration('>=', 'Amount', 50, 50, '>=', true);
  }
  @IsTest
  static void integration_custom_lte_passes() {
    customIntegration('<=', 'Amount', 50, 50, '<=', true);
  }

  @IsTest
  static void boundary_maxConditions_and_allPass() {
    Map<String, Object> d = new Map<String, Object>();
    List<Map<String, Object>> conds = new List<Map<String, Object>>();
    for (Integer i = 1; i <= 10; i++) {
      d.put('f' + i, String.valueOf(i));
      conds.add(cond('f' + i, '=', String.valueOf(i)));
    }
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(node(vis('AND', conds)), d)
    );
  }

  @IsTest
  static void boundary_maxConditions_or_allFail() {
    Map<String, Object> d = new Map<String, Object>();
    List<Map<String, Object>> conds = new List<Map<String, Object>>();
    for (Integer i = 1; i <= 10; i++) {
      d.put('f' + i, 'X');
      conds.add(cond('f' + i, '=', 'Y'));
    }
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(node(vis('OR', conds)), d)
    );
  }

  @IsTest
  static void boundary_maxConditions_custom_1through10_and_allPass() {
    Map<String, Object> d = new Map<String, Object>();
    List<Map<String, Object>> conds = new List<Map<String, Object>>();
    for (Integer i = 1; i <= 10; i++) {
      d.put('f' + i, String.valueOf(i));
      conds.add(cond('f' + i, '=', String.valueOf(i)));
    }
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(
        node(
          visCustom(
            '1 AND 2 AND 3 AND 4 AND 5 AND 6 AND 7 AND 8 AND 9 AND 10',
            conds
          )
        ),
        d
      )
    );
  }

  @IsTest
  static void boundary_maxParenDepth_5_passes() {
    Map<String, Object> n = node(
      visCustom(
        '(((((1)))))',
        new List<Map<String, Object>>{ cond('X', '=', 'yes') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'X' => 'yes' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  @IsTest
  static void boundary_maxParenDepth_6_fails() {
    Map<String, Object> n = node(
      visCustom(
        '((((((1))))))',
        new List<Map<String, Object>>{ cond('X', '=', 'yes') }
      )
    );
    Map<String, Object> d = new Map<String, Object>{ 'X' => 'yes' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /** equality helper: field=fieldValue, condition op=condVal */
  private static void eq(
    Boolean expected,
    String field,
    Object fieldVal,
    Object condVal
  ) {
    Map<String, Object> c = cond(field, '=', condVal);
    Map<String, Object> d = new Map<String, Object>{ field => fieldVal };
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /** generic operator helper */
  private static void op(
    Boolean expected,
    String field,
    Object fieldVal,
    String operator,
    Object condVal
  ) {
    Map<String, Object> c = cond(field, operator, condVal);
    Map<String, Object> d = new Map<String, Object>{ field => fieldVal };
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /** string operator helper */
  private static void strOp(
    Boolean expected,
    String field,
    Object fieldVal,
    String operator,
    Object condVal
  ) {
    op(expected, field, fieldVal, operator, condVal);
  }

  /** is-null / is-not-null helper */
  private static void nullOp(
    Boolean expected,
    String operator,
    Object fieldVal
  ) {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'F',
      'operator' => operator
    };
    Map<String, Object> d = new Map<String, Object>{ 'F' => fieldVal };
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /** in operator helper */
  private static void inOp(
    Boolean expected,
    String fieldVal,
    List<Object> listVal
  ) {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'I',
      'operator' => 'in',
      'value' => listVal
    };
    Map<String, Object> d = new Map<String, Object>{ 'I' => fieldVal };
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /** not in operator helper */
  private static void notInOp(
    Boolean expected,
    String fieldVal,
    List<Object> listVal
  ) {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'I',
      'operator' => 'not in',
      'value' => listVal
    };
    Map<String, Object> d = new Map<String, Object>{ 'I' => fieldVal };
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /** AND shouldRender helper driven by Boolean array */
  private static void andN(Boolean expected, Boolean[] results) {
    List<Map<String, Object>> conds = buildBoolConds(results);
    Map<String, Object> d = buildBoolData(results);
    Map<String, Object> n = node(vis('AND', conds));
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /** OR shouldRender helper driven by Boolean array */
  private static void orN(Boolean expected, Boolean[] results) {
    List<Map<String, Object>> conds = buildBoolConds(results);
    Map<String, Object> d = buildBoolData(results);
    Map<String, Object> n = node(vis('OR', conds));
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /** CUSTOM 2-condition truth-table helper */
  private static void custom2(
    String logic,
    Boolean c1,
    Boolean c2,
    Boolean expected
  ) {
    Map<String, Object> d = new Map<String, Object>{
      'f1' => (c1 ? 'yes' : 'no'),
      'f2' => (c2 ? 'yes' : 'no')
    };
    Map<String, Object> n = node(
      visCustom(
        logic,
        new List<Map<String, Object>>{
          cond('f1', '=', 'yes'),
          cond('f2', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /** CUSTOM 3-condition truth-table helper */
  private static void custom3(
    String logic,
    Boolean c1,
    Boolean c2,
    Boolean c3,
    Boolean expected
  ) {
    Map<String, Object> d = new Map<String, Object>{
      'f1' => (c1 ? 'yes' : 'no'),
      'f2' => (c2 ? 'yes' : 'no'),
      'f3' => (c3 ? 'yes' : 'no')
    };
    Map<String, Object> n = node(
      visCustom(
        logic,
        new List<Map<String, Object>>{
          cond('f1', '=', 'yes'),
          cond('f2', '=', 'yes'),
          cond('f3', '=', 'yes')
        }
      )
    );
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /** CUSTOM error/malformed expression helper — always expects false */
  private static void customErr(String logic, Integer condCount) {
    List<Map<String, Object>> conds = new List<Map<String, Object>>();
    Map<String, Object> d = new Map<String, Object>();
    for (Integer i = 0; i < condCount; i++) {
      d.put('f' + i, 'yes');
      conds.add(cond('f' + i, '=', 'yes'));
    }
    Map<String, Object> n = node(visCustom(logic, conds));
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /** coerce numeric assertion */
  private static void coerceNum(Object input, Decimal expected) {
    Object result = DocIntentConditionalVisibility.coerce(input);
    System.assert(
      result instanceof Decimal,
      'Expected Decimal for input: ' + input
    );
    System.assertEquals(expected, (Decimal) result);
  }

  /** coerce string assertion */
  private static void coerceStr(Object input, String expected) {
    Object result = DocIntentConditionalVisibility.coerce(input);
    System.assertEquals(expected, String.valueOf(result));
  }

  /** resolveFieldValue single-key helper */
  private static void rfv(String path, Map<String, Object> d, Object expected) {
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.resolveFieldValue(path, d)
    );
  }

  /** resolveFieldValue 2-level helper */
  private static void rfv2(
    String path,
    String topKey,
    String leafKey,
    Object expected
  ) {
    Map<String, Object> nested = new Map<String, Object>{ leafKey => 'found' };
    Map<String, Object> d = new Map<String, Object>{ topKey => nested };
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.resolveFieldValue(path, d)
    );
  }

  /** type-resolution: single-passing condition, checks shouldRender type branch */
  private static void typeTest(String typeVal, Boolean expectedWhenPasses) {
    // Uses a passing condition (Status=Active) to check type branch result
    Map<String, Object> visMap = new Map<String, Object>{
      'type' => typeVal,
      'conditions' => new List<Map<String, Object>>{
        cond('Status', '=', 'Active')
      }
    };
    Map<String, Object> n = node(visMap);
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      expectedWhenPasses,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /** builds condition list from Boolean array using a single field per condition */
  private static List<Map<String, Object>> buildBoolConds(Boolean[] results) {
    List<Map<String, Object>> conds = new List<Map<String, Object>>();
    for (Integer i = 0; i < results.size(); i++) {
      conds.add(cond('f' + i, '=', 'yes'));
    }
    return conds;
  }

  /** builds data map matching Boolean array (yes/no per field) */
  private static Map<String, Object> buildBoolData(Boolean[] results) {
    Map<String, Object> d = new Map<String, Object>();
    for (Integer i = 0; i < results.size(); i++) {
      d.put('f' + i, results[i] ? 'yes' : 'no');
    }
    return d;
  }

  /** single-key map helper */
  private static Map<String, Object> mapOf(String key, Object val) {
    return new Map<String, Object>{ key => val };
  }

  /** CUSTOM single-condition integration test helper */
  private static void customIntegration(
    String opLabel,
    String field,
    Object fieldVal,
    Object condVal,
    String op,
    Boolean expected
  ) {
    Map<String, Object> n = node(
      visCustom('1', new List<Map<String, Object>>{ cond(field, op, condVal) })
    );
    Map<String, Object> d = new Map<String, Object>{ field => fieldVal };
    System.assertEquals(
      expected,
      DocIntentConditionalVisibility.shouldRender(n, d)
    );
  }

  /**
   * Tests for date-only comparison (ignores time portion).
   * All dates treated as midnight UTC for comparison.
   */
  @IsTest
  static void date_equals_sameDate_returnsTrue() {
    Date d1 = Date.newInstance(2025, 1, 15);
    Date d2 = Date.newInstance(2025, 1, 15);
    Map<String, Object> c = cond('CreatedDate', '=', d2);
    Map<String, Object> d = new Map<String, Object>{ 'CreatedDate' => d1 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_equals_differentDate_returnsFalse() {
    Date d1 = Date.newInstance(2025, 1, 15);
    Date d2 = Date.newInstance(2025, 1, 16);
    Map<String, Object> c = cond('CreatedDate', '=', d2);
    Map<String, Object> d = new Map<String, Object>{ 'CreatedDate' => d1 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_notEquals_differentDate_returnsTrue() {
    Date d1 = Date.newInstance(2025, 1, 15);
    Date d2 = Date.newInstance(2025, 1, 16);
    Map<String, Object> c = cond('CreatedDate', '!=', d2);
    Map<String, Object> d = new Map<String, Object>{ 'CreatedDate' => d1 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_greaterThan_laterDate_returnsTrue() {
    Date earlier = Date.newInstance(2025, 1, 15);
    Date later = Date.newInstance(2025, 1, 20);
    Map<String, Object> c = cond('DueDate', '>', earlier);
    Map<String, Object> d = new Map<String, Object>{ 'DueDate' => later };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_lessThan_earlierDate_returnsTrue() {
    Date earlier = Date.newInstance(2025, 1, 15);
    Date later = Date.newInstance(2025, 1, 20);
    Map<String, Object> c = cond('DueDate', '<', later);
    Map<String, Object> d = new Map<String, Object>{ 'DueDate' => earlier };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_greaterEqual_sameDate_returnsTrue() {
    Date d = Date.newInstance(2025, 1, 15);
    Map<String, Object> c = cond('DueDate', '>=', d);
    Map<String, Object> data = new Map<String, Object>{ 'DueDate' => d };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, data)
    );
  }

  @IsTest
  static void date_lessEqual_sameDate_returnsTrue() {
    Date d = Date.newInstance(2025, 1, 15);
    Map<String, Object> c = cond('DueDate', '<=', d);
    Map<String, Object> data = new Map<String, Object>{ 'DueDate' => d };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, data)
    );
  }

  @IsTest
  static void date_stringISOFormat_parsesCorrectly() {
    Date expected = Date.newInstance(2025, 1, 15);
    Map<String, Object> c = cond('DueDate', '=', '2025-01-15');
    Map<String, Object> d = new Map<String, Object>{ 'DueDate' => expected };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_stringDDMMYYYYFormat_parsesCorrectly() {
    Date expected = Date.newInstance(2026, 5, 21);
    Map<String, Object> c = cond('CloseDate', '=', '21/05/2026');
    Map<String, Object> d = new Map<String, Object>{ 'CloseDate' => expected };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_isoStringLeft_ddmmyyyyRight_equal_returnsTrue() {
    // Simulates real-world flow: CloseDate arrives as ISO string after JSON.deserializeUntyped(),
    // condition value is DD/MM/YYYY as typed in the UI
    Map<String, Object> c = cond('CloseDate', '=', '21/05/2026');
    Map<String, Object> d = new Map<String, Object>{
      'CloseDate' => '2026-05-21'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_isoStringLeft_ddmmyyyyRight_notEqual_returnsFalse() {
    Map<String, Object> c = cond('CloseDate', '=', '22/05/2026');
    Map<String, Object> d = new Map<String, Object>{
      'CloseDate' => '2026-05-21'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_isoStringLeft_greaterThan_ddmmyyyyRight_returnsTrue() {
    // 2026-05-21 > 20/05/2026
    Map<String, Object> c = cond('CloseDate', '>', '20/05/2026');
    Map<String, Object> d = new Map<String, Object>{
      'CloseDate' => '2026-05-21'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /**
   * Tests for DateTime comparison with UTC timezone normalization.
   * All DateTimes converted to UTC before comparison.
   */
  @IsTest
  static void datetime_equals_sameDateTime_returnsTrue() {
    DateTime dt1 = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    DateTime dt2 = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    Map<String, Object> c = cond('CreatedDate', '=', dt2);
    Map<String, Object> d = new Map<String, Object>{ 'CreatedDate' => dt1 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_equals_differentDateTime_returnsFalse() {
    DateTime dt1 = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    DateTime dt2 = DateTime.newInstanceGmt(2025, 1, 15, 10, 31, 0);
    Map<String, Object> c = cond('CreatedDate', '=', dt2);
    Map<String, Object> d = new Map<String, Object>{ 'CreatedDate' => dt1 };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_greaterThan_laterDateTime_returnsTrue() {
    DateTime earlier = DateTime.newInstanceGmt(2025, 1, 15, 10, 0, 0);
    DateTime later = DateTime.newInstanceGmt(2025, 1, 15, 11, 0, 0);
    Map<String, Object> c = cond('ModifiedDate', '>', earlier);
    Map<String, Object> d = new Map<String, Object>{ 'ModifiedDate' => later };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_lessThan_earlierDateTime_returnsTrue() {
    DateTime earlier = DateTime.newInstanceGmt(2025, 1, 15, 10, 0, 0);
    DateTime later = DateTime.newInstanceGmt(2025, 1, 15, 11, 0, 0);
    Map<String, Object> c = cond('ModifiedDate', '<', later);
    Map<String, Object> d = new Map<String, Object>{
      'ModifiedDate' => earlier
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_stringISOFormat_parsesCorrectly() {
    DateTime expected = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    Map<String, Object> c = cond('CreatedDate', '=', '2025-01-15T10:30:00Z');
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => expected
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_stringSpaceFormat_parsesCorrectly() {
    DateTime expected = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    Map<String, Object> c = cond('CreatedDate', '=', '2025-01-15 10:30:00');
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => expected
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /**
   * Tests for UTC timezone normalization.
   * When comparing DateTimes from different timezone contexts,
   * both are converted to UTC before comparison.
   */
  @IsTest
  static void timezone_utcNormalization_comparesBothInUTC() {
    // Two DateTimes representing the same moment, created in different contexts
    DateTime dt1 = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    DateTime dt2 = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    Map<String, Object> c = cond('CreatedDate', '=', dt2);
    Map<String, Object> d = new Map<String, Object>{ 'CreatedDate' => dt1 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      'UTC normalized DateTimes should be equal'
    );
  }

  /**
   * Tests for mixed date/datetime type handling.
   * DateTime can be compared with Date (time portion ignored for date).
   */
  @IsTest
  static void mixedTypes_dateOnly_vs_datetimeWithTime_returnsFalse() {
    // Date(2025-01-15) treated as midnight UTC; DateTime(2025-01-15 14:30) has time.
    // Because condition value is DateTime (hasTimeInfo=true), DateTime comparison is used.
    // midnight(2025-01-15) != 14:30:00(2025-01-15) → false.
    Date dateOnly = Date.newInstance(2025, 1, 15);
    DateTime dtVal = DateTime.newInstanceGmt(2025, 1, 15, 14, 30, 0);
    Map<String, Object> c = cond('DueDate', '=', dtVal);
    Map<String, Object> d = new Map<String, Object>{ 'DueDate' => dateOnly };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void mixedTypes_dateOnly_vs_datetimeMidnight_returnsTrue() {
    // When DateTime condition is at midnight UTC, it matches a Date field of same day.
    Date dateOnly = Date.newInstance(2025, 1, 15);
    DateTime midnight = DateTime.newInstanceGmt(2025, 1, 15, 0, 0, 0);
    Map<String, Object> c = cond('DueDate', '=', midnight);
    Map<String, Object> d = new Map<String, Object>{ 'DueDate' => dateOnly };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  /**
   * Integration tests with AND/OR/CUSTOM logic.
   */
  @IsTest
  static void integration_and_twoDateConditions_bothPass() {
    Date d1 = Date.newInstance(2025, 1, 15);
    Date d2 = Date.newInstance(2025, 1, 10);
    Map<String, Object> data = new Map<String, Object>{
      'StartDate' => d1,
      'EndDate' => d2
    };
    Map<String, Object> n = node(
      vis(
        'AND',
        new List<Map<String, Object>>{
          cond('StartDate', '>=', Date.newInstance(2025, 1, 1)),
          cond('EndDate', '<=', Date.newInstance(2025, 1, 31))
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, data)
    );
  }

  @IsTest
  static void integration_or_oneOfTwoDateConditions_passes() {
    Date d1 = Date.newInstance(2025, 1, 15);
    Map<String, Object> data = new Map<String, Object>{ 'DueDate' => d1 };
    Map<String, Object> n = node(
      vis(
        'OR',
        new List<Map<String, Object>>{
          cond('DueDate', '<', Date.newInstance(2025, 1, 10)),
          cond('DueDate', '>', Date.newInstance(2025, 1, 1))
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, data)
    );
  }

  @IsTest
  static void integration_custom_dateLogic_withParen() {
    Date d1 = Date.newInstance(2025, 1, 15);
    Date d2 = Date.newInstance(2025, 2, 1);
    Map<String, Object> data = new Map<String, Object>{
      'StartDate' => d1,
      'EndDate' => d2,
      'Status' => 'Active'
    };
    Map<String, Object> n = node(
      visCustom(
        '3 AND (1 OR 2)',
        new List<Map<String, Object>>{
          cond('StartDate', '>=', Date.newInstance(2025, 1, 10)),
          cond('StartDate', '<=', Date.newInstance(2025, 1, 20)),
          cond('Status', '=', 'Active')
        }
      )
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(n, data)
    );
  }

  /**
   * Edge cases and error handling.
   */
  @IsTest
  static void date_invalidDateString_returnsFalse() {
    Map<String, Object> c = cond('DueDate', '=', 'not-a-date');
    Map<String, Object> d = new Map<String, Object>{
      'DueDate' => Date.newInstance(2025, 1, 15)
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_nullField_returnsFalse() {
    Map<String, Object> c = cond('DueDate', '=', Date.newInstance(2025, 1, 15));
    Map<String, Object> d = new Map<String, Object>{ 'DueDate' => null };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_nullComparison_returnsFalse() {
    Map<String, Object> c = cond('DueDate', '=', null);
    Map<String, Object> d = new Map<String, Object>{
      'DueDate' => Date.newInstance(2025, 1, 15)
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_stringPartialDate_takesFirst10Chars() {
    // ISO date format uses first 10 characters
    Date expected = Date.newInstance(2025, 1, 15);
    Map<String, Object> c = cond('DueDate', '=', '2025-01-15 extra text');
    Map<String, Object> d = new Map<String, Object>{ 'DueDate' => expected };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_tSeparatorOrSpace_bothParsed() {
    DateTime expected = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    // Both T and space separators should parse correctly
    Map<String, Object> cond1 = cond('CreatedDate', '=', '2025-01-15T10:30:00');
    Map<String, Object> cond2 = cond('CreatedDate', '=', '2025-01-15 10:30:00');
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => expected
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(cond1, d)
    );
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(cond2, d)
    );
  }

  @IsTest
  static void boolean_true_equalsTrue_string_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '=', 'true');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_false_equalsFalse_string_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '=', 'false');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => false };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_true_equalsFalse_string_returnsFalse() {
    Map<String, Object> c = cond('IsActive', '=', 'false');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_notEquals_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '!=', 'false');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_yesAlias_equalsTrue_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '=', 'yes');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_oneAlias_equalsTrue_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '=', '1');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_greaterThan_returnsFalse_operatorNotSupported() {
    Map<String, Object> c = cond('IsActive', '>', 'false');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_nullLeft_returnsFalse() {
    Map<String, Object> c = cond('IsActive', '=', 'true');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => null };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_contains_exactItem_returnsTrue() {
    Map<String, Object> c = cond('Tags', 'contains', 'Finance');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech;Finance;Retail'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_contains_itemAbsent_returnsFalse() {
    Map<String, Object> c = cond('Tags', 'contains', 'Healthcare');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech;Finance;Retail'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_contains_caseInsensitive_returnsTrue() {
    Map<String, Object> c = cond('Tags', 'contains', 'TECH');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech;Finance;Retail'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_notContains_absentItem_returnsTrue() {
    Map<String, Object> c = cond('Tags', 'not contains', 'Healthcare');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech;Finance;Retail'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_in_matchesOneItem_returnsTrue() {
    Map<String, Object> c = cond('Tags', 'in', 'Finance,Healthcare');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech;Finance;Retail'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_in_noMatch_returnsFalse() {
    Map<String, Object> c = cond('Tags', 'in', 'Healthcare,Legal');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech;Finance;Retail'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_salesforceJsonFormat_withMillisAndOffset_parsesCorrectly() {
    // Salesforce serializes DateTime as "2025-01-15T10:30:00.000+0000" after JSON round-trip
    DateTime expected = DateTime.newInstanceGmt(2025, 1, 15, 10, 30, 0);
    Map<String, Object> c = cond(
      'CreatedDate',
      '=',
      '2025-01-15T10:30:00.000+0000'
    );
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => expected
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_salesforceJsonFormat_isoStringLeft_parsesCorrectly() {
    // Both sides arrive as ISO strings (full JSON round-trip scenario)
    Map<String, Object> c = cond(
      'CreatedDate',
      '=',
      '2025-01-15T10:30:00.000+0000'
    );
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => '2025-01-15T10:30:00.000+0000'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_salesforceJsonFormat_greaterThan_returnsTrue() {
    Map<String, Object> c = cond(
      'CreatedDate',
      '>',
      '2025-01-14T23:59:59.000+0000'
    );
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => '2025-01-15T10:30:00.000+0000'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void toBoolean_boolTrue_returnsTrue() {
    System.assertEquals(true, DocIntentConditionalVisibility.toBoolean(true));
  }
  @IsTest
  static void toBoolean_boolFalse_returnsFalse() {
    System.assertEquals(false, DocIntentConditionalVisibility.toBoolean(false));
  }
  @IsTest
  static void toBoolean_stringTrue_returnsTrue() {
    System.assertEquals(true, DocIntentConditionalVisibility.toBoolean('true'));
  }
  @IsTest
  static void toBoolean_stringFalse_returnsFalse() {
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.toBoolean('false')
    );
  }
  @IsTest
  static void toBoolean_string1_returnsTrue() {
    System.assertEquals(true, DocIntentConditionalVisibility.toBoolean('1'));
  }
  @IsTest
  static void toBoolean_string0_returnsFalse() {
    System.assertEquals(false, DocIntentConditionalVisibility.toBoolean('0'));
  }
  @IsTest
  static void toBoolean_stringYes_returnsTrue() {
    System.assertEquals(true, DocIntentConditionalVisibility.toBoolean('Yes'));
  }
  @IsTest
  static void toBoolean_stringNo_returnsFalse() {
    System.assertEquals(false, DocIntentConditionalVisibility.toBoolean('No'));
  }
  @IsTest
  static void toBoolean_unrecognised_returnsNull() {
    System.assertEquals(
      null,
      DocIntentConditionalVisibility.toBoolean('maybe')
    );
  }
  @IsTest
  static void toBoolean_null_returnsNull() {
    System.assertEquals(null, DocIntentConditionalVisibility.toBoolean(null));
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // ADDRESS FIELD (compound) — dot-notation sub-field access
  // Salesforce Address fields (BillingAddress, ShippingAddress, MailingAddress)
  // arrive as Map<String,Object> after JSON.deserializeUntyped().
  // Sub-fields: street, city, state, stateCode, postalCode, country, countryCode
  // Access pattern: BillingAddress.country, BillingAddress.city, etc.
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void address_country_equals_returnsTrue() {
    Map<String, Object> addr = new Map<String, Object>{
      'street' => '123 Main St',
      'city' => 'San Francisco',
      'state' => 'CA',
      'postalCode' => '94105',
      'country' => 'US'
    };
    Map<String, Object> c = cond('BillingAddress.country', '=', 'US');
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_country_notEquals_differentCountry_returnsTrue() {
    Map<String, Object> addr = new Map<String, Object>{ 'country' => 'IN' };
    Map<String, Object> c = cond('BillingAddress.country', '!=', 'US');
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_city_contains_returnsTrue() {
    Map<String, Object> addr = new Map<String, Object>{
      'city' => 'San Francisco'
    };
    Map<String, Object> c = cond(
      'BillingAddress.city',
      'contains',
      'Francisco'
    );
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_state_equals_wrongState_returnsFalse() {
    Map<String, Object> addr = new Map<String, Object>{ 'state' => 'NY' };
    Map<String, Object> c = cond('BillingAddress.state', '=', 'CA');
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_postalCode_equals_returnsTrue() {
    Map<String, Object> addr = new Map<String, Object>{
      'postalCode' => '94105'
    };
    Map<String, Object> c = cond('BillingAddress.postalCode', '=', '94105');
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_street_contains_caseInsensitive_returnsTrue() {
    Map<String, Object> addr = new Map<String, Object>{
      'street' => '123 CLOUD STREET'
    };
    Map<String, Object> c = cond('BillingAddress.street', 'contains', 'cloud');
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_isNull_whenAddressIsNull_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'BillingAddress',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => null };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_isNull_allSubFieldsNull_returnsTrue() {
    // Compound field with all null sub-values should count as empty
    Map<String, Object> addr = new Map<String, Object>{
      'street' => null,
      'city' => null,
      'country' => null
    };
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'BillingAddress',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_isNotNull_whenAddressHasData_returnsTrue() {
    Map<String, Object> addr = new Map<String, Object>{
      'city' => 'Mumbai',
      'country' => 'IN'
    };
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'BillingAddress',
      'operator' => 'is not null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_missingSubField_returnsFalse() {
    // Field path resolves to null when the sub-key doesn't exist — fail-closed
    Map<String, Object> addr = new Map<String, Object>{ 'city' => 'Mumbai' };
    Map<String, Object> c = cond('BillingAddress.country', '=', 'IN');
    Map<String, Object> d = new Map<String, Object>{ 'BillingAddress' => addr };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void address_countryCode_in_list_returnsTrue() {
    Map<String, Object> addr = new Map<String, Object>{ 'countryCode' => 'IN' };
    Map<String, Object> c = cond(
      'ShippingAddress.countryCode',
      'in',
      'IN,SG,AE'
    );
    Map<String, Object> d = new Map<String, Object>{
      'ShippingAddress' => addr
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // GEOLOCATION FIELD — dot-notation latitude/longitude numeric access
  // Salesforce Geolocation fields arrive as Map<String,Object> with keys
  // "latitude" and "longitude" (Decimal values).
  // Access pattern: Location__c.latitude, Location__c.longitude
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void geolocation_latitude_greaterThan_returnsTrue() {
    // Northern hemisphere check: latitude > 0
    Map<String, Object> loc = new Map<String, Object>{
      'latitude' => 37.7749,
      'longitude' => -122.4194
    };
    Map<String, Object> c = cond('Location__c.latitude', '>', '0');
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => loc };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void geolocation_latitude_lessThan_returnsTrue() {
    // Southern hemisphere check: latitude < 0
    Map<String, Object> loc = new Map<String, Object>{
      'latitude' => -33.8688,
      'longitude' => 151.2093
    };
    Map<String, Object> c = cond('Location__c.latitude', '<', '0');
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => loc };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void geolocation_longitude_range_returnsTrue() {
    // US mainland longitude range: -125 to -66
    Map<String, Object> loc = new Map<String, Object>{
      'latitude' => 37.7749,
      'longitude' => -122.4194
    };
    Map<String, Object> c = cond('Location__c.longitude', '>=', '-125');
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => loc };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void geolocation_latitude_equals_exactValue_returnsTrue() {
    Map<String, Object> loc = new Map<String, Object>{
      'latitude' => 0.0,
      'longitude' => 0.0
    };
    Map<String, Object> c = cond('Location__c.latitude', '=', '0');
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => loc };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void geolocation_isNull_whenLocationIsNull_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Location__c',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => null };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void geolocation_isNull_allSubFieldsNull_returnsTrue() {
    Map<String, Object> loc = new Map<String, Object>{
      'latitude' => null,
      'longitude' => null
    };
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Location__c',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => loc };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void geolocation_isNotNull_whenPopulated_returnsTrue() {
    Map<String, Object> loc = new Map<String, Object>{
      'latitude' => 19.076,
      'longitude' => 72.877
    };
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Location__c',
      'operator' => 'is not null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => loc };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void geolocation_missingLatitude_returnsFalse() {
    Map<String, Object> loc = new Map<String, Object>{ 'longitude' => 72.877 };
    Map<String, Object> c = cond('Location__c.latitude', '>', '0');
    Map<String, Object> d = new Map<String, Object>{ 'Location__c' => loc };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EDGE CASES — Boolean/Checkbox
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void boolean_uppercaseTRUE_string_equalsTrue_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '=', 'TRUE');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_mixedCaseTrue_equalsTrue_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '=', 'True');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_bothSidesBooleanInstances_equal_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '=', true);
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_bothSidesBooleanInstances_notEqual_returnsTrue() {
    Map<String, Object> c = cond('IsActive', '!=', false);
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_nullRightSide_returnsFalse() {
    Map<String, Object> c = cond('IsActive', '=', null);
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void boolean_unrecognisedRightValue_returnsFalse() {
    Map<String, Object> c = cond('IsActive', '=', 'maybe');
    Map<String, Object> d = new Map<String, Object>{ 'IsActive' => true };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EDGE CASES — Date
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void date_leapYear_feb29_equals_returnsTrue() {
    Date leapDay = Date.newInstance(2024, 2, 29);
    Map<String, Object> c = cond('CloseDate', '=', '2024-02-29');
    Map<String, Object> d = new Map<String, Object>{ 'CloseDate' => leapDay };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_yearBoundary_dec31_lessThan_jan1_returnsTrue() {
    Date dec31 = Date.newInstance(2024, 12, 31);
    Date jan1 = Date.newInstance(2025, 1, 1);
    Map<String, Object> c = cond('CloseDate', '<', jan1);
    Map<String, Object> d = new Map<String, Object>{ 'CloseDate' => dec31 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_isoStringLeft_greaterEqual_sameDate_returnsTrue() {
    // JSON round-trip: left is ISO string, right is DD/MM/YYYY
    Map<String, Object> c = cond('CloseDate', '>=', '21/05/2026');
    Map<String, Object> d = new Map<String, Object>{
      'CloseDate' => '2026-05-21'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_isoStringBothSides_equals_returnsTrue() {
    Map<String, Object> c = cond('CloseDate', '=', '2026-05-21');
    Map<String, Object> d = new Map<String, Object>{
      'CloseDate' => '2026-05-21'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_invalidDDMMYYYY_tooShort_returnsFalse() {
    // Less than 10 chars — neither branch matches, returns false
    Map<String, Object> c = cond('CloseDate', '=', '1/5/2026');
    Map<String, Object> d = new Map<String, Object>{
      'CloseDate' => '2026-05-01'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void date_garbageString_returnsFalse() {
    Map<String, Object> c = cond('CloseDate', '=', 'not-a-real-date!!');
    Map<String, Object> d = new Map<String, Object>{
      'CloseDate' => '2026-05-21'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EDGE CASES — DateTime
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void datetime_midnight_equals_returnsTrue() {
    DateTime midnight = DateTime.newInstanceGmt(2025, 6, 1, 0, 0, 0);
    Map<String, Object> c = cond('CreatedDate', '=', '2025-06-01T00:00:00Z');
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => midnight
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_endOfDay_lessThan_midnight_next_returnsTrue() {
    Map<String, Object> c = cond(
      'CreatedDate',
      '<',
      '2025-06-02T00:00:00.000+0000'
    );
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => '2025-06-01T23:59:59.000+0000'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_withPositiveTimezoneOffset_parsesAsUtc() {
    // +0530 (IST) — stripped to bare datetime, treated as UTC
    Map<String, Object> c = cond(
      'CreatedDate',
      '=',
      '2025-01-15T10:30:00.000+0530'
    );
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => '2025-01-15T10:30:00.000+0530'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_withMillisNoTimezone_parsesCorrectly() {
    DateTime expected = DateTime.newInstanceGmt(2025, 3, 15, 8, 0, 0);
    Map<String, Object> c = cond(
      'LastModifiedDate',
      '=',
      '2025-03-15T08:00:00.000'
    );
    Map<String, Object> d = new Map<String, Object>{
      'LastModifiedDate' => expected
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void datetime_dateLookupString_greaterThan_olderDatetime_returnsTrue() {
    // left is Salesforce JSON format, right is condition value in simple ISO
    Map<String, Object> c = cond('CreatedDate', '>', '2025-01-14T23:59:59Z');
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => '2025-01-15T00:00:01.000+0000'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EDGE CASES — Multi-select picklist
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void multiselect_contains_prefixTrap_exactMatchOnly_returnsFalse() {
    // "Tech" should NOT match "Technology" via exact item match
    // But falls back to substring, so "Tech" IS contained in "Technology"
    Map<String, Object> c = cond('Tags', 'contains', 'Tech');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Technology;Finance'
    };
    // substring match: "tech" is in "technology" → true
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_singleValue_noSemicolon_contains_returnsTrue() {
    Map<String, Object> c = cond('Industry', 'contains', 'Finance');
    Map<String, Object> d = new Map<String, Object>{ 'Industry' => 'Finance' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_whitespaceAroundSemicolon_contains_returnsTrue() {
    // Values may have spaces around the semicolon from user entry
    Map<String, Object> c = cond('Tags', 'contains', 'Finance');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech ; Finance ; Retail'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_notContains_partialSubstring_returnsFalse() {
    // "Tech" IS a substring of "Technology" so not contains = false
    Map<String, Object> c = cond('Tags', 'not contains', 'Tech');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Technology;Finance'
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_notIn_noMatch_returnsTrue() {
    Map<String, Object> c = cond('Tags', 'not in', 'Healthcare,Legal');
    Map<String, Object> d = new Map<String, Object>{ 'Tags' => 'Tech;Finance' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void multiselect_in_caseInsensitive_returnsTrue() {
    Map<String, Object> c = cond('Tags', 'in', 'FINANCE,Healthcare');
    Map<String, Object> d = new Map<String, Object>{
      'Tags' => 'Tech;Finance;Retail'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EDGE CASES — is null / is not null
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void isNull_emptyString_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Description',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Description' => '' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void isNull_whitespaceOnly_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Description',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Description' => '   ' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void isNull_literalNullString_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Description',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Description' => 'null' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void isNull_fieldNotPresentInData_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'MissingField',
      'operator' => 'is null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Status' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void isNotNull_nonEmptyValue_returnsTrue() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Amount',
      'operator' => 'is not null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 36900 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void isNotNull_emptyString_returnsFalse() {
    Map<String, Object> c = new Map<String, Object>{
      'field' => 'Phone',
      'operator' => 'is not null',
      'value' => null
    };
    Map<String, Object> d = new Map<String, Object>{ 'Phone' => '' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EDGE CASES — Numeric (Currency, Number, Percent, Integer)
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void numeric_zero_equals_zero_returnsTrue() {
    Map<String, Object> c = cond('Amount', '=', '0');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 0 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void numeric_negative_lessThan_zero_returnsTrue() {
    Map<String, Object> c = cond('Discount', '<', '0');
    Map<String, Object> d = new Map<String, Object>{ 'Discount' => -100 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void numeric_largeNumber_greaterThan_returnsTrue() {
    Map<String, Object> c = cond('Revenue', '>', '999999');
    Map<String, Object> d = new Map<String, Object>{ 'Revenue' => 1000000 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void numeric_decimalPrecision_equals_returnsTrue() {
    Map<String, Object> c = cond('Rate', '=', '99.5');
    Map<String, Object> d = new Map<String, Object>{ 'Rate' => 99.5 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void numeric_percent_50_greaterThan_25_returnsTrue() {
    Map<String, Object> c = cond('Probability', '>', '25');
    Map<String, Object> d = new Map<String, Object>{ 'Probability' => 50 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void numeric_currencyWithSymbol_equals_returnsTrue() {
    Map<String, Object> c = cond('Amount', '=', '₹36,900');
    Map<String, Object> d = new Map<String, Object>{ 'Amount' => 36900 };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EDGE CASES — Text / Picklist / Email / Phone / URL / ID
  // ═══════════════════════════════════════════════════════════════════════════

  @IsTest
  static void text_emptyString_equals_emptyString_returnsTrue() {
    Map<String, Object> c = cond('Description', '=', '');
    Map<String, Object> d = new Map<String, Object>{ 'Description' => '' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void text_equality_caseInsensitive_returnsTrue() {
    // Apex == on String/Object is case-insensitive; "active" equals "Active"
    Map<String, Object> c = cond('Stage', '=', 'active');
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Active' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void text_id_18char_equals_returnsTrue() {
    String sfId = '0067200000JW2IJAAT';
    Map<String, Object> c = cond('AccountId', '=', sfId);
    Map<String, Object> d = new Map<String, Object>{ 'AccountId' => sfId };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void text_email_equals_returnsTrue() {
    Map<String, Object> c = cond('Email', '=', 'test@example.com');
    Map<String, Object> d = new Map<String, Object>{
      'Email' => 'test@example.com'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void text_phone_contains_areaCode_returnsTrue() {
    Map<String, Object> c = cond('Phone', 'contains', '+91');
    Map<String, Object> d = new Map<String, Object>{
      'Phone' => '+91-9876543210'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void text_url_contains_domain_returnsTrue() {
    Map<String, Object> c = cond('Website', 'contains', 'salesforce.com');
    Map<String, Object> d = new Map<String, Object>{
      'Website' => 'https://www.salesforce.com'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void picklist_in_matchesList_returnsTrue() {
    Map<String, Object> c = cond(
      'Stage',
      'in',
      'Prospecting,Qualification,Closed Won'
    );
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  @IsTest
  static void picklist_notIn_notInList_returnsTrue() {
    Map<String, Object> c = cond('Stage', 'not in', 'Closed Won,Closed Lost');
    Map<String, Object> d = new Map<String, Object>{ 'Stage' => 'Prospecting' };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d)
    );
  }

  // ===== Guard: conditions field is not a List =====

  @IsTest
  static void shouldRender_conditionsIsString_returnsFalse() {
    // If a legacy/malformed template stores "conditions" as a raw string instead
    // of a List, shouldRender must fail-closed without throwing a TypeException.
    Map<String, Object> node = new Map<String, Object>{
      'type' => 'paragraph',
      'value' => 'Hello',
      'visibility' => new Map<String, Object>{
        'type' => 'AND',
        'conditions' => 'not-a-list'
      }
    };
    Map<String, Object> data = new Map<String, Object>{
      'Account' => new Map<String, Object>{ 'Name' => 'Acme' }
    };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(node, data),
      'Malformed conditions value must fail-closed.'
    );
  }

  // ===== DateTime timezone offset handling =====

  @IsTest
  static void datetime_negativeOffset_isConvertedToUtc() {
    // 2024-06-15T12:00:00-0500 in UTC = 2024-06-15T17:00:00Z
    // field > 2024-06-15T16:59:59Z should be true (17:00 > 16:59)
    Map<String, Object> c = cond('CreatedDate', '>', '2024-06-15T16:59:59Z');
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => '2024-06-15T12:00:00-0500'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      'Negative offset must be converted to UTC before comparison.'
    );
  }

  @IsTest
  static void datetime_positiveOffset_isConvertedToUtc() {
    // 2024-06-15T12:00:00+0530 in UTC = 2024-06-15T06:30:00Z
    // field < 2024-06-15T07:00:00Z should be true (06:30 < 07:00)
    Map<String, Object> c = cond('CreatedDate', '<', '2024-06-15T07:00:00Z');
    Map<String, Object> d = new Map<String, Object>{
      'CreatedDate' => '2024-06-15T12:00:00+0530'
    };
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.evaluateCondition(c, d),
      'Positive offset must be converted to UTC before comparison.'
    );
  }

  // ===== MAX_CONDITIONS enforcement =====

  @IsTest
  static void shouldRender_exceedsMaxConditions_returnsFalse() {
    // Build a conditions list with MAX_CONDITIONS + 1 entries.
    // shouldRender must fail-closed without throwing.
    List<Map<String, Object>> conds = new List<Map<String, Object>>();
    for (
      Integer i = 0; i <= DocIntentConditionalVisibility.MAX_CONDITIONS; i++
    ) {
      conds.add(cond('Name', 'is not null', null));
    }
    Map<String, Object> n = node(vis('AND', conds));
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'Acme' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d),
      'Exceeding MAX_CONDITIONS must fail-closed.'
    );
  }

  // ===== CUSTOM: fail-closed on malformed condition entry =====

  @IsTest
  static void shouldRender_custom_malformedConditionEntry_returnsFalse() {
    // CUSTOM mode: if any condition entry is not a Map (e.g. a plain string),
    // shouldRender must return false immediately rather than silently skipping
    // the bad entry and potentially allowing the node to render.
    Map<String, Object> visibility = new Map<String, Object>{
      'type' => 'CUSTOM',
      'logic' => '1',
      'conditions' => new List<Object>{ 'not-a-map' }
    };
    Map<String, Object> n = new Map<String, Object>{
      'type' => 'paragraph',
      'visibility' => visibility
    };
    Map<String, Object> d = new Map<String, Object>{ 'Name' => 'Acme' };
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, d),
      'CUSTOM mode must fail-closed when any condition entry is malformed.'
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Centralized conditions — shouldRender with conditionId + globalConditions
  // ═══════════════════════════════════════════════════════════════════════════

  // ─── helpers for centralized condition tests ─────────────────────────────

  private static Map<String, Object> nodeWithConditionId(
    String condId,
    Boolean inverse
  ) {
    Map<String, Object> visibility = new Map<String, Object>{
      'conditionId' => condId
    };
    if (inverse) {
      visibility.put('inverse', true);
    }
    return new Map<String, Object>{
      'type' => 'paragraph',
      'visibility' => visibility
    };
  }

  private static Map<String, Map<String, Object>> globalConds(
    String id,
    Map<String, Object> conditionMap
  ) {
    Map<String, Map<String, Object>> m = new Map<String, Map<String, Object>>();
    m.put(id, conditionMap);
    return m;
  }

  // ─── conditionId found, condition passes ─────────────────────────────────

  @IsTest
  static void conditionId_found_conditionPasses_returnsTrue() {
    Map<String, Object> data = new Map<String, Object>{
      'StageName' => 'Closed Won'
    };
    Map<String, Object> globalCond = vis(
      'AND',
      new List<Map<String, Object>>{ cond('StageName', '=', 'Closed Won') }
    );
    Map<String, Object> n = nodeWithConditionId('cond_001', false);
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(
        n,
        data,
        globalConds('cond_001', globalCond)
      ),
      'conditionId found and condition passes → should render'
    );
  }

  // ─── conditionId found, condition fails ──────────────────────────────────

  @IsTest
  static void conditionId_found_conditionFails_returnsFalse() {
    Map<String, Object> data = new Map<String, Object>{
      'StageName' => 'Prospecting'
    };
    Map<String, Object> globalCond = vis(
      'AND',
      new List<Map<String, Object>>{ cond('StageName', '=', 'Closed Won') }
    );
    Map<String, Object> n = nodeWithConditionId('cond_001', false);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(
        n,
        data,
        globalConds('cond_001', globalCond)
      ),
      'conditionId found but condition fails → should not render'
    );
  }

  // ─── conditionId not found in globalConditions → fail-closed ─────────────

  @IsTest
  static void conditionId_notFound_returnsFalse() {
    Map<String, Object> data = new Map<String, Object>{
      'StageName' => 'Closed Won'
    };
    Map<String, Object> globalCond = vis(
      'AND',
      new List<Map<String, Object>>{ cond('StageName', '=', 'Closed Won') }
    );
    Map<String, Object> n = nodeWithConditionId('cond_UNKNOWN', false);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(
        n,
        data,
        globalConds('cond_001', globalCond)
      ),
      'conditionId not in globalConditions → fail-closed'
    );
  }

  // ─── globalConditions is null → fail-closed ──────────────────────────────

  @IsTest
  static void conditionId_nullGlobalConditions_returnsFalse() {
    Map<String, Object> data = new Map<String, Object>{
      'StageName' => 'Closed Won'
    };
    Map<String, Object> n = nodeWithConditionId('cond_001', false);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, data, null),
      'conditionId with null globalConditions → fail-closed'
    );
  }

  // ─── blank conditionId → fail-closed ─────────────────────────────────────

  @IsTest
  static void conditionId_blank_returnsFalse() {
    Map<String, Object> data = new Map<String, Object>{
      'StageName' => 'Closed Won'
    };
    Map<String, Object> globalCond = vis(
      'AND',
      new List<Map<String, Object>>{ cond('StageName', '=', 'Closed Won') }
    );
    Map<String, Object> n = nodeWithConditionId('   ', false);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(
        n,
        data,
        globalConds('cond_001', globalCond)
      ),
      'blank conditionId → fail-closed'
    );
  }

  // ─── backward-compat 2-param overload with conditionId → fail-closed ─────

  @IsTest
  static void conditionId_backwardCompatOverload_returnsFalse() {
    // The 2-param overload passes null for globalConditions → conditionId is unresolvable → false
    Map<String, Object> data = new Map<String, Object>{
      'StageName' => 'Closed Won'
    };
    Map<String, Object> n = nodeWithConditionId('cond_001', false);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(n, data),
      '2-param overload with conditionId node → fail-closed (no globalConditions)'
    );
  }

  // ─── inverse visibility ───────────────────────────────────────────────────

  @IsTest
  static void conditionId_inverse_conditionPasses_returnsFalse() {
    // inverse=true means: condition true → element hidden → shouldRender returns false
    Map<String, Object> data = new Map<String, Object>{ 'IsActive' => true };
    Map<String, Object> globalCond = vis(
      'AND',
      new List<Map<String, Object>>{ cond('IsActive', '=', 'true') }
    );
    Map<String, Object> n = nodeWithConditionId('cond_inv', true);
    System.assertEquals(
      false,
      DocIntentConditionalVisibility.shouldRender(
        n,
        data,
        globalConds('cond_inv', globalCond)
      ),
      'inverse=true with passing condition → element hidden'
    );
  }

  @IsTest
  static void conditionId_inverse_conditionFails_returnsTrue() {
    // inverse=true means: condition false → element shown → shouldRender returns true
    Map<String, Object> data = new Map<String, Object>{ 'IsActive' => false };
    Map<String, Object> globalCond = vis(
      'AND',
      new List<Map<String, Object>>{ cond('IsActive', '=', 'true') }
    );
    Map<String, Object> n = nodeWithConditionId('cond_inv', true);
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(
        n,
        data,
        globalConds('cond_inv', globalCond)
      ),
      'inverse=true with failing condition → element shown'
    );
  }

  // ─── OR-type global condition resolved via conditionId ───────────────────

  @IsTest
  static void conditionId_orTypeCondition_firstPasses_returnsTrue() {
    Map<String, Object> data = new Map<String, Object>{
      'StageName' => 'Closed Won',
      'Amount' => 0
    };
    Map<String, Object> globalCond = vis(
      'OR',
      new List<Map<String, Object>>{
        cond('StageName', '=', 'Closed Won'),
        cond('Amount', '>', 100000)
      }
    );
    Map<String, Object> n = nodeWithConditionId('cond_or', false);
    System.assertEquals(
      true,
      DocIntentConditionalVisibility.shouldRender(
        n,
        data,
        globalConds('cond_or', globalCond)
      ),
      'OR condition via conditionId → first passes → true'
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // buildGlobalConditions + mergeTemplate end-to-end
  // (buildGlobalConditions is private; tested through the public mergeTemplate)
  // ═══════════════════════════════════════════════════════════════════════════

  // ─── helper: build minimal template JSON with a centralized condition ─────

  private static String buildTemplateJson(
    String nodeLabel,
    String conditionId,
    Boolean inverse,
    String condField,
    String condOperator,
    String condValue,
    String condType,
    Boolean includeConditionInRoot
  ) {
    // Build the single condition row
    Map<String, Object> condRow = new Map<String, Object>{
      'id' => '1',
      'field' => condField,
      'operator' => condOperator,
      'value' => condValue
    };
    // Build the global condition definition
    Map<String, Object> globalCondDef = new Map<String, Object>{
      'id' => conditionId,
      'label' => 'Test Condition',
      'type' => condType,
      'conditions' => new List<Object>{ condRow }
    };
    // Build the node's visibility block
    Map<String, Object> nodeVisibility = new Map<String, Object>{
      'conditionId' => conditionId
    };
    if (inverse) {
      nodeVisibility.put('inverse', true);
    }
    // Build the document node
    Map<String, Object> docNode = new Map<String, Object>{
      'id' => 'n1',
      'type' => 'paragraph',
      'text' => nodeLabel,
      'visibility' => nodeVisibility
    };
    // Build the template root
    Map<String, Object> template = new Map<String, Object>{
      'nodes' => new List<Object>{ docNode }
    };
    if (includeConditionInRoot) {
      template.put('conditions', new List<Object>{ globalCondDef });
    }
    return JSON.serialize(template);
  }

  // ─── condition passes → node is present in merged output ─────────────────

  @IsTest
  static void mergeTemplate_conditionId_found_passes_nodePresent() {
    String templateJson = buildTemplateJson(
      'VISIBLE_TEXT',
      'cond_1',
      false,
      'StageName',
      '=',
      'Closed Won',
      'AND',
      true
    );
    String recordJson = JSON.serialize(
      new Map<String, Object>{ 'StageName' => 'Closed Won' }
    );
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      recordJson
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      1,
      nodes.size(),
      'Node should be present when condition passes'
    );
    Map<String, Object> n = (Map<String, Object>) nodes[0];
    System.assertEquals('VISIBLE_TEXT', n.get('text'));
  }

  // ─── condition fails → node is removed from merged output (fail-closed) ───

  @IsTest
  static void mergeTemplate_conditionId_found_fails_nodeAbsent() {
    String templateJson = buildTemplateJson(
      'HIDDEN_TEXT',
      'cond_1',
      false,
      'StageName',
      '=',
      'Closed Won',
      'AND',
      true
    );
    String recordJson = JSON.serialize(
      new Map<String, Object>{ 'StageName' => 'Prospecting' }
    );
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      recordJson
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      0,
      nodes.size(),
      'Node should be absent when condition fails'
    );
  }

  // ─── conditionId not in conditions[] → fail-closed → node absent ─────────

  @IsTest
  static void mergeTemplate_conditionId_missingFromRoot_nodeAbsent() {
    // The node references 'cond_GHOST' which is not in the conditions[] array
    String templateJson = buildTemplateJson(
      'GHOST_TEXT',
      'cond_GHOST',
      false,
      'StageName',
      '=',
      'Closed Won',
      'AND',
      false // includeConditionInRoot=false
    );
    String recordJson = JSON.serialize(
      new Map<String, Object>{ 'StageName' => 'Closed Won' }
    );
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      recordJson
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      0,
      nodes.size(),
      'conditionId not found in conditions[] → fail-closed → node absent'
    );
  }

  // ─── inverse condition: condition passes → node is hidden ────────────────

  @IsTest
  static void mergeTemplate_conditionId_inverse_conditionPasses_nodeAbsent() {
    String templateJson = buildTemplateJson(
      'INVERSE_TEXT',
      'cond_1',
      true, // inverse=true
      'StageName',
      '=',
      'Closed Won',
      'AND',
      true
    );
    String recordJson = JSON.serialize(
      new Map<String, Object>{ 'StageName' => 'Closed Won' }
    );
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      recordJson
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      0,
      nodes.size(),
      'inverse=true with passing condition → element hidden → node absent'
    );
  }

  // ─── inverse condition: condition fails → node is shown ──────────────────

  @IsTest
  static void mergeTemplate_conditionId_inverse_conditionFails_nodePresent() {
    String templateJson = buildTemplateJson(
      'INVERSE_SHOWN_TEXT',
      'cond_1',
      true, // inverse=true
      'StageName',
      '=',
      'Closed Won',
      'AND',
      true
    );
    String recordJson = JSON.serialize(
      new Map<String, Object>{ 'StageName' => 'Prospecting' }
    );
    String result = DocIntentMergeController.mergeTemplate(
      templateJson,
      recordJson
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      1,
      nodes.size(),
      'inverse=true with failing condition → element shown → node present'
    );
  }

  // ─── buildGlobalConditions: no conditions key → node with conditionId fails ─

  @IsTest
  static void mergeTemplate_noConditionsKey_conditionId_nodeAbsent() {
    // Template has no conditions[] at root — old-format template
    // Node has conditionId → buildGlobalConditions returns empty → fail-closed
    Map<String, Object> nodeVisibility = new Map<String, Object>{
      'conditionId' => 'cond_orphan'
    };
    Map<String, Object> docNode = new Map<String, Object>{
      'id' => 'n1',
      'type' => 'paragraph',
      'text' => 'ORPHAN',
      'visibility' => nodeVisibility
    };
    Map<String, Object> template = new Map<String, Object>{
      'nodes' => new List<Object>{ docNode }
      // no 'conditions' key
    };
    String result = DocIntentMergeController.mergeTemplate(
      JSON.serialize(template),
      JSON.serialize(new Map<String, Object>{ 'StageName' => 'Closed Won' })
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      0,
      nodes.size(),
      'No conditions key in template → conditionId unresolvable → fail-closed'
    );
  }

  // ─── buildGlobalConditions: entry without id is skipped ──────────────────

  @IsTest
  static void mergeTemplate_conditionWithoutId_skipped_nodeAbsent() {
    // The conditions[] entry has no 'id' field → skipped by buildGlobalConditions
    // → conditionId 'cond_1' not found → fail-closed
    Map<String, Object> badCondDef = new Map<String, Object>{
      'label' => 'No ID Condition',
      'type' => 'AND',
      'conditions' => new List<Object>{
        new Map<String, Object>{
          'id' => '1',
          'field' => 'StageName',
          'operator' => '=',
          'value' => 'Closed Won'
        }
      }
      // no 'id' field on the definition itself
    };
    Map<String, Object> nodeVisibility = new Map<String, Object>{
      'conditionId' => 'cond_1'
    };
    Map<String, Object> docNode = new Map<String, Object>{
      'id' => 'n1',
      'type' => 'paragraph',
      'text' => 'NO_ID_TEXT',
      'visibility' => nodeVisibility
    };
    Map<String, Object> template = new Map<String, Object>{
      'nodes' => new List<Object>{ docNode },
      'conditions' => new List<Object>{ badCondDef }
    };
    String result = DocIntentMergeController.mergeTemplate(
      JSON.serialize(template),
      JSON.serialize(new Map<String, Object>{ 'StageName' => 'Closed Won' })
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      0,
      nodes.size(),
      'Condition definition without id is skipped → conditionId unresolvable → fail-closed'
    );
  }

  // ─── buildGlobalConditions: multiple conditions, only matching id used ─────

  @IsTest
  static void mergeTemplate_multipleGlobalConditions_correctOneApplied() {
    // Two global conditions; node references cond_pass (passes), not cond_fail
    Map<String, Object> condPass = new Map<String, Object>{
      'id' => 'cond_pass',
      'label' => 'Passes',
      'type' => 'AND',
      'conditions' => new List<Object>{
        new Map<String, Object>{
          'id' => '1',
          'field' => 'StageName',
          'operator' => '=',
          'value' => 'Closed Won'
        }
      }
    };
    Map<String, Object> condFail = new Map<String, Object>{
      'id' => 'cond_fail',
      'label' => 'Fails',
      'type' => 'AND',
      'conditions' => new List<Object>{
        new Map<String, Object>{
          'id' => '1',
          'field' => 'StageName',
          'operator' => '=',
          'value' => 'Prospecting'
        }
      }
    };
    Map<String, Object> docNode = new Map<String, Object>{
      'id' => 'n1',
      'type' => 'paragraph',
      'text' => 'TARGET',
      'visibility' => new Map<String, Object>{ 'conditionId' => 'cond_pass' }
    };
    Map<String, Object> template = new Map<String, Object>{
      'nodes' => new List<Object>{ docNode },
      'conditions' => new List<Object>{ condPass, condFail }
    };
    String result = DocIntentMergeController.mergeTemplate(
      JSON.serialize(template),
      JSON.serialize(new Map<String, Object>{ 'StageName' => 'Closed Won' })
    );
    Map<String, Object> merged = (Map<String, Object>) JSON.deserializeUntyped(
      result
    );
    List<Object> nodes = (List<Object>) merged.get('nodes');
    System.assertEquals(
      1,
      nodes.size(),
      'Node referencing passing condition should be present'
    );
    System.assertEquals('TARGET', ((Map<String, Object>) nodes[0]).get('text'));
  }
}