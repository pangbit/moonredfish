///|
test "function report keeps capacity fields with their reporting protocols and directions" {
  let body : Json = {
    "VirtualFunctionsEnabled": false,
    "MaxVirtualFunctions": 0,
    "VirtualFunctionAllocation": 3,
    "NetDevFuncCapabilities": ["Ethernet", null, "Future"],
    "Ethernet": {
      "MTUSize": 1500,
      "AdditionalProtocols": ["X", "X"],
      "Ignored": "omit",
    },
    "InfiniBand": { "MTUSize": 2048, "SupportedMTUSizes": [4096, null, 1024] },
    "Limits": [
      { "Direction": "Egress", "BurstBytesPerSecond": 0 },
      null,
      { "Direction": "Egress", "SustainedPacketsPerSecond": null },
    ],
    "MTUSizeMaximum": 8000,
    "DeviceEnabled": true,
  }
  let device = @moonredfish.parse_resource("/redfish/v1/example", body).network_device_function()
  let expected : Json = {
    "schema_version": 1,
    "network_device_function": {
      "VirtualFunctionsEnabled": false,
      "MaxVirtualFunctions": 0,
      "VirtualFunctionAllocation": 3,
      "NetDevFuncCapabilities": ["Ethernet", null, "Future"],
      "Ethernet": { "MTUSize": 1500, "AdditionalProtocols": ["X", "X"] },
      "InfiniBand": { "MTUSize": 2048, "SupportedMTUSizes": [4096, null, 1024] },
      "Limits": [
        { "Direction": "Egress", "BurstBytesPerSecond": 0 },
        null,
        { "Direction": "Egress", "SustainedPacketsPerSecond": null },
      ],
    },
  }
  assert_eq(function_capabilities_json(device), expected)
}

///|
test "function report retains absent null and empty containers" {
  let cases : Array[Json] = [
    {},
    { "Ethernet": null, "InfiniBand": {}, "Limits": [] },
    { "Ethernet": {}, "InfiniBand": null, "Limits": null },
    {
      "Ethernet": { "AdditionalProtocols": [] },
      "InfiniBand": { "MTUSize": null },
      "Limits": [{}],
    },
  ]
  for fields in cases {
    let device = @moonredfish.parse_resource("/redfish/v1/example", fields).network_device_function()
    assert_eq(function_capabilities_json(device), {
      "schema_version": 1,
      "network_device_function": fields,
    })
  }
}
