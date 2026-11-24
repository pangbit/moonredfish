///|
/// Reported action parameter metadata; does not validate or construct action payloads.
pub struct ActionInfoParameter {
  json : Json
  name : Field[String]
  data_type : Field[String]
  default_value : Field[String]
  object_data_type : Field[String]
  allowable_pattern : Field[String]
  allowable_numbers : Field[Array[String]]
  allowable_value_descriptions : Field[Array[String]]
  allowable_values : Field[Array[String]]
  no_default_value : Field[Bool]
  required : Field[Bool]
  array_size_maximum : Field[Int64]
  array_size_minimum : Field[Int64]
  maximum_value : Field[Double]
  minimum_value : Field[Double]
}

///|
fn parse_action_info_parameter(
  json : Json,
) -> ActionInfoParameter raise RedfishError {
  // A null element in Go's []ActionInfoParameter is a zero-valued struct.
  let fields : Json = if json is Null { {} } else { json }
  require_object(fields)
  {
    json,
    name: model_string(fields, "Name"),
    data_type: model_string(fields, "DataType"),
    default_value: model_string(fields, "DefaultValue"),
    object_data_type: model_string(fields, "ObjectDataType"),
    allowable_pattern: model_string(fields, "AllowablePattern"),
    allowable_numbers: model_strings(fields, "AllowableNumbers"),
    allowable_value_descriptions: model_strings(
      fields, "AllowableValueDescriptions",
    ),
    allowable_values: model_strings(fields, "AllowableValues"),
    no_default_value: model_bool(fields, "NoDefaultValue"),
    required: model_bool(fields, "Required"),
    array_size_maximum: model_optional(
      read_field(fields, "ArraySizeMaximum", model_integer),
    ),
    array_size_minimum: model_optional(
      read_field(fields, "ArraySizeMinimum", model_integer),
    ),
    maximum_value: model_optional(
      read_field(fields, "MaximumValue", number_value),
    ),
    minimum_value: model_optional(
      read_field(fields, "MinimumValue", number_value),
    ),
  }
}

///|
pub struct ActionInfo {
  resource : Resource
  parameters : Field[Array[ActionInfoParameter]]
}

///|
pub fn Resource::action_info(self : Resource) -> ActionInfo raise RedfishError {
  {
    resource: self,
    parameters: model_optional(
      read_array(self.json, "Parameters", parse_action_info_parameter),
    ),
  }
}

///|
/// First matching name/type; an empty decoded type acts as a wildcard.
/// Returns that parameter's values, including Null for a Go nil slice.
pub fn ActionInfo::param_values(
  self : ActionInfo,
  name : String,
  data_type : String,
) -> Field[Array[String]] raise RedfishError {
  if self.parameters is Value(parameters) {
    for parameter in parameters {
      let reported_type = parameter.data_type.value().unwrap_or("")
      if parameter.name.value().unwrap_or("") == name &&
        (reported_type.is_empty() || reported_type == data_type) {
        return parameter.allowable_values
      }
    }
  }
  raise ParameterNotFound
}
