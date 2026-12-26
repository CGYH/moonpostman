///|
pub struct Description {
  mut content_value : Json?
  mut mime_type : String?
  extra : Map[String, Json]
}

///|
pub fn Description::new(definition : Json) -> Description {
  let description = { content_value: None, mime_type: None, extra: Map([]), }
  match definition {
    Json::String(_) => description.update(definition)
    _ => if @property.json_truthy(definition) { description.update(definition) }
  }
  description
}

///|
pub fn Description::from_text(content : String, type_? : String) -> Description {
  let description = {
    content_value: Some(Json::string(content)),
    mime_type: Some(type_.unwrap_or("text/plain")),
    extra: Map([]),
  }
  description
}

///|
pub fn Description::update(
  self : Description,
  definition : Json,
  type_? : String,
) -> Unit {
  match definition {
    Json::Object(members) => {
      members.each(fn(key, value) {
        if key != "content" && key != "type" {
          self.extra.set(key, value)
        }
      })
      self.content_value = members.get("content")
      self.mime_type = Some(
        match members.get("type") {
          Some(Json::String(text)) if text.length() > 0 => text
          _ => type_.unwrap_or("text/plain")
        },
      )
    }
    _ => {
      self.content_value = Some(definition)
      self.mime_type = Some(type_.unwrap_or("text/plain"))
    }
  }
}

///|
pub fn Description::content(self : Description) -> Json? {
  self.content_value
}

///|
pub fn Description::mime_type(self : Description) -> String? {
  self.mime_type
}

///|
pub fn Description::to_string(self : Description) -> String {
  match self.content_value {
    Some(Json::String(text)) => text
    Some(Json::Null) => ""
    Some(value) => @variable.js_string(value)
    None => ""
  }
}

///|
pub fn Description::to_json(self : Description) -> Json {
  let fields : Map[String, Json] = Map([])
  self.extra.each(fn(key, value) { fields.set(key, value) })
  match self.content_value {
    Some(value) => fields.set("content", value)
    None => ()
  }
  match self.mime_type {
    Some(value) => fields.set("type", Json::string(value))
    None => ()
  }
  Json::object(fields)
}

///|
pub struct Version {
  base : @property.PropertyBase
  mut raw_value : String?
  mut major_value : Int32?
  mut minor_value : Int32?
  mut patch_value : Int32?
  mut prerelease_value : Array[String]?
  mut build_value : Array[String]?
  mut string_value : String?
  extra : Map[String, Json]
}

///|
pub fn Version::new(definition : Json) -> Version {
  let version = {
    base: @property.PropertyBase::new(Some(definition)),
    raw_value: None,
    major_value: None,
    minor_value: None,
    patch_value: None,
    prerelease_value: None,
    build_value: None,
    string_value: None,
    extra: Map([]),
  }
  if @property.json_truthy(definition) {
    version.set(definition)
  }
  version
}

///|
pub fn Version::from_text(text : String) -> Version {
  Version::new(Json::string(text))
}

///|
pub fn Version::set(self : Version, definition : Json) -> Unit {
  match definition {
    Json::String(text) => self.parse(text)
    Json::Object(members) => {
      members.each(fn(key, value) {
        if !["raw", "major", "minor", "patch", "prerelease", "build", "string"].contains(
            key,
          ) {
          self.extra.set(key, value)
        }
      })
      self.raw_value = string_member(members, "raw")
      self.major_value = int_member(members, "major")
      self.minor_value = int_member(members, "minor")
      self.patch_value = int_member(members, "patch")
      self.prerelease_value = strings_member(members, "prerelease")
      self.build_value = strings_member(members, "build")
      self.string_value = string_member(members, "string")
    }
    _ => self.clear()
  }
}

///|
fn Version::clear(self : Version) -> Unit {
  self.raw_value = None
  self.major_value = None
  self.minor_value = None
  self.patch_value = None
  self.prerelease_value = None
  self.build_value = None
  self.string_value = None
}

///|
fn Version::parse(self : Version, text : String) -> Unit {
  self.clear()
  let trimmed = text.trim().to_owned()
  let source = if trimmed.length() > 0 && trimmed.get(0) == Some(0x76) {
    trimmed[1:].to_owned()
  } else {
    trimmed
  }
  let build_index = source.find("+").unwrap_or(source.length())
  let core_pre = source[:build_index].to_owned()
  let pre_index = core_pre.find("-").unwrap_or(core_pre.length())
  let core = core_pre[:pre_index].to_owned()
  let parts = core.split(".").to_array()
  if parts.length() != 3 {
    return
  }
  let major = parse_nonnegative(parts[0].to_owned())
  let minor = parse_nonnegative(parts[1].to_owned())
  let patch = parse_nonnegative(parts[2].to_owned())
  match (major, minor, patch) {
    (Some(major), Some(minor), Some(patch)) => {
      let prerelease = if pre_index < core_pre.length() {
        parse_semver_identifiers(core_pre[pre_index + 1:].to_owned(), true)
      } else {
        Some([])
      }
      let build = if build_index < source.length() {
        parse_semver_identifiers(source[build_index + 1:].to_owned(), false)
      } else {
        Some([])
      }
      match (prerelease, build) {
        (Some(prerelease), Some(build)) => {
          self.raw_value = Some(text)
          self.major_value = Some(major)
          self.minor_value = Some(minor)
          self.patch_value = Some(patch)
          self.string_value = Some(core_pre)
          self.prerelease_value = Some(prerelease)
          self.build_value = Some(build)
        }
        _ => ()
      }
    }
    _ => ()
  }
}

///|
fn parse_semver_identifiers(text : String, prerelease : Bool) -> Array[String]? {
  if text.length() == 0 {
    return None
  }
  let result : Array[String] = []
  for part in text.split(".") {
    let identifier = part.to_owned()
    if identifier.length() == 0 {
      return None
    }
    let mut all_digits = true
    for ch in identifier {
      let code = ch.to_int()
      let alpha = (code >= 0x30 && code <= 0x39) ||
        (code >= 0x41 && code <= 0x5A) ||
        (code >= 0x61 && code <= 0x7A) ||
        code == 0x2D
      if !alpha {
        return None
      }
      if code < 0x30 || code > 0x39 {
        all_digits = false
      }
    }
    if prerelease &&
      all_digits &&
      identifier.length() > 1 &&
      identifier.get(0) == Some(0x30) {
      return None
    }
    result.push(identifier)
  }
  Some(result)
}

///|
fn parse_nonnegative(text : String) -> Int32? {
  if text.length() == 0 || (text.length() > 1 && text.has_prefix("0")) {
    return None
  }
  let mut value = 0
  for ch in text {
    if ch < '0' || ch > '9' {
      return None
    }
    value = value * 10 + (ch.to_int() - 48)
  }
  Some(value)
}

///|
fn string_member(members : Map[String, Json], key : String) -> String? {
  match members.get(key) {
    Some(Json::String(text)) => Some(text)
    _ => None
  }
}

///|
fn int_member(members : Map[String, Json], key : String) -> Int32? {
  match members.get(key) {
    Some(Json::Number(value, ..)) => Some(value.to_int())
    Some(Json::String(text)) => parse_nonnegative(text)
    _ => None
  }
}

///|
fn strings_member(members : Map[String, Json], key : String) -> Array[String]? {
  match members.get(key) {
    Some(Json::String(text)) =>
      Some(text.split(",").to_array().map(fn(x) { x.to_owned() }))
    Some(Json::Array(values)) => {
      let result : Array[String] = []
      for value in values {
        match value {
          Json::String(text) => result.push(text)
          _ => ()
        }
      }
      Some(result)
    }
    _ => None
  }
}

///|
fn version_component_json(values : Array[String]) -> Json {
  if values.length() == 0 {
    Json::array([])
  } else {
    Json::string(values.join(","))
  }
}

///|
pub fn Version::major(self : Version) -> Int32? {
  self.major_value
}

///|
pub fn Version::minor(self : Version) -> Int32? {
  self.minor_value
}

///|
pub fn Version::patch(self : Version) -> Int32? {
  self.patch_value
}

///|
pub fn Version::raw(self : Version) -> String? {
  self.raw_value
}

///|
pub fn Version::string(self : Version) -> String? {
  self.string_value
}

///|
pub fn Version::prerelease(self : Version) -> Array[String]? {
  self.prerelease_value
}

///|
pub fn Version::build(self : Version) -> Array[String]? {
  self.build_value
}

///|
pub fn Version::to_string(self : Version) -> String? {
  match self.string_value {
    Some(text) => Some(text)
    None => self.raw_value
  }
}

///|
pub fn Version::to_json(self : Version) -> Json {
  let fields : Map[String, Json] = Map([])
  self.extra.each(fn(key, value) { fields.set(key, value) })
  match self.raw_value {
    Some(value) => fields.set("raw", Json::string(value))
    None => ()
  }
  match self.major_value {
    Some(value) => fields.set("major", Json::number(value.to_double()))
    None => ()
  }
  match self.minor_value {
    Some(value) => fields.set("minor", Json::number(value.to_double()))
    None => ()
  }
  match self.patch_value {
    Some(value) => fields.set("patch", Json::number(value.to_double()))
    None => ()
  }
  match self.prerelease_value {
    Some(values) => fields.set("prerelease", version_component_json(values))
    None => ()
  }
  match self.build_value {
    Some(values) => fields.set("build", version_component_json(values))
    None => ()
  }
  match self.string_value {
    Some(value) => fields.set("string", Json::string(value))
    None => ()
  }
  Json::object(fields)
}
