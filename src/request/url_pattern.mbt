///|
pub const URL_MATCH_ALL : String = "<all_urls>"

///|
struct MatchParts {
  protocols : Array[String]
  host : String
  port : String?
  path : String
}

///|
pub struct UrlMatchPattern {
  property : @property.Property
  mut pattern_value : String
  mut parsed : MatchParts?
}

///|
pub fn UrlMatchPattern::new(definition : Json) -> UrlMatchPattern {
  let pattern = {
    property: @property.Property::new(Some(definition)),
    pattern_value: URL_MATCH_ALL,
    parsed: None,
  }
  pattern.update(definition)
  pattern
}

///|
pub fn UrlMatchPattern::from_text(pattern : String) -> UrlMatchPattern {
  UrlMatchPattern::new(Json::string(pattern))
}

///|
pub fn UrlMatchPattern::empty() -> UrlMatchPattern {
  UrlMatchPattern::new(Json::object({}))
}

///|
pub fn UrlMatchPattern::update(
  self : UrlMatchPattern,
  definition : Json,
) -> Unit {
  match definition {
    Json::String(text) => if text.length() > 0 { self.pattern_value = text }
    Json::Object(members) =>
      match members.get("pattern") {
        Some(Json::String(text)) if text.length() > 0 =>
          self.pattern_value = text
        _ => ()
      }
    _ => ()
  }
  self.parsed = parse_match_parts(self.pattern_value)
}

///|
pub fn UrlMatchPattern::pattern(self : UrlMatchPattern) -> String {
  self.pattern_value
}

///|
pub fn UrlMatchPattern::get_protocols(self : UrlMatchPattern) -> Array[String] {
  match self.parsed {
    Some(parts) => parts.protocols.copy()
    None => []
  }
}

///|
pub fn UrlMatchPattern::create_match_pattern(self : UrlMatchPattern) -> Json? {
  match self.parsed {
    Some(parts) =>
      Some(
        Json::object({
          "protocols": Json::array(parts.protocols.map(Json::string)),
          "host": Json::string(parts.host),
          "port": match parts.port {
            Some(value) => Json::string(value)
            None => Json::null()
          },
          "path": Json::string(parts.path),
        }),
      )
    None => None
  }
}

///|
fn parse_match_parts(pattern : String, sdk~ : Bool = false) -> MatchParts? {
  if pattern == URL_MATCH_ALL {
    return None
  }
  let separator = pattern.find("://")
  match separator {
    None => None
    Some(index) => {
      let protocol_text = pattern[:index].to_owned()
      let remainder = pattern[index + 3:].to_owned()
      let slash = remainder.find("/")
      match slash {
        None => None
        Some(path_index) => {
          let authority = remainder[:path_index].to_owned()
          let path = remainder[path_index:].to_owned()
          let protocols : Array[String] = []
          for i, protocol in protocol_text.split("+").to_array() {
            let name = protocol.to_owned()
            if !is_allowed_protocol(name) || (sdk && i > 0 && name == "*") {
              return None
            }
            if protocols.contains(name) {
              if !sdk {
                return None
              }
            } else {
              protocols.push(name)
            }
          }
          let host_port = split_pattern_port(authority)
          let host = host_port.0
          let port = host_port.1
          if !valid_pattern_host(host) ||
            (sdk && (host.contains(":") || sdk_path_line_terminator(path))) {
            return None
          }
          match port {
            Some(value) =>
              if value != "*" && !ascii_digits(value) {
                return None
              }
            None => ()
          }
          Some({ protocols, host, port, path, })
        }
      }
    }
  }
}

///|
fn is_allowed_protocol(protocol : String) -> Bool {
  protocol == "http" ||
  protocol == "https" ||
  protocol == "file" ||
  protocol == "ftp" ||
  protocol == "*"
}

///|
fn valid_pattern_host(host : String) -> Bool {
  if host.length() == 0 || host.contains("/") {
    return false
  }
  if host == "*" {
    return true
  }
  if host.has_prefix("*.") {
    let suffix = host[2:].to_owned()
    return suffix.length() > 0 && !suffix.contains("*")
  }
  !host.contains("*")
}

///|
fn split_pattern_port(authority : String) -> (String, String?) {
  match last_pattern_colon(authority) {
    Some(index) =>
      (authority[:index].to_owned(), Some(authority[index + 1:].to_owned()))
    None => (authority, None)
  }
}

///|
fn last_pattern_colon(text : String) -> Int32? {
  let mut index = text.length() - 1
  while index >= 0 {
    if text.get(index) == Some(0x3A) {
      return Some(index)
    }
    index -= 1
  }
  None
}

///|
fn ascii_digits(text : String) -> Bool {
  if text.length() == 0 {
    return false
  }
  for unit in text {
    if unit < '0' || unit > '9' {
      return false
    }
  }
  true
}

///|
pub fn UrlMatchPattern::test_protocol(
  self : UrlMatchPattern,
  protocol : String,
) -> Bool {
  if !is_allowed_protocol(protocol) || protocol == "*" {
    return false
  }
  match self.parsed {
    Some(parts) =>
      parts.protocols.contains("*") || parts.protocols.contains(protocol)
    None => false
  }
}

///|
pub fn UrlMatchPattern::test_host(
  self : UrlMatchPattern,
  host : String,
) -> Bool {
  match self.parsed {
    Some(parts) =>
      parts.host == "*" ||
      parts.host == host ||
      (
        parts.host.has_prefix("*.") &&
        (
          host == parts.host[2:].to_owned() ||
          host.has_suffix("." + parts.host[2:].to_owned())
        )
      )
    None => false
  }
}

///|
pub fn UrlMatchPattern::test_port(
  self : UrlMatchPattern,
  port : String?,
  protocol? : String,
) -> Bool {
  match self.parsed {
    Some(parts) => {
      let default_port = match protocol {
        Some("http") => Some("80")
        Some("https") => Some("443")
        Some("ftp") => Some("21")
        _ => None
      }
      let expected = match parts.port {
        Some(value) => Some(value)
        None => default_port
      }
      let actual = match port {
        Some(value) => Some(value)
        None => default_port
      }
      match (expected, actual) {
        (None, None) => true
        (Some("*"), _) => true
        (Some(left), Some(right)) => left == right
        _ => false
      }
    }
    None => false
  }
}

///|
pub fn UrlMatchPattern::test_path(
  self : UrlMatchPattern,
  path : String,
) -> Bool {
  match self.parsed {
    Some(parts) => glob_matches(parts.path, path)
    None => false
  }
}

///|
fn glob_matches(pattern : String, text : String) -> Bool {
  // Stars separate fixed-width segments; match each interior segment at
  // its earliest occurrence, leaving the greatest suffix for the rest.
  // Anchor the first and last segments before searching the interior.
  let pn = pattern.length()
  let tn = text.length()
  let mut prefix = 0
  while prefix < pn && pattern.get(prefix) != Some(0x2A) {
    if prefix >= tn || !glob_unit_matches(pattern, prefix, text, prefix) {
      return false
    }
    prefix += 1
  }
  if prefix == pn {
    return prefix == tn
  }
  let mut end_pattern = pn
  let mut end_text = tn
  while end_pattern > prefix && pattern.get(end_pattern - 1) != Some(0x2A) {
    if end_text <= prefix ||
      !glob_unit_matches(pattern, end_pattern - 1, text, end_text - 1) {
      return false
    }
    end_pattern -= 1
    end_text -= 1
  }
  let mut pi = prefix
  let mut ti = prefix
  while pi < end_pattern {
    if pattern.get(pi) == Some(0x2A) {
      pi += 1
      continue
    }
    let begin = pi
    let mut has_question = false
    while pi < end_pattern && pattern.get(pi) != Some(0x2A) {
      if pattern.get(pi) == Some(0x3F) {
        has_question = true
      }
      pi += 1
    }
    let found = if has_question {
      glob_find_question(pattern, begin, pi, text, ti, end_text)
    } else {
      glob_find_literal(pattern, begin, pi, text, ti, end_text)
    }
    match found {
      Some(next) => ti = next
      None => return false
    }
  }
  true
}

///|
fn glob_unit_matches(
  pattern : String,
  pi : Int32,
  text : String,
  ti : Int32,
) -> Bool {
  pattern.get(pi) == Some(0x3F) || pattern.get(pi) == text.get(ti)
}

///|
// KMP searches the literal segment in linear time, even on repeated prefixes.
fn glob_find_literal(
  pattern : String,
  begin : Int32,
  end : Int32,
  text : String,
  from : Int32,
  limit : Int32,
) -> Int32? {
  let len = end - begin
  if len > limit - from {
    return None
  }
  let fallback : Array[Int32] = Array::make(len, 0)
  let mut matched = 0
  for i in 1..<len {
    while matched > 0 && pattern.get(begin + i) != pattern.get(begin + matched) {
      matched = fallback[matched - 1]
    }
    if pattern.get(begin + i) == pattern.get(begin + matched) {
      matched += 1
    }
    fallback[i] = matched
  }
  matched = 0
  for i in from..<limit {
    while matched > 0 && text.get(i) != pattern.get(begin + matched) {
      matched = fallback[matched - 1]
    }
    if text.get(i) == pattern.get(begin + matched) {
      matched += 1
    }
    if matched == len {
      return Some(i + 1)
    }
  }
  None
}

///|
// Shift-And for segments containing '?'. Sparse per-word character masks
// preserve UTF-16 code-unit semantics without allocating alphabet × length.
fn glob_find_question(
  pattern : String,
  begin : Int32,
  end : Int32,
  text : String,
  from : Int32,
  limit : Int32,
) -> Int32? {
  let len = end - begin
  if len > limit - from {
    return None
  }
  let words = (len - 1) / 64 + 1
  let masks : Array[Map[UInt16, UInt64]] = Array(capacity=words)
  let any : Array[UInt64] = Array::make(words, 0UL)
  let state : Array[UInt64] = Array::make(words, 0UL)
  for _ in 0..<words {
    masks.push(Map([]))
  }
  for i in 0..<len {
    let ch = pattern.get(begin + i).unwrap()
    let word = i / 64
    let bit = 1UL << (i % 64)
    if ch == 0x3F {
      any[word] = any[word] | bit
    } else {
      masks[word].set(ch, masks[word].get(ch).unwrap_or(0UL) | bit)
    }
  }
  let final_bit = 1UL << ((len - 1) % 64)
  for i in from..<limit {
    let ch = text.get(i).unwrap()
    let mut carry = 1UL
    for word in 0..<words {
      let old = state[word]
      state[word] = ((old << 1) | carry) &
        (any[word] | masks[word].get(ch).unwrap_or(0UL))
      carry = old >> 63
    }
    if (state[words - 1] & final_bit) != 0UL {
      return Some(i + 1)
    }
  }
  None
}

///|
pub fn UrlMatchPattern::matches_url(
  self : UrlMatchPattern,
  text : String,
) -> Bool {
  if self.pattern_value == URL_MATCH_ALL {
    return true
  }
  if self.parsed is None {
    return false
  }
  let url = Url::from_text(text)
  self.test_protocol(url.protocol().unwrap_or("")) &&
  self.test_host(url.get_host()) &&
  self.test_port(url.port_text(), protocol=url.protocol().unwrap_or("")) &&
  self.test_path(url.get_path())
}

///|
pub fn UrlMatchPattern::to_string(self : UrlMatchPattern) -> String {
  self.pattern_value
}

///|
pub fn UrlMatchPattern::to_json(self : UrlMatchPattern) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if key != "pattern" {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  fields.set("pattern", Json::string(self.pattern_value))
  Json::object(fields)
}

///|
pub struct UrlMatchPatternList {
  items : @property.PropertyList[UrlMatchPattern]
}

///|
pub fn UrlMatchPatternList::new(
  parent? : &@property.PropertyOwner,
  values? : Array[Json],
) -> UrlMatchPatternList {
  let patterns : Array[UrlMatchPattern] = []
  match values {
    Some(definitions) =>
      for definition in definitions {
        patterns.push(UrlMatchPattern::new(definition))
      }
    None => ()
  }
  {
    items: @property.PropertyList::new(
      parent?,
      options=@property.ListOptions::new(index_key="pattern"),
      populate=patterns,
    ),
  }
}

///|
pub fn UrlMatchPatternList::matches_url(
  self : UrlMatchPatternList,
  text : String,
) -> Bool {
  for pattern in self.items.all() {
    if pattern.pattern() == URL_MATCH_ALL {
      return true
    }
  }
  for pattern in self.items.all() {
    if pattern.matches_url(text) {
      return true
    }
  }
  false
}

///|
pub fn UrlMatchPatternList::count(self : UrlMatchPatternList) -> Int32 {
  self.items.count()
}

///|
pub fn UrlMatchPatternList::all(
  self : UrlMatchPatternList,
) -> Array[UrlMatchPattern] {
  self.items.all()
}

///|
pub fn UrlMatchPatternList::add(
  self : UrlMatchPatternList,
  pattern : UrlMatchPattern,
) -> Unit {
  self.items.add(pattern)
}

///|
pub fn UrlMatchPatternList::to_json(self : UrlMatchPatternList) -> Json {
  self.items.to_json()
}

///|
pub impl @property.PropertyItem for UrlMatchPattern with fn item_index_value(
  self,
  key,
) {
  match key {
    "pattern" => Some(self.pattern_value)
    _ => None
  }
}

///|
pub impl @property.PropertyItem for UrlMatchPattern with fn item_value(self) {
  Json::string(self.pattern_value)
}

///|
pub impl @property.PropertyItem for UrlMatchPattern with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for UrlMatchPattern with fn item_disabled(self) {
  self.property.is_disabled()
}

///|
pub impl @property.PropertyItem for UrlMatchPattern with fn item_supports_update(
  _self,
) {
  true
}

///|
pub impl @property.PropertyItem for UrlMatchPattern with fn item_update(
  self,
  source,
) {
  self.update(source.to_json())
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_raw_parent(
  self,
) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_is_list(
  _self,
) {
  false
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_lookup(
  self,
  key,
) {
  if key == "pattern" {
    Some(Json::string(self.pattern_value))
  } else {
    None
  }
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_variables(
  self,
) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyOwner for UrlMatchPattern with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_raw_parent(
  self,
) {
  @property.PropertyOwner::owner_raw_parent(self.items)
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.items, parent)
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_is_list(
  _self,
) {
  true
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_lookup(
  _self,
  _key,
) {
  None
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_variables(
  _self,
) {
  None
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for UrlMatchPatternList with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.items, target)
}

///|
/// Resolves the current full UrlMatchPattern model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn UrlMatchPattern::to_object_resolved(
  self : UrlMatchPattern,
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
pub fn UrlMatchPattern::find_substitutions(
  self : UrlMatchPattern,
) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
