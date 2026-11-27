///|
/// GoFish scalar fields use the Go zero value for an absent or null property.
/// Raw presence remains available in Resource.json.
fn model_string(json : Json, key : String) -> Field[String] raise RedfishError {
  Value(read_field(json, key, string_value).value().unwrap_or(""))
}

///|
fn model_bool(json : Json, key : String) -> Field[Bool] raise RedfishError {
  Value(read_field(json, key, bool_value).value().unwrap_or(false))
}

///|
/// Null represents a Go nil slice; an empty array remains Value([]).
fn model_strings(
  json : Json,
  key : String,
) -> Field[Array[String]] raise RedfishError {
  match
    read_array(json, key, value => {
      if value is Null {
        ""
      } else {
        string_value(value)
      }
    }) {
    Missing | Null => Null
    Value(items) => Value(items)
  }
}

///|
fn model_object(json : Json, key : String) -> Json raise RedfishError {
  read_field(json, key, object_value).value().unwrap_or({})
}

///|
/// The fixed 64-bit Go reference uses *int. Preserve integer wire spelling and range.
fn model_integer(value : Json) -> Int64 raise RedfishError {
  guard value is Number(number, repr~) && number.is_finite() else {
    raise InvalidResponse("expected integer")
  }
  if repr is Some(text) {
    return @string.parse_int64(text) catch {
      _ => raise InvalidResponse("expected signed 64-bit integer")
    }
  }
  guard number >= -9223372036854775808.0 && number < 9223372036854775808.0 else {
    raise InvalidResponse("expected signed 64-bit integer")
  }
  let integer = number.to_int64()
  guard integer.to_double() == number else {
    raise InvalidResponse("expected integer")
  }
  integer
}

///|
/// Reads a byte count without accepting a rounded large number as exact.
fn exact_capacity_byte_count(value : Json) -> Int64 raise RedfishError {
  if value is Number(number, repr=None) && number >= 9007199254740992.0 {
    raise InvalidResponse("large capacity requires the original JSON integer")
  }
  let amount = model_integer(value)
  guard amount >= 0L else {
    raise InvalidResponse("expected nonnegative capacity")
  }
  amount
}

///|
fn[T] model_optional(value : Field[T]) -> Field[T] {
  match value {
    Missing | Null => Null
    Value(value) => Value(value)
  }
}

///|
/// The fixed Go reference uses 64-bit uint. Parse preserved JSON integer spelling.
fn model_unsigned(value : Json) -> UInt64 raise RedfishError {
  guard value is Number(number, repr~) && number.is_finite() else {
    raise InvalidResponse("expected unsigned integer")
  }
  if repr is Some(text) {
    return @string.parse_uint64(text, radix=10) catch {
      _ => raise InvalidResponse("expected unsigned 64-bit integer")
    }
  }
  guard number >= 0.0 && number < 18446744073709551616.0 else {
    raise InvalidResponse("expected unsigned 64-bit integer")
  }
  let integer = number.to_uint64()
  guard integer.to_double() == number else {
    raise InvalidResponse("expected unsigned integer")
  }
  integer
}

///|
fn model_uint(json : Json, key : String) -> Field[UInt64] raise RedfishError {
  Value(read_field(json, key, model_unsigned).value().unwrap_or(0UL))
}
