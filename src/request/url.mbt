///|
pub struct Url {
  base : @property.PropertyBase
  mut auth_value : Json?
  mut protocol_value : String?
  mut port_value : Json?
  mut path_value : Array[String]?
  mut path_segments_value : Array[Json]?
  mut raw_value : String?
  mut hash_value : String?
  mut host_value : Array[String]?
  mut query : @property.PropertyList[QueryParam]
  mut variables : @variable.VariableList
}

///|
pub struct UrlAuth {
  user : String?
  password : String?
}

///|
pub fn Url::new(definition : Json) -> Url {
  let url = {
    base: @property.PropertyBase::new(Some(definition)),
    auth_value: None,
    protocol_value: None,
    port_value: None,
    path_value: None,
    path_segments_value: None,
    raw_value: None,
    hash_value: None,
    host_value: None,
    query: url_query_list([]),
    variables: @variable.VariableList::new(),
  }
  url.update(definition)
  url.query.set_parent(url)
  url.variables.inner().set_parent(url)
  url
}

///|
pub fn Url::from_text(text : String) -> Url {
  let url = Url::new(Json::object({}))
  let parsed = parse_url_text(text)
  url.auth_value = parsed.auth
  url.protocol_value = parsed.protocol
  url.port_value = parsed.port
  url.path_value = parsed.path
  url.hash_value = parsed.hash
  url.host_value = parsed.host
  match parsed.query {
    Some(query) => url.query = url_query_list(query)
    None => ()
  }
  match parsed.variables {
    Some(variables) =>
      url.variables = @variable.VariableList::new(values=variables)
    None => ()
  }
  url.query.set_parent(url)
  url.variables.inner().set_parent(url)
  url
}

///|
pub fn Url::update(self : Url, definition : Json) -> Unit {
  self.base.retain_extensions(definition, [
    "raw", "auth", "protocol", "port", "path", "hash", "host", "query", "variable",
  ])
  match definition {
    Json::String(text) => {
      let parsed = Url::from_text(text)
      self.auth_value = parsed.auth_value
      self.protocol_value = parsed.protocol_value
      self.port_value = parsed.port_value
      self.path_value = parsed.path_value
      self.path_segments_value = parsed.path_segments_value
      self.raw_value = parsed.raw_value
      self.hash_value = parsed.hash_value
      self.host_value = parsed.host_value
      self.query = parsed.query
      self.variables = parsed.variables
    }
    Json::Object(members) => {
      self.raw_value = match members.get("raw") {
        Some(Json::String(value)) => Some(value)
        _ => None
      }
      match self.raw_value {
        Some(raw) if !members.contains("protocol") &&
          !members.contains("host") &&
          !members.contains("path") => {
          let parsed = Url::from_text(raw)
          self.auth_value = parsed.auth_value
          self.protocol_value = parsed.protocol_value
          self.port_value = parsed.port_value
          self.path_value = parsed.path_value
          self.hash_value = parsed.hash_value
          self.host_value = parsed.host_value
          self.query = parsed.query
          self.variables = parsed.variables
        }
        _ => ()
      }
      if !members.contains("raw") {
        self.auth_value = members.get("auth")
      }
      self.protocol_value = match members.get("protocol") {
        Some(Json::String(value)) => Some(value)
        _ if members.contains("raw") => self.protocol_value
        _ => None
      }
      self.port_value = match members.get("port") {
        Some(value) => Some(value)
        None if members.contains("raw") => self.port_value
        None => None
      }
      self.path_value = match members.get("path") {
        Some(Json::String(path)) =>
          if path.length() == 0 {
            None
          } else if path == "/" {
            Some([""])
          } else {
            let value = if path.has_prefix("/") {
              path[1:].to_owned()
            } else {
              path
            }
            Some(value.split("/").to_array().map(fn(x) { x.to_owned() }))
          }
        Some(Json::Array(parts)) => {
          self.path_segments_value = Some(parts)
          Some(
            parts.map(fn(part) {
              match part {
                Json::String(text) => text
                Json::Object(fields) =>
                  match fields.get("value") {
                    Some(Json::String(text)) => text
                    Some(value) => @variable.js_string(value)
                    None => ""
                  }
                value => @variable.js_string(value)
              }
            }),
          )
        }
        _ if members.contains("raw") => {
          self.path_segments_value = None
          self.path_value
        }
        _ => {
          self.path_segments_value = None
          None
        }
      }
      self.hash_value = match members.get("hash") {
        Some(Json::String(value)) => Some(value)
        _ if members.contains("raw") => self.hash_value
        _ => None
      }
      self.host_value = match members.get("host") {
        Some(Json::String(host)) => Some(split_host(host))
        Some(Json::Array(parts)) => Some(string_parts(parts))
        _ if members.contains("raw") => self.host_value
        _ => None
      }
      match members.get("query") {
        Some(Json::String(text)) =>
          self.query = url_query_list(
            if text.length() > 0 {
              QueryParam::parse(text)
            } else {
              []
            },
          )
        Some(Json::Array(items)) => self.query = url_query_list(items)
        Some(Json::Object(query)) => {
          let entries : Array[Json] = []
          query.each(fn(key, value) {
            entries.push(
              Json::object({ "key": Json::string(key), "value": value }),
            )
          })
          self.query = url_query_list(entries)
        }
        _ if !members.contains("raw") => self.query = url_query_list([])
        _ => ()
      }
      match members.get("variable") {
        Some(Json::Array(items)) => {
          let definitions : Array[Json] = []
          for item in items {
            match item {
              Json::Object(fields) => {
                let copy : Map[String, Json] = Map([])
                fields.each(fn(key, value) { copy.set(key, value) })
                if !copy.contains("key") && copy.contains("id") {
                  copy.set("key", copy.get("id").unwrap_or(Json::null()))
                }
                definitions.push(Json::object(copy))
              }
              _ => ()
            }
          }
          self.variables = @variable.VariableList::new(values=definitions)
        }
        _ if !members.contains("raw") =>
          self.variables = @variable.VariableList::new()
        _ => ()
      }
    }
    _ => ()
  }
  self.query.set_parent(self)
  self.variables.inner().set_parent(self)
}

///|
fn string_parts(parts : Array[Json]) -> Array[String] {
  let result : Array[String] = []
  for part in parts {
    match part {
      Json::String(text) => result.push(text)
      _ => ()
    }
  }
  result
}

///|
fn url_query_list(
  definitions : Array[Json],
) -> @property.PropertyList[QueryParam] {
  let entries : Array[QueryParam] = []
  for definition in definitions {
    entries.push(QueryParam::new(definition))
  }
  @property.PropertyList::new(
    options=@property.ListOptions::new(
      index_key="key",
      allows_multiple_values=true,
    ),
    populate=entries,
  )
}

///|
pub fn Url::query(self : Url) -> @property.PropertyList[QueryParam] {
  self.query
}

///|
pub fn Url::variables(self : Url) -> @variable.VariableList {
  self.variables
}

///|
pub fn Url::protocol(self : Url) -> String? {
  self.protocol_value
}

///|
pub fn Url::port(self : Url) -> Json? {
  self.port_value
}

///|
pub fn Url::port_text(self : Url) -> String? {
  match self.port_value {
    Some(value) => Some(@variable.js_string(value))
    None => None
  }
}

///|
pub fn Url::path(self : Url) -> Array[String]? {
  self.path_value
}

///|
pub fn Url::host(self : Url) -> Array[String]? {
  self.host_value
}

///|
pub fn Url::hash(self : Url) -> String? {
  self.hash_value
}

///|
pub fn Url::auth(self : Url) -> UrlAuth? {
  match self.auth_value {
    Some(Json::Object(members)) =>
      Some({
        user: match members.get("user") {
          Some(Json::String(text)) => Some(text)
          _ => None
        },
        password: match members.get("password") {
          Some(Json::String(text)) => Some(text)
          _ => None
        },
      })
    _ => None
  }
}

///|
pub fn Url::add_query_params(self : Url, text : String) -> Unit {
  for definition in QueryParam::parse(text) {
    self.query.add(QueryParam::new(definition))
  }
}

///|
pub fn Url::remove_query_params(self : Url, keys : Array[String]) -> Unit {
  self.query.remove_if(fn(param) {
    match param.key() {
      Some(Json::String(key)) => keys.contains(key)
      _ => false
    }
  })
}

///|
pub fn Url::get_host(self : Url) -> String {
  match self.host_value {
    Some(parts) => join(parts, ".")
    None => ""
  }
}

///|
pub fn Url::get_path(self : Url, unresolved~ : Bool = false) -> String {
  match self.path_value {
    None => "/"
    Some(parts) => {
      let segments : Array[String] = []
      for segment in parts {
        if unresolved {
          segments.push(segment)
        } else {
          let key = parse_path_variable(segment)
          match key {
            Some(name) =>
              match self.variables.one_normalized(name) {
                Some(variable) =>
                  match variable.get() {
                    @variable.Value(Json::String(value)) if !variable.disabled() &&
                      value.length() > 0 => {
                      let suffix = segment[name.length() + 1:]
                      segments.push(value + suffix.to_owned())
                    }
                    _ => segments.push(segment)
                  }
                None => segments.push(segment)
              }
            None => segments.push(segment)
          }
        }
      }
      "/" + join(segments, "/")
    }
  }
}

///|
fn parse_path_variable(segment : String) -> String? {
  if !segment.has_prefix(":") {
    return None
  }
  let dot = segment.find(".").unwrap_or(segment.length())
  let name = segment[1:dot].to_owned()
  if name.length() == 0 {
    None
  } else {
    Some(name)
  }
}

///|
pub fn Url::get_query_string(self : Url) -> String {
  QueryParam::unparse(self.query.all())
}

///|
pub fn Url::get_path_with_query(self : Url) -> String {
  let query = self.get_query_string()
  let suffix = if query.length() > 0 { "?" + query } else { "" }
  self.get_path() + suffix
}

///|
pub fn Url::get_remote(self : Url, force_port~ : Bool = false) -> String {
  let host = self.get_host()
  let explicit_port = match self.port_value {
    Some(value) => {
      let text = @variable.js_string(value)
      if text.length() > 0 && text != "null" && text != "false" {
        Some(text)
      } else {
        None
      }
    }
    None => None
  }
  match explicit_port {
    Some(port) => host + ":" + port
    None =>
      if force_port {
        let port = if self.protocol_value == Some("https") {
          "443"
        } else {
          "80"
        }
        host + ":" + port
      } else {
        host
      }
  }
}

///|
pub fn Url::get_oauth1_base_url(self : Url) -> String {
  let protocol = self.protocol_value.unwrap_or("http")
  let protocol = if protocol.has_suffix("://") {
    protocol
  } else {
    protocol + "://"
  }
  let port = match self.port_value {
    Some(value) => {
      let text = @variable.js_string(value)
      if text.length() == 0 ||
        text == "80" ||
        text == "443" ||
        text == "null" ||
        text == "false" {
        ""
      } else {
        ":" + text
      }
    }
    None => ""
  }
  protocol.to_lower() +
  self.get_host().to_lower() +
  port.to_lower() +
  self.get_path()
}

///|
pub fn Url::to_string(self : Url, force_protocol~ : Bool = false) -> String {
  let builder = StringBuilder(capacity=64)
  let protocol = match self.protocol_value {
    Some(value) => Some(value)
    None => if force_protocol { Some("http://") } else { None }
  }
  match protocol {
    Some(value) =>
      builder.write_string(
        if value.has_suffix("://") {
          value
        } else {
          value + "://"
        },
      )
    None => ()
  }
  match self.auth() {
    Some(auth) => {
      let mut present = false
      match auth.user {
        Some(user) => {
          builder.write_string(user)
          present = true
        }
        None => ()
      }
      match auth.password {
        Some(password) => {
          builder.write_char(':')
          builder.write_string(password)
          present = true
        }
        None => ()
      }
      if present {
        builder.write_char('@')
      }
    }
    None => ()
  }
  builder.write_string(self.get_host())
  match self.port_value {
    Some(Json::Null) | None => ()
    Some(value) => {
      builder.write_char(':')
      builder.write_string(@variable.js_string(value))
    }
  }
  match self.path_value {
    Some(_) => builder.write_string(self.get_path())
    None => ()
  }
  if self.query.count() > 0 {
    let query = self.get_query_string()
    if query.length() > 0 ||
      self.query.find(fn(param) { !param.strictly_disabled() }) is Some(_) {
      builder.write_char('?')
      builder.write_string(query)
    }
  }
  match self.hash_value {
    Some(value) => {
      builder.write_char('#')
      builder.write_string(value)
    }
    None => ()
  }
  builder.to_string()
}

///|
pub fn Url::to_json(self : Url) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.base.to_json() {
    Json::Object(members) => members.each(fn(k, v) { fields.set(k, v) })
    _ => ()
  }
  match self.auth_value {
    Some(value) => fields.set("auth", value)
    None => ()
  }
  match self.protocol_value {
    Some(value) => fields.set("protocol", Json::string(value))
    None => ()
  }
  match self.port_value {
    Some(value) => fields.set("port", value)
    None => ()
  }
  match self.raw_value {
    Some(value) => fields.set("raw", Json::string(value))
    None => ()
  }
  match self.path_segments_value {
    Some(parts) => fields.set("path", Json::array(parts))
    None =>
      match self.path_value {
        Some(parts) => fields.set("path", Json::array(parts.map(Json::string)))
        None => ()
      }
  }
  match self.hash_value {
    Some(value) => fields.set("hash", Json::string(value))
    None => ()
  }
  match self.host_value {
    Some(parts) => fields.set("host", Json::array(parts.map(Json::string)))
    None => ()
  }
  fields.set("query", self.query.to_json())
  fields.set("variable", self.variables.to_json())
  Json::object(fields)
}

///|
pub impl @property.PropertyOwner for Url with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Url with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.base)
}

///|
pub impl @property.PropertyOwner for Url with fn owner_raw_parent(self) {
  self.base.raw_parent()
}

///|
pub impl @property.PropertyOwner for Url with fn owner_set_parent(self, parent) {
  @property.PropertyOwner::owner_set_parent(self.base, parent)
}

///|
pub impl @property.PropertyOwner for Url with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Url with fn owner_lookup(self, key) {
  match key {
    "auth" => self.auth_value
    "protocol" => self.protocol_value.map(Json::string)
    "port" => self.port_value
    "path" =>
      self.path_value.map(fn(parts) { Json::array(parts.map(Json::string)) })
    "hash" => self.hash_value.map(Json::string)
    "host" => Some(Json::string(self.get_host()))
    "query" => Some(self.query.to_json())
    "variable" => Some(self.variables.to_json())
    _ => None
  }
}

///|
pub impl @property.PropertyOwner for Url with fn owner_variables(self) {
  Some(self.variables)
}

///|
pub impl @property.PropertyOwner for Url with fn owner_remove_member(
  _self,
  _target,
) {

}

///|
fn join(parts : Array[String], separator : String) -> String {
  let builder = StringBuilder(capacity=32)
  for index, part in parts {
    if index > 0 {
      builder.write_string(separator)
    }
    builder.write_string(part)
  }
  builder.to_string()
}
