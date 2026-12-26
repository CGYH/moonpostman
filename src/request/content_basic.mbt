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
  priv mut major_wide : Int64?
  priv mut minor_wide : Int64?
  priv mut patch_wide : Int64?
  priv mut sdk_object : Map[String, Json]?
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
    major_wide: None,
    minor_wide: None,
    patch_wide: None,
    sdk_object: None,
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
      self.clear()
      self.sdk_object = Some(version_sdk_object(members))
      members.each(fn(key, value) {
        if !["raw", "major", "minor", "patch", "prerelease", "build", "string"].contains(
            key,
          ) {
          self.extra.set(key, value)
        }
      })
      self.raw_value = string_member(members, "raw")
      self.set_components(
        version_int_member(members, "major"),
        version_int_member(members, "minor"),
        version_int_member(members, "patch"),
      )
      self.prerelease_value = strings_member(members, "prerelease")
      self.build_value = strings_member(members, "build")
      self.string_value = match string_member(members, "version") {
        Some(value) => Some(value)
        None => string_member(members, "string")
      }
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
  self.major_wide = None
  self.minor_wide = None
  self.patch_wide = None
  self.sdk_object = None
  self.prerelease_value = None
  self.build_value = None
  self.string_value = None
}

///|
fn Version::parse(self : Version, text : String) -> Unit {
  self.clear()
  // semver 7.7.1 measures the original input, including whitespace.
  if text.length() > 256 {
    return
  }
  let trimmed = semver_js_trim(text)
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
          self.set_components(Some(major), Some(minor), Some(patch))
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
fn semver_js_whitespace(unit : UInt16) -> Bool {
  (unit >= 0x0009 && unit <= 0x000D) ||
  unit == 0x0020 ||
  unit == 0x00A0 ||
  unit == 0x1680 ||
  (unit >= 0x2000 && unit <= 0x200A) ||
  unit == 0x2028 ||
  unit == 0x2029 ||
  unit == 0x202F ||
  unit == 0x205F ||
  unit == 0x3000 ||
  unit == 0xFEFF
}

///|
fn semver_js_trim(text : String) -> String {
  let mut start = 0
  let mut end = text.length()
  while start < end && semver_js_whitespace(text.get(start).unwrap()) {
    start += 1
  }
  while end > start && semver_js_whitespace(text.get(end - 1).unwrap()) {
    end -= 1
  }
  text[start:end].to_owned()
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
fn parse_nonnegative(text : String) -> Int64? {
  if text.length() == 0 || (text.length() > 1 && text.has_prefix("0")) {
    return None
  }
  let mut value : Int64 = 0L
  for ch in text {
    if ch < '0' || ch > '9' {
      return None
    }
    let digit = (ch.to_int() - 48).to_int64()
    // Reject beyond Number.MAX_SAFE_INTEGER before multiplication.
    if value > (9007199254740991L - digit) / 10L {
      return None
    }
    value = value * 10L + digit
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
fn version_int_member(members : Map[String, Json], key : String) -> Int64? {
  match members.get(key) {
    Some(Json::Number(value, ..)) if value >= -9007199254740991.0 &&
      value <= 9007199254740991.0 => {
      let integer = value.to_int64()
      if integer.to_double() == value {
        Some(integer)
      } else {
        None
      }
    }
    Some(Json::String(text)) => parse_nonnegative(text)
    _ => None
  }
}

///|
fn version_i32(value : Int64?) -> Int32? {
  match value {
    Some(n) if n >= -2147483648L && n <= 2147483647L => Some(n.to_int())
    _ => None
  }
}

///|
fn Version::set_components(
  self : Version,
  major : Int64?,
  minor : Int64?,
  patch : Int64?,
) -> Unit {
  self.major_value = version_i32(major)
  self.minor_value = version_i32(minor)
  self.patch_value = version_i32(patch)
  self.major_wide = if self.major_value is None { major } else { None }
  self.minor_wide = if self.minor_value is None { minor } else { None }
  self.patch_wide = if self.patch_value is None { patch } else { None }
}

///|
fn version_sdk_object(members : Map[String, Json]) -> Map[String, Json] {
  let fields : Map[String, Json] = Map([])
  for key in ["raw", "major", "minor", "patch"] {
    if members.get(key) is Some(value) {
      fields.set(key, @property.clone_json(value))
    }
  }
  for key in ["prerelease", "build"] {
    if members.get(key) is Some(value) {
      let encoded = match value {
        Json::Array(_) => {
          let joined = @variable.js_string(value)
          if joined.length() > 0 {
            Json::string(joined)
          } else {
            value
          }
        }
        _ => value
      }
      fields.set(key, @property.clone_json(encoded))
    }
  }
  if members.get("version") is Some(value) {
    fields.set("string", @property.clone_json(value))
  }
  fields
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
/// Full safe-integer semver major component; the legacy Int32 getter returns
/// None for a component that cannot be represented without overflow.
pub fn Version::major_int64(self : Version) -> Int64? {
  match self.major_value {
    Some(value) => Some(value.to_int64())
    None => self.major_wide
  }
}

///|
pub fn Version::minor_int64(self : Version) -> Int64? {
  match self.minor_value {
    Some(value) => Some(value.to_int64())
    None => self.minor_wide
  }
}

///|
pub fn Version::patch_int64(self : Version) -> Int64? {
  match self.patch_value {
    Some(value) => Some(value.to_int64())
    None => self.patch_wide
  }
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
  self.write_known_version_fields(fields)
  Json::object(fields)
}

///|
fn Version::write_known_version_fields(
  self : Version,
  fields : Map[String, Json],
) -> Unit {
  match self.raw_value {
    Some(value) => fields.set("raw", Json::string(value))
    None => ()
  }
  match self.major_int64() {
    Some(value) => fields.set("major", Json::number(value.to_double()))
    None => ()
  }
  match self.minor_int64() {
    Some(value) => fields.set("minor", Json::number(value.to_double()))
    None => ()
  }
  match self.patch_int64() {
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
}

///|
/// Strict SDK projection retains the exact fields and types of a supplied
/// parsed-version object. The legacy view keeps MoonPostman extensions.
pub fn Version::to_sdk_json(self : Version) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.sdk_object {
    Some(object) =>
      object.each(fn(key, value) {
        fields.set(key, @property.clone_json(value))
      })
    None => self.write_known_version_fields(fields)
  }
  Json::object(fields)
}
