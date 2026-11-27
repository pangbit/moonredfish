///|
pub const DefaultServiceRoot : String = "/redfish/v1/"

///|
/// A bounded raw HTTP response with no JSON decoding requirement.
pub struct HttpResponse {
  status : Int32
  headers : Map[String, String]
  body : Bytes
}

///|
/// A raw response, or an error when the request could not produce an accepted response.
/// A 304 preserves both the response and NotModified.
pub struct HttpResult {
  response : HttpResponse?
  error : Error?
}

///|
/// Performs a GET with optional custom headers. Only 200, 201, 202 and 204 are
/// accepted as ordinary success; 304 has its own sentinel. An empty path uses ServiceRoot.
///
/// ```mbt check
/// test {
///   let read = async fn(client : @moonredfish.Client, path : String) {
///     ignore(client.get_response(path))
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::get_response(
  self : Client,
  path : String,
  headers~ : Map[String, String] = Map([]),
) -> HttpResult {
  let path = if path == "" { DefaultServiceRoot } else { path }
  try {
    let (response, data) = self.request(Get, path, extra_headers=headers)
    let response_headers : Map[String, String] = Map([])
    for name, value in response.headers {
      response_headers[Show::to_string(name)] = value
    }
    let raw : HttpResponse? = Some({
      status: response.code,
      headers: response_headers,
      body: data,
    })
    if response.code == 304 {
      { response: raw, error: Some(NotModified), }
    } else if [200, 201, 202, 204].contains(response.code) {
      { response: raw, error: None, }
    } else {
      self.raise_http_status(response.code, data)
      { response: None, error: None, }
    }
  } catch {
    error => { response: None, error: Some(error), }
  }
}
