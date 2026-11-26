///|
fn[T] put_reported(
  fields : Map[String, Json],
  key : String,
  field : @moonredfish.Field[T],
  encode : (T) -> Json,
) -> Unit {
  match field {
    Missing => ()
    Null => fields[key] = Json::null()
    Value(value) => fields[key] = encode(value)
  }
}

///|
fn[T] nullable_array(
  items : Array[@moonredfish.Field[T]],
  encode : (T) -> Json,
) -> Json {
  Json::array(
    items.map(item => {
      match item {
        Value(value) => encode(value)
        _ => Json::null()
      }
    }),
  )
}

///|
fn integer_json(value : Int64) -> Json {
  Json::number(value.to_double(), repr=value.to_string())
}

///|
fn pair_json(pair : @moonredfish.ConfiguredNetworkLink) -> Json {
  let fields = Map([])
  put_reported(fields, "ConfiguredLinkSpeedGbps", pair.speed_gbps_per_lane, v => {
    Json::number(v)
  })
  put_reported(fields, "ConfiguredWidth", pair.configured_width, integer_json)
  Json::object(fields)
}

///|
fn check_report_resource(
  resource : @moonredfish.Resource,
  kind : String,
  label : String,
) -> Unit raise {
  if resource.json is { "error": Object(_), .. } {
    fail("selected \{label} has a saved error response")
  }
  if resource.resource_type is Some(reported) &&
    !(reported.has_prefix("#" + kind + ".") && reported.has_suffix("." + kind)) {
    fail("selected resource is not a \{kind}")
  }
}

///|
fn port_capabilities_json(port : @moonredfish.Port) -> Json raise {
  check_report_resource(port.resource, "Port", "port")
  let fields = Map([])
  put_reported(fields, "Width", port.width(), integer_json)
  put_reported(fields, "CurrentSpeedGbps", port.current_speed_gbps, v => {
    Json::number(v)
  })
  put_reported(fields, "LinkStatus", port.link_status, Json::string)
  match
    (
      port.link_configuration(),
      port.auto_speed_negotiation(),
      port.configured_network_links(),
    ) {
    (Missing, Missing, Missing) => ()
    (Null, Null, Null) => fields["LinkConfiguration"] = Json::null()
    (Value(speeds), Value(flags), Value(links)) => {
      guard speeds.length() == flags.length() &&
        speeds.length() == links.length() else {
        fail("inconsistent LinkConfiguration row counts")
      }
      let rows = []
      for i, speed in speeds {
        match (speed, flags[i], links[i]) {
          (Null, Null, Null) => rows.push(Json::null())
          (Value(s), Value(f), Value(l)) => {
            let row = Map([])
            put_reported(
              row,
              "LinkNetworkTechnology",
              s.link_network_technology,
              Json::string,
            )
            put_reported(
              row,
              "CapableLinkSpeedGbps",
              s.capable_link_speed_gbps,
              vs => nullable_array(vs, v => Json::number(v)),
            )
            put_reported(
              row,
              "AutoSpeedNegotiationCapable",
              f.auto_speed_negotiation_capable,
              Json::boolean,
            )
            put_reported(
              row,
              "AutoSpeedNegotiationEnabled",
              f.auto_speed_negotiation_enabled,
              Json::boolean,
            )
            put_reported(
              row,
              "ConfiguredNetworkLinks",
              l.configured_network_links,
              vs => nullable_array(vs, pair_json),
            )
            rows.push(Json::object(row))
          }
          _ => fail("inconsistent LinkConfiguration row presence")
        }
      }
      fields["LinkConfiguration"] = Json::array(rows)
    }
    _ => fail("inconsistent LinkConfiguration presence")
  }
  { "schema_version": 1, "port": Json::object(fields) }
}
