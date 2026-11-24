///|
fn action_double_json(field : @moonredfish.Field[Double]) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(value) =>
      {
        "state": "value",
        "value": @json.to_json(value),
        "bits": @json.to_json(value.reinterpret_as_uint64().to_string()),
      }
  }
}

///|
fn action_integer_json(field : @moonredfish.Field[Int64]) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(value) =>
      {
        "state": "value",
        "value": Json::number(value.to_double(), repr=value.to_string()),
      }
  }
}

///|
fn action_strings(field : @moonredfish.Field[Array[String]]) -> Json {
  match field {
    Missing => { "state": "missing" }
    Null => { "state": "nil" }
    Value(values) => { "state": "value", "value": @json.to_json(values) }
  }
}

///|
fn action_parameter_json(p : @moonredfish.ActionInfoParameter) -> Json {
  {
    "Name": parity_value(p.name),
    "DataType": parity_value(p.data_type),
    "DefaultValue": parity_value(p.default_value),
    "ObjectDataType": parity_value(p.object_data_type),
    "AllowablePattern": parity_value(p.allowable_pattern),
    "AllowableNumbers": action_strings(p.allowable_numbers),
    "AllowableValueDescriptions": action_strings(p.allowable_value_descriptions),
    "AllowableValues": action_strings(p.allowable_values),
    "NoDefaultValue": parity_value(p.no_default_value),
    "Required": parity_value(p.required),
    "ArraySizeMaximum": action_integer_json(p.array_size_maximum),
    "ArraySizeMinimum": action_integer_json(p.array_size_minimum),
    "MaximumValue": action_double_json(p.maximum_value),
    "MinimumValue": action_double_json(p.minimum_value),
  }
}

///|
fn action_info_json(info : @moonredfish.ActionInfo) -> Json {
  {
    "uri": @json.to_json(info.resource.uri),
    "id": optional(info.resource.id),
    "fields": {
      "Parameters": match info.parameters {
        Missing => { "state": "missing" }
        Null => { "state": "nil" }
        Value(parameters) =>
          {
            "state": "value",
            "value": @json.to_json(parameters.map(action_parameter_json)),
          }
      },
    },
  }
}

///|
fn action_info_result(
  info : @moonredfish.Field[@moonredfish.ActionInfo],
) -> Json {
  match info {
    Missing => { "state": "missing" }
    Null => { "state": "null" }
    Value(info) => { "state": "value", "value": action_info_json(info) }
  }
}

///|
async fn action_info_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/ActionInfoTests").json
    is { "Cases": Array(cases), .. } else {
    fail("invalid action info manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is {
        "ID": String(id),
        "URI": String(uri),
        "Kind": String(kind),
        "Name": String(name),
        "Type": String(data_type),
        "Action": String(action),
        ..
      } else {
      fail("invalid action info case")
    }
    out[id] = try {
      let owner = c.get(uri)
      let result = match kind {
        "info" => action_info_json(owner.action_info())
        "query" =>
          action_strings(owner.action_info().param_values(name, data_type))
        "system_reset" | "manager_reset" | "insert_info" =>
          action_info_result(c.action_info(owner, action))
        _ => fail("invalid action info operation")
      }
      { "ok": true, "error": "", "value": result }
    } catch {
      @moonredfish.ActionInfoNotSupported =>
        { "ok": false, "error": "unsupported", "value": @json.null }
      @moonredfish.ParameterNotFound =>
        { "ok": false, "error": "parameter_not_found", "value": @json.null }
      @moonredfish.InvalidResponse(_) =>
        { "ok": false, "error": "invalid_response", "value": @json.null }
      @moonredfish.InvalidPath =>
        { "ok": false, "error": "invalid_path", "value": @json.null }
      @moonredfish.DetailedHttpStatus(_) =>
        { "ok": false, "error": "http", "value": @json.null }
      _ => fail("unexpected action info fixture error")
    }
  }
  { "cases": @json.to_json(out) }
}
