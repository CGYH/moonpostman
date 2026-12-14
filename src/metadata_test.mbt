///|
test "schema url points at the v2.1.0 collection schema" {
  inspect(
    @src.collection_schema_url,
    content="https://schema.getpostman.com/json/collection/v2.1.0/collection.json",
  )
}

///|
test "format version is the version segment of the schema url" {
  inspect(@src.collection_format_version, content="2.1.0")
  assert_true(@src.collection_schema_url.contains("/v2.1.0/"))
  assert_true(@src.collection_schema_url.has_suffix("collection.json"))
}
