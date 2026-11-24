///|
fn expected_positive_overflow() -> Int64 {
  if @async.platform is Linux {
    -9223372036854775808L
  } else {
    9223372036854775807L
  }
}

///|
test "settings attributes format scalars arrays maps and Go float exponents" {
  let attributes = @moonredfish.SettingsAttributes::from_json({
    "missingText": "present",
    "text": "Enabled",
    "true": true,
    "false": false,
    "null": null,
    "integer": 1,
    "fraction": 1.5,
    "fixed": 100000,
    "exponent": 1000000,
    "large": 1.0e20,
    "small": 0.00001,
    "smaller": 0.000001,
    "safe": 9007199254740991,
    "short": 1.2345678901234567,
    "subnormalBoundary": 2.2250738585072014e-308,
    "max": 1.7976931348623157e308,
    "array": ["a", 1, true, null, [2, "x"]],
    "map": { "z": 1, "a": "x", "nested": { "b": true } },
    "emptyArray": [],
    "emptyMap": {},
  })
  assert_eq(attributes.string("missing"), "")
  assert_eq(attributes.string("text"), "Enabled")
  assert_eq(attributes.string("true"), "true")
  assert_eq(attributes.string("false"), "false")
  assert_eq(attributes.string("null"), "<nil>")
  assert_eq(attributes.string("integer"), "1")
  assert_eq(attributes.string("fraction"), "1.5")
  assert_eq(attributes.string("fixed"), "100000")
  assert_eq(attributes.string("exponent"), "1e+06")
  assert_eq(attributes.string("large"), "1e+20")
  assert_eq(attributes.string("small"), "1e-05")
  assert_eq(attributes.string("smaller"), "1e-06")
  assert_eq(attributes.string("safe"), "9.007199254740991e+15")
  assert_eq(attributes.string("short"), "1.2345678901234567")
  assert_eq(attributes.string("subnormalBoundary"), "2.2250738585072014e-308")
  assert_eq(attributes.string("max"), "1.7976931348623157e+308")
  assert_eq(attributes.string("array"), "[a 1 true <nil> [2 x]]")
  assert_eq(attributes.string("map"), "map[a:x nested:map[b:true] z:1]")
  assert_eq(attributes.string("emptyArray"), "[]")
  assert_eq(attributes.string("emptyMap"), "map[]")
  assert_eq(
    @moonredfish.SettingsAttributes::from_json({ "zero": @json.parse("-0") }).string(
      "zero",
    ),
    "-0",
  )
}

///|
test "settings attributes numeric conversion overflow and type errors" {
  let attributes = @moonredfish.SettingsAttributes::from_json({
    "fraction": 1.9,
    "negativeFraction": -1.9,
    "large": 1.0e20,
    "negativeLarge": -1.0e20,
    "text": "1",
    "null": null,
    "array": [],
  })
  assert_eq(attributes.float64("missing"), 0.0)
  assert_eq(attributes.int("missing"), 0L)
  assert_eq(attributes.float64("fraction"), 1.9)
  assert_eq(attributes.int("fraction"), 1L)
  assert_eq(attributes.int("negativeFraction"), -1L)
  assert_eq(attributes.int("large"), expected_positive_overflow())
  assert_eq(attributes.int("negativeLarge"), -9223372036854775808L)
  for name in ["text", "null", "array"] {
    for
      decode in [
        fn() raise { ignore(attributes.float64(name)) },
        fn() raise { ignore(attributes.int(name)) },
      ] {
      assert_true(
        try {
          decode()
          false
        } catch {
          @moonredfish.ExpectedNumber(_) => true
          _ => false
        },
      )
    }
  }
}

///|
test "settings attributes bool uses reference tokens without trimming" {
  let attributes = @moonredfish.SettingsAttributes::from_json({
    "upper": "TRUE",
    "mixed": "TrUe",
    "enabled": "ENABLED",
    "oneText": "1",
    "oneNumber": 1,
    "zero": 0,
    "space": " true",
    "other": "yes",
    "null": null,
  })
  for name in ["upper", "mixed", "enabled", "oneText", "oneNumber"] {
    assert_true(attributes.bool(name))
  }
  for name in ["missing", "zero", "space", "other", "null"] {
    assert_false(attributes.bool(name))
  }
  assert_true(
    try {
      ignore(@moonredfish.SettingsAttributes::from_json([]))
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
}
