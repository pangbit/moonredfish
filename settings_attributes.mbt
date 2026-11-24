///|
/// A non-number was supplied to Float64 or Int. The raw value is not retained in the error.
pub suberror SettingsAttributeError {
  ExpectedNumber(String)
}

///|
/// String-keyed settings attributes with GoFish-compatible scalar and container helpers.
pub struct SettingsAttributes {
  priv values : Map[String, Json]
}

///|
fn format_exponent(exponent : Int32) -> String {
  let sign = if exponent < 0 { "-" } else { "+" }
  let absolute = exponent.abs()
  let digits = absolute.to_string()
  sign + (if absolute < 10 { "0" + digits } else { digits })
}

///|
fn scientific_parts(raw : String) -> (String, Int32) {
  let negative = raw.has_prefix("-")
  let body = if negative { raw[1:] } else { raw[:] }
  let mut point = body.length()
  let mut first_nonzero = -1
  let mut first_digit = -1
  let mut digit_index = 0
  let digits = StringBuilder()
  for i in 0..<body.length() {
    let c = body.get_char(i).unwrap()
    if c == '.' {
      point = i
    } else {
      if c != '0' && first_nonzero < 0 {
        first_nonzero = i
        first_digit = digit_index
      }
      digits.write_char(c)
      digit_index += 1
    }
  }
  let exponent = if first_nonzero < point {
    point - first_nonzero - 1
  } else {
    point - first_nonzero
  }
  let all_digits = digits.to_string()
  let significant = all_digits[first_digit:]
  let mut end = significant.length()
  while end > 1 && significant.get_char(end - 1) == Some('0') {
    end -= 1
  }
  let significant = significant[:end]
  let mantissa = if significant.length() == 1 {
    significant.to_owned()
  } else {
    significant[0:1].to_owned() + "." + significant[1:].to_owned()
  }
  ((if negative { "-" } else { "" }) + mantissa, exponent)
}

///|
// Go fmt %v uses FormatFloat('g', -1, 64), including exponent thresholds.
fn format_go_float(value : Double) -> String {
  if value.is_nan() {
    return "NaN"
  }
  if value == @double.infinity {
    return "+Inf"
  }
  if value == @double.neg_infinity {
    return "-Inf"
  }
  if value == 0.0 {
    return if 1.0 / value == @double.neg_infinity { "-0" } else { "0" }
  }
  let raw = value.to_string()
  match raw.find("e") {
    Some(index) => {
      let exponent = @string.parse_int(raw[index + 1:].to_owned()) catch {
        _ => abort("invalid double exponent")
      }
      raw[:index].to_owned() + "e" + format_exponent(exponent)
    }
    None => {
      let (mantissa, exponent) = scientific_parts(raw)
      if exponent >= 6 || exponent < -4 {
        mantissa + "e" + format_exponent(exponent)
      } else {
        raw
      }
    }
  }
}

///|
fn compare_utf8(a : String, b : String) -> Int32 {
  let left = @utf8.encode(a)
  let right = @utf8.encode(b)
  let common = if left.length() < right.length() {
    left.length()
  } else {
    right.length()
  }
  for i in 0..<common {
    if left[i] != right[i] {
      return left[i].to_int() - right[i].to_int()
    }
  }
  left.length() - right.length()
}

///|
fn format_json_value(value : Json) -> String {
  match value {
    Null => "<nil>"
    True => "true"
    False => "false"
    String(value) => value
    Number(value, ..) => format_go_float(value)
    Array(items) => "[" + items.map(format_json_value).join(" ") + "]"
    Object(fields) => {
      let keys = []
      for key, _ in fields {
        keys.push(key)
      }
      for i in 1..<keys.length() {
        let mut j = i
        while j > 0 && compare_utf8(keys[j], keys[j - 1]) < 0 {
          let current = keys[j]
          keys[j] = keys[j - 1]
          keys[j - 1] = current
          j -= 1
        }
      }
      let entries = keys.map(key => {
        let value = fields.get(key).unwrap()
        key + ":" + format_json_value(value)
      })
      "map[" + entries.join(" ") + "]"
    }
  }
}

///|
/// Creates attributes from a JSON object without applying any setting.
///
/// ```mbt check
/// test {
///   let attributes = @moonredfish.SettingsAttributes::from_json({
///     "Enabled": true,
///     "Ratio": 1.5,
///     "Nested": { "b": 1, "a": [true, null] },
///   })
///   assert_eq(attributes.string("Enabled"), "true")
///   assert_eq(attributes.float64("Ratio"), 1.5)
///   assert_eq(attributes.int("Ratio"), 1L)
///   assert_eq(attributes.string("Nested"), "map[a:[true <nil>] b:1]")
///   assert_true(attributes.bool("Enabled"))
///   assert_eq(attributes.string("Missing"), "")
/// }
/// ```
pub fn SettingsAttributes::from_json(
  value : Json,
) -> SettingsAttributes raise RedfishError {
  guard value is Object(fields) else {
    raise InvalidResponse("expected settings attributes object")
  }
  { values: fields, }
}

///|
/// Returns Go fmt's %v representation, or an empty string for an absent key.
pub fn SettingsAttributes::string(
  self : SettingsAttributes,
  name : String,
) -> String {
  match self.values.get(name) {
    None => ""
    Some(value) => format_json_value(value)
  }
}

///|
/// Returns a numeric value, zero for an absent key, or ExpectedNumber otherwise.
pub fn SettingsAttributes::float64(
  self : SettingsAttributes,
  name : String,
) -> Double raise SettingsAttributeError {
  match self.values.get(name) {
    None => 0.0
    Some(Number(value, ..)) => value
    Some(_) => raise ExpectedNumber(name)
  }
}

///|
fn go_int64(value : Double) -> Int64 {
  if @async.platform is Linux &&
    (
      value.is_nan() ||
      value.is_inf() ||
      value >= 9223372036854775808.0 ||
      value < -9223372036854775808.0
    ) {
    -9223372036854775808L
  } else {
    value.to_int64()
  }
}

///|
/// Converts with the measured Go behavior on each supported host platform.
pub fn SettingsAttributes::int(
  self : SettingsAttributes,
  name : String,
) -> Int64 raise SettingsAttributeError {
  go_int64(self.float64(name))
}

///|
/// Accepts true, 1 and enabled case-insensitively, as in the reference helper.
pub fn SettingsAttributes::bool(
  self : SettingsAttributes,
  name : String,
) -> Bool {
  let value = self.string(name).to_lower()
  value == "true" || value == "1" || value == "enabled"
}
