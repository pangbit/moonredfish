///|
test "action info preserves reported metadata without applying constraints" {
  let parameter : Json = {
    "Name": "Example",
    "DataType": "FutureType",
    "DefaultValue": "{not parsed}",
    "AllowablePattern": "[not compiled",
    "AllowableNumbers": ["1:10:2", "PT1S:PT5S"],
    "AllowableValues": ["B", "A", "B"],
    "AllowableValueDescriptions": ["second"],
    "Required": true,
    "NoDefaultValue": true,
    "MaximumValue": 42,
    "Oem": { "Synthetic": true },
  }
  let resource = @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", {
    "Parameters": [parameter],
  })
  let info = resource.action_info()
  let p = info.parameters.value().unwrap()[0]
  assert_eq(info.resource.json, resource.json)
  assert_eq(p.json, parameter)
  assert_eq(p.default_value.value(), Some("{not parsed}"))
  assert_eq(p.allowable_pattern.value(), Some("[not compiled"))
  assert_eq(p.allowable_numbers.value(), Some(["1:10:2", "PT1S:PT5S"]))
  assert_eq(
    info.param_values("Example", "FutureType").value(),
    Some(["B", "A", "B"]),
  )
}

///|
test "action info numeric pointers retain signed 64 bit wire values and null" {
  let raw = @json.parse(
    "{\"Parameters\":[{\"ArraySizeMaximum\":9223372036854775807,\"ArraySizeMinimum\":-9223372036854775808,\"MaximumValue\":0.125,\"MinimumValue\":null}]}",
    preserve_number_repr=true,
  )
  let parameter = @moonredfish.parse_resource(
      "/redfish/v1/ActionInfo/demo", raw,
    ).action_info().parameters
    .value()
    .unwrap()[0]
  assert_eq(parameter.array_size_maximum.value(), Some(9223372036854775807L))
  assert_eq(parameter.array_size_minimum.value(), Some(-9223372036854775808L))
  assert_eq(parameter.maximum_value.value(), Some(0.125))
  assert_true(parameter.minimum_value is Null)
  for token in ["1.0", "1e3", "9223372036854775808", "-9223372036854775809"] {
    let invalid = @json.parse(
      "{\"Parameters\":[{\"ArraySizeMaximum\":" + token + "}]}",
      preserve_number_repr=true,
    )
    try
      ignore(
        @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", invalid).action_info(),
      )
    catch {
      @moonredfish.InvalidResponse(_) => ()
      _ => fail("unexpected error")
    } noraise {
      _ => fail("expected Go integer lexical/range error")
    }
  }
}

///|
test "action info query follows first matching name and type including wildcard" {
  let info = @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", {
    "Parameters": [
      {
        "Name": "Mode",
        "DataType": "Number",
        "AllowableValues": ["wrong-type"],
      },
      { "Name": "Mode", "DataType": "", "AllowableValues": [] },
      { "Name": "Mode", "DataType": "String", "AllowableValues": ["later"] },
    ],
  }).action_info()
  assert_eq(info.param_values("Mode", "String").value(), Some([]))
  let missing = @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", {
    "Parameters": [{ "Name": "Mode" }],
  }).action_info()
  assert_true(missing.param_values("Mode", "String") is Null)
  let null = @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", {
    "Parameters": [{ "Name": "Mode", "AllowableValues": null }],
  }).action_info()
  assert_true(null.param_values("Mode", "String") is Null)
  assert_true(
    try {
      ignore(info.param_values("mode", "String"))
      false
    } catch {
      @moonredfish.ParameterNotFound => true
      _ => false
    },
  )
}

///|
test "action info maps missing and null parameters to nil and rejects wrong types" {
  assert_true(
    @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", {}).action_info().parameters
    is Null,
  )
  assert_true(
    @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", {
      "Parameters": null,
    }).action_info().parameters
    is Null,
  )
  for
    raw in (
      [
        { "Parameters": {} },
        { "Parameters": [true] },
        { "Parameters": [{ "Required": "true" }] },
        { "Parameters": [{ "AllowableValues": [true] }] },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", raw).action_info(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
test "action info decodes Go zero structs and nullable string slices with raw input" {
  let info = @moonredfish.parse_resource("/redfish/v1/ActionInfo/demo", {
    "Parameters": [
      null,
      {
        "Name": null,
        "DataType": null,
        "Required": null,
        "AllowableNumbers": [null, "1:10"],
        "AllowableValueDescriptions": [],
      },
    ],
  }).action_info()
  let parameters = info.parameters.value().unwrap()
  assert_eq(parameters.length(), 2)
  assert_true(parameters[0].json is Null)
  for parameter in parameters {
    assert_eq(parameter.name.value(), Some(""))
    assert_eq(parameter.data_type.value(), Some(""))
    assert_eq(parameter.default_value.value(), Some(""))
    assert_eq(parameter.object_data_type.value(), Some(""))
    assert_eq(parameter.allowable_pattern.value(), Some(""))
    assert_eq(parameter.no_default_value.value(), Some(false))
    assert_eq(parameter.required.value(), Some(false))
    assert_true(parameter.array_size_maximum is Null)
    assert_true(parameter.minimum_value is Null)
    assert_true(parameter.allowable_values is Null)
  }
  assert_true(parameters[0].allowable_numbers is Null)
  assert_eq(parameters[1].allowable_numbers.value(), Some(["", "1:10"]))
  assert_eq(parameters[1].allowable_value_descriptions.value(), Some([]))
  assert_true(info.param_values("", "String") is Null)
}
