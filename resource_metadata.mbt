///|
/// Returns the original HTTP response bytes, or an empty value for caller-created
/// resources and inline content that has no independent response byte sequence.
///
/// ```mbt check
/// test {
///   let resource = @moonredfish.parse_resource("/redfish/v1/Certificates/demo", {})
///   assert_eq(resource.raw_data(), b"")
/// }
/// ```
pub fn Resource::raw_data(self : Resource) -> Bytes {
  self.raw_data
}
