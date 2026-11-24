///|
async test "adapter Ports requires the advertised Redfish collection link" {
  let client = @moonredfish.Client::new("https://127.0.0.1")
  let adapter = @moonredfish.parse_resource(
    "/redfish/v1/Chassis/Synthetic/NetworkAdapters/1",
    {
      "Ports": {
        "href": "/redfish/v1/Chassis/Synthetic/NetworkAdapters/1/Ports",
      },
    },
  ).network_adapter()
  try adapter.ports(client) catch {
    @moonredfish.InvalidResponse(_) => ()
    error => raise error
  } noraise {
    _ => fail("expected a collection link with an @odata.id")
  }
}
