///|
fn main {
  let collection = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("greeting-api"),
        "name": Json::string("Greeting API"),
      }),
      "item": Json::array([
        Json::object({
          "id": Json::string("examples"),
          "name": Json::string("Examples"),
          "item": Json::array([
            Json::object({
              "id": Json::string("say-hello"),
              "name": Json::string("Say hello"),
              "request": Json::object({
                "method": Json::string("POST"),
                "url": Json::string("https://{{host}}/greet?locale=en&draft=1"),
                "header": Json::array([
                  Json::object({
                    "key": Json::string("Content-Type"),
                    "value": Json::string("application/json"),
                  }),
                ]),
                "body": Json::object({
                  "mode": Json::string("raw"),
                  "raw": Json::string("{\"message\":\"Hello\"}"),
                }),
              }),
            }),
          ]),
        }),
      ]),
    }),
  )
  let mut request_count = 0
  collection.for_each_item(fn(item) {
    request_count += 1
    let request = item.request().unwrap()
    if request.http_method() != "POST" {
      abort("unexpected HTTP method")
    }
  })
  if request_count != 1 || collection.one_deep("Say hello") is None {
    abort("collection lookup failed")
  }
  let values = @request.QueryParam::parse("locale=en&draft=1")
  let query = @request.QueryParam::unparse(values.map(@request.QueryParam::new))
  let document = @moonpostman.collection_to_canonical_json(collection)
  let parsed = @moonpostman.parse_json(document) catch {
    _ => abort("invalid collection JSON")
  }
  let round_trip = @moonpostman.collection_to_canonical_json(
    @request.Collection::new(parsed),
  )
  if document != round_trip {
    println(document)
    println(round_trip)
    abort("collection round trip is not deterministic")
  }
  println("requests=" + request_count.to_string())
  println("query=" + query)
  println("collection=" + collection.name().unwrap())
}
