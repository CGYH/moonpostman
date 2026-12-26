///|
priv struct UrlReplacement {
  normalized_index : Int32
  value : String
}

///|
priv struct UrlField {
  mut value : Array[String]
  mut present : Bool
  mut begin : Int32
}

///|
fn UrlField::new() -> UrlField {
  { value: [], present: false, begin: 0, }
}

///|
fn UrlField::set(
  self : UrlField,
  value : Array[String],
  begin : Int32,
  _end : Int32,
) -> Unit {
  self.value = value
  self.present = true
  self.begin = begin
}

///|
fn UrlField::present(self : UrlField) -> Bool {
  self.present
}

///|
priv struct UrlParts {
  auth : Json?
  protocol : String?
  port : Json?
  path : Array[String]?
  hash : String?
  host : Array[String]?
  query : Array[Json]?
  variables : Array[Json]?
}

///|
fn parse_url_text(text : String) -> UrlParts {
  let original = trim_url_left(text)
  if original.length() == 0 {
    return {
      auth: None,
      protocol: None,
      port: None,
      path: None,
      hash: None,
      host: None,
      query: None,
      variables: None,
    }
  }
  let replacements : Array[UrlReplacement] = []
  let mut normalized = normalize_url_variables(original, replacements)
  let protocol_field = UrlField::new()
  let auth_field = UrlField::new()
  let host_field = UrlField::new()
  let port_field = UrlField::new()
  let mut port_raw_value : String? = None
  let path_field = UrlField::new()
  let query_field = UrlField::new()
  let hash_field = UrlField::new()
  let mut pointer = 0
  let mut length = normalized.length()

  match normalized.find("#") {
    Some(index) => {
      hash_field.set(
        [normalized[index + 1:].to_owned()],
        pointer + index + 1,
        pointer + length,
      )
      normalized = normalized[:index].to_owned()
      length = index
    }
    None => ()
  }
  match normalized.find("?") {
    Some(index) => {
      query_field.set(
        split_literal(normalized[index + 1:].to_owned(), '&'),
        pointer + index + 1,
        pointer + length,
      )
      normalized = normalized[:index].to_owned()
      length = index
    }
    None => ()
  }

  normalized = normalized.replace_all(old="\\", new="/")
  match normalized.find("://") {
    Some(index) => {
      protocol_field.set(
        [normalized[:index].to_owned()],
        pointer,
        pointer + index,
      )
      normalized = normalized[index + 3:].to_owned()
      length -= index + 3
      pointer += index + 3
      let previous_length = normalized.length()
      let mut leading = 0
      while leading < normalized.length() &&
            normalized.get(leading) == Some(0x2F) {
        leading += 1
      }
      if leading > 0 {
        let keep = if protocol_field.value[0].to_lower() == "file" {
          1
        } else {
          0
        }
        normalized = normalized[leading - keep:].to_owned()
        length = normalized.length()
        pointer += previous_length - length
      }
    }
    None => ()
  }
  match normalized.find("/") {
    Some(index) => {
      path_field.set(
        split_literal(normalized[index + 1:].to_owned(), '/'),
        pointer + index + 1,
        pointer + length,
      )
      normalized = normalized[:index].to_owned()
      length = index
    }
    None => ()
  }
  match last_char(normalized, '@') {
    Some(index) => {
      let auth = normalized[:index].to_owned()
      let auth_values = match auth.find(":") {
        Some(separator) =>
          [auth[:separator].to_owned(), auth[separator + 1:].to_owned()]
        None => [auth]
      }
      auth_field.set(auth_values, pointer, pointer + index)
      normalized = normalized[index + 1:].to_owned()
      length -= index + 1
      pointer += index + 1
    }
    None => ()
  }
  match last_char(normalized, ':') {
    Some(index) => {
      let candidate = normalized[index + 1:].to_owned()
      if !candidate.contains("]") {
        port_raw_value = Some(candidate)
        port_field.set([candidate], pointer + index + 1, pointer + length)
        normalized = normalized[:index].to_owned()
        length = index
      }
    }
    None => ()
  }
  if normalized.length() > 0 {
    host_field.set(split_literal(normalized, '.'), pointer, pointer + length)
  }

  if replacements.length() > 0 {
    restore_url_field(protocol_field, replacements)
    restore_url_field(host_field, replacements)
    restore_url_field(port_field, replacements)
    restore_url_field(path_field, replacements)
    restore_url_field(query_field, replacements)
    restore_url_field(hash_field, replacements)
  }

  let auth = if auth_field.present() &&
    !(auth_field.begin == 0 && join(auth_field.value, ":").length() == 0) {
    let restored = restore_url_segment(
      join(auth_field.value, ":"),
      auth_field.begin,
      auth_field.begin + join(auth_field.value, ":").length() + 1,
      replacements,
    )
    let credentials = match restored.find(":") {
      Some(index) =>
        [restored[:index].to_owned(), restored[index + 1:].to_owned()]
      None => [restored]
    }
    let fields : Map[String, Json] = Map([])
    fields.set("user", Json::string(credentials[0]))
    if auth_field.value.length() > 1 {
      fields.set("password", Json::string(credentials[1]))
    }
    Some(Json::object(fields))
  } else {
    None
  }
  let query = if query_field.present() {
    let params : Array[Json] = []
    for index, part in query_field.value {
      params.push(
        if part.length() == 0 && index < query_field.value.length() - 1 {
          Json::object({ "key": Json::null(), "value": Json::null() })
        } else {
          Json::object(QueryParam::parse_single(part))
        },
      )
    }
    Some(params)
  } else {
    None
  }
  let variables = if path_field.present() {
    let keys : Map[String, Bool] = Map([])
    let definitions : Array[Json] = []
    for segment in path_field.value {
      match parse_path_variable(segment) {
        Some(key) =>
          if !keys.contains(key) {
            keys.set(key, true)
            definitions.push(Json::object({ "key": Json::string(key) }))
          }
        None => ()
      }
    }
    if definitions.length() > 0 {
      Some(definitions)
    } else {
      None
    }
  } else {
    None
  }
  {
    auth,
    protocol: if protocol_field.present() {
      Some(protocol_field.value[0])
    } else {
      None
    },
    port: if port_field.present() &&
      (port_field.value[0].length() > 0 || port_raw_value == Some("")) {
      Some(Json::string(port_field.value[0]))
    } else {
      None
    },
    path: if path_field.present() {
      Some(path_field.value)
    } else {
      None
    },
    hash: if hash_field.present() {
      Some(hash_field.value[0])
    } else {
      None
    },
    host: if host_field.present() {
      Some(host_field.value)
    } else {
      None
    },
    query,
    variables,
  }
}

///|
fn normalize_url_variables(
  text : String,
  replacements : Array[UrlReplacement],
) -> String {
  let builder = StringBuilder(capacity=text.length())
  let mut pointer = 0
  let mut normalized_index = 0
  while pointer < text.length() {
    match variable_at(text, pointer) {
      Some(end) => {
        let value = text[pointer:end].to_owned()
        replacements.push({ normalized_index, value, })
        builder.write_char('_')
        pointer = end
        normalized_index += 1
      }
      None => {
        builder.write_char(
          Int32::unsafe_to_char(text.get(pointer).unwrap().to_int()),
        )
        pointer += 1
        normalized_index += 1
      }
    }
  }
  builder.to_string()
}

///|
fn restore_url_field(
  field : UrlField,
  replacements : Array[UrlReplacement],
) -> Unit {
  if !field.present() {
    return
  }
  let mut begin = field.begin
  for index, segment in field.value {
    let end = begin + segment.length()
    field.value[index] = restore_url_segment(segment, begin, end, replacements)
    begin = end + 1
  }
}

///|
fn restore_url_segment(
  text : String,
  begin : Int32,
  end : Int32,
  replacements : Array[UrlReplacement],
) -> String {
  if text.length() == 0 {
    return text
  }
  // Replacements are sorted by normalized offset. Start at the first
  // possible match instead of rescanning all preceding URL variables.
  let mut lower = 0
  let mut upper = replacements.length()
  while lower < upper {
    let mid = lower + (upper - lower) / 2
    if replacements[mid].normalized_index < begin {
      lower = mid + 1
    } else {
      upper = mid
    }
  }
  if lower == replacements.length() ||
    replacements[lower].normalized_index >= end {
    return text
  }
  let builder = StringBuilder(capacity=text.length())
  let mut pointer = 0
  for i in lower..<replacements.length() {
    let replacement = replacements[i]
    if replacement.normalized_index >= end {
      break
    }
    let index = replacement.normalized_index - begin
    builder.write_string(text[pointer:index].to_owned())
    builder.write_string(replacement.value)
    pointer = index + 1
  }
  builder.write_string(text[pointer:].to_owned())
  builder.to_string()
}

///|
fn split_host(host : String) -> Array[String] {
  let result : Array[String] = []
  let mut begin = 0
  let mut index = 0
  while index < host.length() {
    match variable_at(host, index) {
      Some(end) => index = end
      None => {
        if host.get(index) == Some(0x2E) {
          result.push(host[begin:index].to_owned())
          begin = index + 1
        }
        index += 1
      }
    }
  }
  result.push(host[begin:].to_owned())
  result
}

///|
fn split_literal(text : String, separator : Char) -> Array[String] {
  let result : Array[String] = []
  let mut begin = 0
  let mut index = 0
  while index < text.length() {
    if text.get(index) == Some(separator.to_int().to_uint16()) {
      result.push(text[begin:index].to_owned())
      begin = index + 1
    }
    index += 1
  }
  result.push(text[begin:].to_owned())
  result
}

///|
fn last_char(text : String, separator : Char) -> Int32? {
  let mut index = text.length() - 1
  while index >= 0 {
    if text.get(index) == Some(separator.to_int().to_uint16()) {
      return Some(index)
    }
    index -= 1
  }
  None
}

///|
fn trim_url_left(text : String) -> String {
  let trimmed = text.trim().to_owned()
  let trailing_start = find_trailing_whitespace(text)
  trimmed + text[trailing_start:].to_owned()
}

///|
fn find_trailing_whitespace(text : String) -> Int32 {
  let mut index = text.length()
  while index > 0 {
    match text.get(index - 1) {
      Some(0x09 | 0x0A | 0x0B | 0x0C | 0x0D | 0x20) => index -= 1
      _ => break
    }
  }
  index
}
