///|
// Upstream PropertyBase reads only underscore-prefixed fields from the
// definition's info object (or definition itself), never a literal "_" map.
// Keep this separate from the document-preserving metadata view.
fn sdk_group_meta(definition : Json) -> Map[String, Json] {
  let result : Map[String, Json] = Map([])
  let source = @property.definition_info_or_self(definition)
  if source is Json::Object(fields) {
    fields.each(fn(key, value) {
      if @property.property_is_meta(key) {
        result.set(
          @property.property_unprefix_meta(key),
          @property.clone_json(value),
        )
      }
    })
  }
  result
}

///|
fn sdk_group_source(definition : Json) -> Map[String, Json] {
  let result : Map[String, Json] = Map([])
  if @property.definition_info_or_self(definition) is Json::Object(fields) {
    for key in ["name", "description"] {
      if fields.get(key) is Some(value) {
        result.set(key, @property.clone_json(value))
      }
    }
  }
  result
}

///|
fn sdk_group_property_fields(
  property : @property.Property,
  meta : Map[String, Json],
  source : Map[String, Json],
) -> Map[String, Json] {
  let fields : Map[String, Json] = Map([])
  if meta.length() > 0 {
    fields.set("_", @property.clone_json(Json::object(meta)))
  }
  for key in ["id", "name", "disabled"] {
    if property.field(key) is Some(value) {
      fields.set(key, value)
    }
  }
  // Truthy raw names in the JS SDK are not coerced to strings. Preserve
  // their type while the corresponding typed model field is unchanged.
  if source.get("name") is Some(raw) && !(raw is Json::String(_)) {
    if property.name() == @property.json_string_value(raw) {
      if @property.json_truthy(raw) {
        fields.set("name", @property.clone_json(raw))
      } else {
        fields.remove("name")
      }
    }
  }
  if property.description_json() is Some(Json::Object(description)) {
    let normalized : Map[String, Json] = Map([])
    for key in ["content", "type"] {
      if description.get(key) is Some(value) {
        normalized.set(key, @property.clone_json(value))
      }
    }
    if normalized.length() == 0 &&
      source.get("description") is Some(raw) &&
      @property.json_truthy(raw) &&
      !(raw is Json::Object(_) || raw is Json::Array(_)) {
      normalized.set("content", @property.clone_json(raw))
      normalized.set("type", Json::string("text/plain"))
    }
    fields.set("description", Json::object(normalized))
  }
  fields
}

///|
/// The upstream Item projection drops document-only extension fields and
/// recursively uses the strict SDK Request and Response views.
pub fn Item::to_sdk_json(self : Item) -> Json {
  let fields = sdk_group_property_fields(
    self.property,
    self.sdk_meta,
    self.sdk_source,
  )
  if self.request_value is Some(request) {
    fields.set("request", request.to_sdk_json())
  }
  fields.set(
    "response",
    Json::array(
      self.responses_value.all().map(fn(response) { response.to_sdk_json() }),
    ),
  )
  fields.set("event", self.events_value.to_json())
  match self.protocol_profile_value {
    Some(values) => fields.set("protocolProfileBehavior", Json::object(values))
    None =>
      if self.property.field("protocolProfileBehavior") == Some(Json::null()) {
        fields.set("protocolProfileBehavior", Json::null())
      }
  }
  Json::object(fields)
}

///|
/// Recursively project SDK child groups and items rather than reusing their
/// extension-retaining document representation.
pub fn ItemGroup::to_sdk_json(self : ItemGroup) -> Json {
  let fields = sdk_group_property_fields(
    self.property,
    self.sdk_meta,
    self.sdk_source,
  )
  fields.set(
    "item",
    Json::array(
      self.entries_value
      .all()
      .map(fn(entry) {
        match entry {
          RequestItem(item) => item.to_sdk_json()
          GroupItem(group) => group.to_sdk_json()
        }
      }),
    ),
  )
  if self.auth_value is Some(auth) {
    fields.set("auth", auth.to_json())
  }
  fields.set("event", self.events_value.to_json())
  match self.protocol_profile_value {
    Some(values) => fields.set("protocolProfileBehavior", Json::object(values))
    None =>
      if self.property.field("protocolProfileBehavior") == Some(Json::null()) {
        fields.set("protocolProfileBehavior", Json::null())
      }
  }
  Json::object(fields)
}

///|
/// The fixed upstream Collection projection keeps normalized "_" metadata
/// at the root and only its recognized fields in info. The legacy to_json
/// and to_document_json retain their established extension contracts.
pub fn Collection::to_sdk_json(self : Collection) -> Json {
  let fields = match self.group.to_sdk_json() {
    Json::Object(fields) => fields
    _ => Map([])
  }
  let info : Map[String, Json] = Map([])
  for
    (old, new) in [
      ("id", "_postman_id"),
      ("name", "name"),
      ("description", "description"),
    ] {
    if fields.get(old) is Some(value) {
      info.set(new, value)
      fields.remove(old)
    }
  }
  if self.version_value is Some(version) {
    info.set("version", version.to_sdk_json())
  }
  info.set(
    "schema",
    Json::string(
      "https://schema.getpostman.com/json/collection/v2.1.0/collection.json",
    ),
  )
  fields.set("info", Json::object(info))
  fields.set("variable", self.variables_value.to_json())
  Json::object(fields)
}
