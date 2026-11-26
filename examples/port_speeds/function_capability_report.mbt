///|
fn function_limit_json(limit : @moonredfish.NetworkDeviceFunctionLimit) -> Json {
  let fields = Map([])
  put_reported(fields, "Direction", limit.direction, Json::string)
  put_reported(
    fields,
    "BurstBytesPerSecond",
    limit.burst_bytes_per_second,
    integer_json,
  )
  put_reported(
    fields,
    "BurstPacketsPerSecond",
    limit.burst_packets_per_second,
    integer_json,
  )
  put_reported(
    fields,
    "SustainedBytesPerSecond",
    limit.sustained_bytes_per_second,
    integer_json,
  )
  put_reported(
    fields,
    "SustainedPacketsPerSecond",
    limit.sustained_packets_per_second,
    integer_json,
  )
  Json::object(fields)
}

///|
fn function_capabilities_json(
  device : @moonredfish.NetworkDeviceFunction,
) -> Json raise {
  check_report_resource(
    device.resource,
    "NetworkDeviceFunction",
    "network function",
  )
  let fields = Map([])
  put_reported(
    fields,
    "VirtualFunctionsEnabled",
    device.virtual_functions_enabled,
    Json::boolean,
  )
  put_reported(
    fields,
    "MaxVirtualFunctions",
    device.max_virtual_functions,
    integer_json,
  )
  put_reported(
    fields,
    "VirtualFunctionAllocation",
    device.virtual_function_allocation(),
    integer_json,
  )
  put_reported(fields, "NetDevFuncCapabilities", device.capabilities, vs => {
    nullable_array(vs, Json::string)
  })
  let additional = device.ethernet_additional_protocols()
  put_reported(fields, "Ethernet", device.ethernet_mtu(), eth => {
    let data = Map([])
    put_reported(data, "MTUSize", eth.mtu_size_bytes, integer_json)
    put_reported(
      data,
      "MTUSizeMaximum",
      eth.mtu_size_maximum_bytes,
      integer_json,
    )
    put_reported(data, "AdditionalProtocols", additional, vs => {
      nullable_array(vs, Json::string)
    })
    Json::object(data)
  })
  put_reported(fields, "InfiniBand", device.infiniband_mtu(), ib => {
    let data = Map([])
    put_reported(data, "MTUSize", ib.mtu_size_bytes, integer_json)
    put_reported(data, "SupportedMTUSizes", ib.supported_mtu_sizes_bytes, vs => {
      nullable_array(vs, integer_json)
    })
    Json::object(data)
  })
  put_reported(fields, "Limits", device.limits(), vs => {
    nullable_array(vs, function_limit_json)
  })
  { "schema_version": 1, "network_device_function": Json::object(fields) }
}
