///|
test "link follows odata and href preference with permissive malformed shapes" {
  assert_eq(
    @moonredfish.Link::from_json({
      "@odata.id": "/redfish/v1/First",
      "href": "/redfish/v1/Second",
    }).to_string(),
    "/redfish/v1/First",
  )
  assert_eq(
    @moonredfish.Link::from_json({
      "@odata.id": "",
      "href": "/redfish/v1/Second",
    }).to_string(),
    "/redfish/v1/Second",
  )
  assert_eq(
    @moonredfish.Link::from_json({
      "@odata.id": 7,
      "href": "/redfish/v1/Second",
    }).to_string(),
    "/redfish/v1/Second",
  )
  for raw in ([null, true, 1, [], {}] : Array[Json]) {
    assert_eq(@moonredfish.Link::from_json(raw).to_string(), "")
  }
}

///|
test "links preserve order duplicates empty entries and nil" {
  let collection = @moonredfish.LinksCollection::from_json({
    "Members": [
      { "@odata.id": "/redfish/v1/Items/a" },
      null,
      { "href": "/redfish/v1/Items/a" },
    ],
  })
  assert_eq(
    collection.members.to_strings().value(),
    Some(["/redfish/v1/Items/a", "", "/redfish/v1/Items/a"]),
  )
  let empty = @moonredfish.LinksCollection::from_json({})
  assert_true(empty.members.to_strings() is Null)
}

///|
test "links collection keeps independent counts members and exact integer bounds" {
  let empty = @moonredfish.LinksCollection::from_json({})
  assert_eq(empty.odata_count, 0L)
  assert_eq(empty.count, 0L)
  assert_true(empty.to_strings() is Null)
  let collection = @moonredfish.LinksCollection::from_json(
    @json.parse(
      "{\"@odata.count\":9223372036854775807,\"Members@odata.count\":-9223372036854775808,\"Members\":[{\"@odata.id\":\"/redfish/v1/Items/a\"},null,{\"href\":\"/redfish/v1/Items/a\"},7]}",
      preserve_number_repr=true,
    ),
  )
  assert_eq(collection.odata_count.to_string(), "9223372036854775807")
  assert_eq(collection.count.to_string(), "-9223372036854775808")
  assert_eq(
    collection.to_strings().value(),
    Some(["/redfish/v1/Items/a", "", "/redfish/v1/Items/a", ""]),
  )
  let empty_members = @moonredfish.LinksCollection::from_json({ "Members": [] })
  assert_eq(empty_members.to_strings().value(), Some([]))
}

///|
test "links collection rejects malformed container and integer fields" {
  for raw in ([[], { "Members": true }] : Array[Json]) {
    assert_true(
      try {
        ignore(@moonredfish.LinksCollection::from_json(raw))
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  for text in ["1.0", "1e2", "9223372036854775808", "-9223372036854775809"] {
    let raw = @json.parse(
      "{\"@odata.count\":" + text + "}",
      preserve_number_repr=true,
    )
    assert_true(
      try {
        ignore(@moonredfish.LinksCollection::from_json(raw))
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
      msg=text,
    )
  }
}
