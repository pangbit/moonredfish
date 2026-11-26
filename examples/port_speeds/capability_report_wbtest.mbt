///|
test "port report keeps duplicate technologies and configured pairs in their original rows" {
  let body : Json = {
    "Width": 8,
    "CurrentSpeedGbps": 25,
    "Id": "unused",
    "OEMNote": "omit",
    "LinkConfiguration": [
      {
        "LinkNetworkTechnology": "Ethernet",
        "AutoSpeedNegotiationEnabled": false,
        "CapableLinkSpeedGbps": [2.5, null],
        "ConfiguredNetworkLinks": [
          null,
          {
            "ConfiguredLinkSpeedGbps": 2.5,
            "ConfiguredWidth": 4,
            "OEMNote": "omit",
          },
        ],
      },
      null,
      {
        "LinkNetworkTechnology": "Ethernet",
        "AutoSpeedNegotiationCapable": null,
        "ConfiguredNetworkLinks": [],
      },
    ],
  }
  let report = port_capabilities_json(
    @moonredfish.parse_resource("/redfish/v1/Ports/demo", body).port(),
  )
  let expected : Json = {
    "schema_version": 1,
    "port": {
      "Width": 8,
      "CurrentSpeedGbps": 25,
      "LinkConfiguration": [
        {
          "LinkNetworkTechnology": "Ethernet",
          "AutoSpeedNegotiationEnabled": false,
          "CapableLinkSpeedGbps": [2.5, null],
          "ConfiguredNetworkLinks": [
            null,
            { "ConfiguredLinkSpeedGbps": 2.5, "ConfiguredWidth": 4 },
          ],
        },
        null,
        {
          "LinkNetworkTechnology": "Ethernet",
          "AutoSpeedNegotiationCapable": null,
          "ConfiguredNetworkLinks": [],
        },
      ],
    },
  }
  assert_eq(report, expected)
}

///|
test "port report retains outer missing null and empty configurations" {
  for
    fields in (
      [{}, { "LinkConfiguration": null }, { "LinkConfiguration": [] }] :
      Array[Json]) {
    let port = @moonredfish.parse_resource("/redfish/v1/Ports/demo", fields).port()
    assert_eq(port_capabilities_json(port), {
      "schema_version": 1,
      "port": fields,
    })
  }
}
