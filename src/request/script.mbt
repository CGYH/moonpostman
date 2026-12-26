///|
pub struct Script {
  property : @property.Property
  mut script_type : String?
  mut exec_lines : Array[String]?
  mut source_url : Url?
  mut packages_value : Json?
  mut requests_value : Json?
}

///|
pub fn Script::new(
  definition : Json,
  id_source? : @property.IdSource,
) -> Script {
  let script = {
    property: @property.Property::new(Some(definition)),
    script_type: None,
    exec_lines: None,
    source_url: None,
    packages_value: None,
    requests_value: None,
  }
  ensure_generated_id(script.property, id_source?)
  if @property.json_truthy(definition) {
    script.update(definition)
  }
  script
}

///|
pub fn Script::from_source(source : String) -> Script {
  Script::new(Json::string(source))
}

///|
pub fn Script::from_lines(lines : Array[String]) -> Script {
  Script::new(Json::array(lines.map(Json::string)))
}

///|
pub fn Script::update(self : Script, definition : Json) -> Unit {
  let definition = match definition {
    Json::String(_) | Json::Array(_) => Json::object({ "exec": definition })
    _ => definition
  }
  match definition {
    Json::Object(members) => {
      self.script_type = Some(
        match members.get("type") {
          Some(Json::String(name)) if name.length() > 0 => name
          _ => "text/javascript"
        },
      )
      self.packages_value = members.get("packages")
      self.requests_value = members.get("requests")
      if members.contains("src") {
        let url = Url::new(members.get("src").unwrap_or(Json::null()))
        @property.PropertyOwner::owner_set_parent(url, Some(self))
        self.source_url = Some(url)
      }
      if self.source_url is None && members.contains("exec") {
        self.exec_lines = match members.get("exec") {
          Some(Json::String(source)) => Some(split_script_lines(source))
          Some(Json::Array(lines)) => {
            let result : Array[String] = []
            for line in lines {
              match line {
                Json::String(text) => result.push(text)
                _ => ()
              }
            }
            Some(result)
          }
          _ => None
        }
      }
    }
    _ => ()
  }
}

///|
fn split_script_lines(source : String) -> Array[String] {
  let result : Array[String] = []
  let mut begin = 0
  let mut index = 0
  while index < source.length() {
    if source.get(index) == Some(0x0A) {
      let end = if index > begin && source.get(index - 1) == Some(0x0D) {
        index - 1
      } else {
        index
      }
      result.push(source[begin:end].to_owned())
      begin = index + 1
    }
    index += 1
  }
  result.push(source[begin:].to_owned())
  result
}

///|
pub fn Script::id(self : Script) -> String? {
  self.property.id()
}

///|
pub fn Script::script_type(self : Script) -> String? {
  self.script_type
}

///|
pub fn Script::exec(
  self : Script,
  legacy_src_wins~ : Bool = false,
) -> Array[String]? {
  if legacy_src_wins && self.source_url is Some(_) {
    None
  } else {
    self.exec_lines
  }
}

///|
pub fn Script::src(self : Script) -> Url? {
  self.source_url
}

///|
pub fn Script::packages(self : Script) -> Json? {
  self.packages_value
}

///|
pub fn Script::requests(self : Script) -> Json? {
  self.requests_value
}

///|
pub fn Script::to_source(self : Script) -> String? {
  match self.exec_lines {
    Some(lines) => Some(join_script_lines(lines))
    None => None
  }
}

///|
fn join_script_lines(lines : Array[String]) -> String {
  let builder = StringBuilder(capacity=64)
  for index, line in lines {
    if index > 0 {
      builder.write_char('\n')
    }
    builder.write_string(line)
  }
  builder.to_string()
}

///|
pub fn Script::is_empty(self : Script, legacy_src_wins~ : Bool = false) -> Bool {
  if legacy_src_wins && self.source_url is Some(_) {
    return true
  }
  match self.to_source() {
    Some(source) => source.trim().length() == 0
    None => true
  }
}

///|
pub fn Script::to_json(self : Script) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if !["type", "exec", "src", "packages", "requests"].contains(key) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  match self.script_type {
    Some(name) => fields.set("type", Json::string(name))
    None => ()
  }
  match self.exec_lines {
    Some(lines) => fields.set("exec", Json::array(lines.map(Json::string)))
    None => ()
  }
  match self.source_url {
    Some(url) => fields.set("src", url.to_json())
    None => ()
  }
  match self.packages_value {
    Some(value) => fields.set("packages", value)
    None => ()
  }
  match self.requests_value {
    Some(value) => fields.set("requests", value)
    None => ()
  }
  Json::object(fields)
}

///|
pub impl @property.PropertyOwner for Script with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Script with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Script with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Script with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Script with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Script with fn owner_lookup(self, key) {
  match key {
    "id" => self.property.id().map(Json::string)
    "type" => self.script_type.map(Json::string)
    "exec" =>
      self.exec_lines.map(fn(lines) { Json::array(lines.map(Json::string)) })
    "src" => self.source_url.map(fn(url) { url.to_json() })
    "packages" => self.packages_value
    "requests" => self.requests_value
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Script with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for Script with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
/// Resolves the current full Script model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Script::to_object_resolved(
  self : Script,
  scope? : &@property.PropertyOwner,
  overrides~ : Array[&@property.VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : @property.DynamicVariables,
) -> Json raise @property.PropertyError {
  @property.to_object_resolved_json(
    self.to_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}

///|
pub fn Script::find_substitutions(self : Script) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
