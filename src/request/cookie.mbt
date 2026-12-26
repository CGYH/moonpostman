///|
pub struct Cookie {
  base : @property.PropertyBase
  mut name_value : String?
  mut expires_value : Json?
  mut max_age_value : Double?
  mut domain_value : String?
  mut path_value : String?
  mut secure_value : Bool?
  mut http_only_value : Bool?
  mut host_only_value : Bool?
  mut session_value : Bool?
  mut cookie_value : String?
  mut extensions_value : Array[Json]?
}

///|
pub fn Cookie::new(definition : Json) -> Cookie {
  let cookie = {
    base: @property.PropertyBase::new(Some(definition)),
    name_value: None,
    expires_value: None,
    max_age_value: None,
    domain_value: None,
    path_value: None,
    secure_value: None,
    http_only_value: None,
    host_only_value: None,
    session_value: None,
    cookie_value: None,
    extensions_value: None,
  }
  cookie.base.retain_extensions(definition, [
    "name", "key", "expires", "maxAge", "domain", "path", "secure", "httpOnly", "hostOnly",
    "session", "value", "extensions",
  ])
  match definition {
    Json::String(text) => cookie.update(Cookie::parse(text))
    _ => if @property.json_truthy(definition) { cookie.update(definition) }
  }
  cookie
}

///|
pub fn Cookie::from_text(text : String) -> Cookie {
  Cookie::new(Json::string(text))
}

///|
pub fn Cookie::update(self : Cookie, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      self.name_value = match members.get("name") {
        Some(Json::String(text)) => Some(text)
        _ =>
          match members.get("key") {
            Some(Json::String(text)) => Some(text)
            _ => None
          }
      }
      self.expires_value = members.get("expires")
      self.max_age_value = match members.get("maxAge") {
        Some(value) => Some(@variable.js_number(@variable.Value(value)))
        None => None
      }
      self.domain_value = string_or_none(members, "domain")
      self.path_value = string_or_none(members, "path")
      self.secure_value = bool_member(members, "secure")
      self.http_only_value = bool_member(members, "httpOnly")
      self.host_only_value = bool_member(members, "hostOnly")
      self.session_value = bool_member(members, "session")
      self.cookie_value = match members.get("value") {
        Some(Json::String(text)) if text.length() > 0 =>
          Some(ensure_encoded(text))
        _ => None
      }
      self.extensions_value = match members.get("extensions") {
        Some(Json::Array(items)) => Some(items)
        _ => None
      }
    }
    _ => ()
  }
}

///|
fn string_or_none(members : Map[String, Json], key : String) -> String? {
  match members.get(key) {
    Some(Json::String(text)) => Some(text)
    _ => None
  }
}

///|
fn bool_member(members : Map[String, Json], key : String) -> Bool? {
  if members.contains(key) {
    Some(@property.json_truthy(members.get(key).unwrap_or(Json::null())))
  } else {
    None
  }
}

///|
pub fn Cookie::parse(text : String) -> Json {
  let fields : Map[String, Json] = Map([])
  let extensions : Array[Json] = []
  let pairs = text.split(";").to_array()
  for index, raw in pairs {
    let pair = raw.to_owned().trim().to_owned()
    let (key, value) = Cookie::split_param(pair)
    if index == 0 {
      fields.set("key", key)
      fields.set("value", value)
    } else {
      let name = match key {
        Json::String(text) => text.to_lower()
        _ => ""
      }
      match name {
        "httponly" => fields.set("httpOnly", value)
        "secure" => fields.set("secure", value)
        "domain" => fields.set("domain", value)
        "path" => fields.set("path", value)
        "max-age" => fields.set("maxAge", value)
        "session" => fields.set("session", value)
        "expires" => fields.set("expires", value)
        _ => extensions.push(Json::object({ "key": key, "value": value }))
      }
    }
  }
  if extensions.length() > 0 {
    fields.set("extensions", Json::array(extensions))
  }
  if !fields.contains("domain") {
    fields.set("hostOnly", Json::boolean(true))
  }
  Json::object(fields)
}

///|
pub fn Cookie::split_param(param : String) -> (Json, Json) {
  let index = param.find("=")
  let key = match index {
    Some(position) =>
      Json::string(param[:position].to_owned().trim().to_owned())
    None => Json::string(param.trim().to_owned())
  }
  let value = match index {
    Some(position) => {
      let mut value = param[position + 1:].to_owned().trim().to_owned()
      if value.has_prefix("\"") {
        value = value[1:].to_owned()
        if value.has_suffix("\"") && value.length() > 0 {
          value = value[:value.length() - 1].to_owned()
        }
      }
      Json::string(value)
    }
    None => Json::boolean(true)
  }
  (key, value)
}

///|
fn ensure_encoded(text : String) -> String {
  percent_encode_component(text)
}

///|
pub fn Cookie::value_of(self : Cookie) -> String {
  match self.cookie_value {
    Some(value) => percent_decode(value).unwrap_or(value)
    None => "undefined"
  }
}

///|
pub fn Cookie::value(self : Cookie) -> String? {
  self.cookie_value
}

///|
pub fn Cookie::name(self : Cookie) -> String? {
  self.name_value
}

///|
pub fn Cookie::expires(self : Cookie) -> Json? {
  self.expires_value
}

///|
pub fn Cookie::domain(self : Cookie) -> String? {
  self.domain_value
}

///|
pub fn Cookie::path(self : Cookie) -> String? {
  self.path_value
}

///|
pub fn Cookie::host_only(self : Cookie) -> Bool? {
  self.host_only_value
}

///|
pub fn Cookie::http_only(self : Cookie) -> Bool? {
  self.http_only_value
}

///|
pub fn Cookie::secure(self : Cookie) -> Bool? {
  self.secure_value
}

///|
pub fn Cookie::session(self : Cookie) -> Bool? {
  self.session_value
}

///|
pub fn Cookie::unparse_single(cookie : Cookie) -> String {
  let value = cookie.cookie_value.unwrap_or("")
  match cookie.name_value {
    Some(name) if name.length() > 0 => name + "=" + value
    _ => value
  }
}

///|
pub fn Cookie::unparse(cookies : Array[Cookie]) -> String {
  let builder = StringBuilder(capacity=32)
  for index, cookie in cookies {
    if index > 0 {
      builder.write_string("; ")
    }
    builder.write_string(Cookie::unparse_single(cookie))
  }
  builder.to_string()
}

///|
/// Static SDK spelling for the Set-Cookie header serializer.
pub fn Cookie::stringify(cookie : Cookie) -> String {
  cookie.to_string()
}

///|
pub fn Cookie::to_string(self : Cookie) -> String {
  let builder = StringBuilder(capacity=64)
  builder.write_string(Cookie::unparse_single(self))
  match self.expires_value {
    Some(value) if @property.json_truthy(value) => {
      let formatted = match value {
        Json::String(text) =>
          match format_cookie_date(text) {
            Some(value) => Some(value)
            None => None
          }
        _ => Some(@variable.js_string(value))
      }
      match formatted {
        Some(value) =>
          if value.length() > 0 {
            builder.write_string("; Expires=" + value)
          }
        None => ()
      }
    }
    _ => ()
  }
  match self.max_age_value {
    Some(value) if value != 0.0 && value != 1.0 / 0.0 && value == value =>
      builder.write_string(
        "; Max-Age=" + @variable.js_string(Json::number(value)),
      )
    _ => ()
  }
  if self.domain_value is Some(_) && self.host_only_value != Some(true) {
    builder.write_string("; Domain=" + self.domain_value.unwrap())
  }
  match self.path_value {
    Some(path) if path.length() > 0 => builder.write_string("; Path=" + path)
    _ => ()
  }
  if self.secure_value == Some(true) {
    builder.write_string("; Secure")
  }
  if self.http_only_value == Some(true) {
    builder.write_string("; HttpOnly")
  }
  match self.extensions_value {
    Some(items) =>
      for item in items {
        match item {
          Json::Object(members) => {
            let key = @variable.js_string(
              members.get("key").unwrap_or(Json::null()),
            )
            let value = members.get("value").unwrap_or(Json::null())
            builder.write_string("; " + key)
            if value != Json::boolean(true) {
              builder.write_string("=" + @variable.js_string(value))
            }
          }
          _ => ()
        }
      }
    None => ()
  }
  builder.to_string()
}

///|
pub fn Cookie::to_json(self : Cookie) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.base.to_json() {
    Json::Object(members) => members.each(fn(k, v) { fields.set(k, v) })
    _ => ()
  }
  match self.name_value {
    Some(value) => fields.set("name", Json::string(value))
    None => ()
  }
  match self.expires_value {
    Some(value) => fields.set("expires", value)
    None => ()
  }
  match self.max_age_value {
    Some(value) => fields.set("maxAge", Json::number(value))
    None => ()
  }
  match self.domain_value {
    Some(value) => fields.set("domain", Json::string(value))
    None => ()
  }
  match self.path_value {
    Some(value) => fields.set("path", Json::string(value))
    None => ()
  }
  match self.secure_value {
    Some(value) => fields.set("secure", Json::boolean(value))
    None => ()
  }
  match self.http_only_value {
    Some(value) => fields.set("httpOnly", Json::boolean(value))
    None => ()
  }
  match self.host_only_value {
    Some(value) => fields.set("hostOnly", Json::boolean(value))
    None => ()
  }
  match self.session_value {
    Some(value) => fields.set("session", Json::boolean(value))
    None => ()
  }
  match self.cookie_value {
    Some(value) => fields.set("value", Json::string(value))
    None => ()
  }
  match self.extensions_value {
    Some(value) => fields.set("extensions", Json::array(value))
    None => ()
  }
  Json::object(fields)
}

///|
fn format_cookie_date(text : String) -> String? {
  let trimmed = text.trim().to_owned()
  match parse_iso_cookie_date(trimmed) {
    Some(parts) => format_cookie_utc(parts)
    None => {
      let pieces : Array[String] = []
      for
        piece in trimmed
        .replace_all(old=",", new=" ")
        .replace_all(old="-", new=" ")
        .split(" ")
        .to_array() {
        if piece.length() > 0 {
          pieces.push(piece.to_owned())
        }
      }
      let mut month_index : Int32? = None
      for index, piece in pieces {
        if month_number(piece) is Some(_) {
          month_index = Some(index)
        }
      }
      let month_pos = match month_index {
        Some(value) => value
        None => return None
      }
      if month_pos < 1 || month_pos + 2 >= pieces.length() {
        return None
      }
      let day_number = parse_unsigned(pieces[month_pos - 1])
      let month_number_value = month_number(pieces[month_pos]).unwrap()
      let year_number = parse_unsigned(pieces[month_pos + 1])
      let time_pos = month_pos + 2
      let time_parts = pieces[time_pos].split(":").to_array()
      if time_parts.length() != 3 {
        return None
      }
      let hour = parse_unsigned(time_parts[0].to_owned())
      let minute = parse_unsigned(time_parts[1].to_owned())
      let second = parse_unsigned(time_parts[2].to_owned())
      let zone = if time_pos + 1 < pieces.length() {
        Some(pieces[time_pos + 1])
      } else {
        None
      }
      let offset = match zone {
        Some(value) =>
          match timezone_minutes(value) {
            Some(value) => value
            None => return None
          }
        None => 0
      }
      match
        make_cookie_utc(
          year_number, month_number_value, day_number, hour, minute, second, offset,
        ) {
        Some(parts) => format_cookie_utc(parts)
        None => None
      }
    }
  }
}

///|
fn parse_iso_cookie_date(
  text : String,
) -> (Int32, Int32, Int32, Int32, Int32, Int32, Int32)? {
  if text.length() < 10 || text[4:5] != "-" || text[7:8] != "-" {
    return None
  }
  let year = parse_unsigned(text[:4].to_owned())
  let month = parse_unsigned(text[5:7].to_owned())
  let day = parse_unsigned(text[8:10].to_owned())
  let rest = text[10:].to_owned()
  let mut time_text = ""
  let mut offset = 0
  if rest.length() == 0 {
    ()
  } else if rest == "Z" || rest == "z" {
    ()
  } else if rest.has_prefix("T") || rest.has_prefix("t") {
    time_text = rest[1:].to_owned()
  } else {
    return None
  }
  if time_text.length() > 0 &&
    (time_text.has_suffix("Z") || time_text.has_suffix("z")) {
    time_text = time_text[:time_text.length() - 1].to_owned()
  }
  let plus = time_text.find("+").unwrap_or(-1)
  let minus = time_text.find("-").unwrap_or(-1)
  let sign_index = if plus >= 0 { plus } else { minus }
  if sign_index >= 0 {
    let zone_text = time_text[sign_index:].to_owned()
    match timezone_minutes(zone_text) {
      Some(value) => offset = value
      None => return None
    }
    time_text = time_text[:sign_index].to_owned()
  }
  let mut hour = 0
  let mut minute = 0
  let mut second = 0
  if time_text.length() > 0 {
    let dot = time_text.find(".").unwrap_or(-1)
    let clock = if dot >= 0 { time_text[:dot].to_owned() } else { time_text }
    let clock_parts = clock.split(":").to_array()
    if clock_parts.length() != 3 {
      return None
    }
    hour = parse_unsigned(clock_parts[0].to_owned())
    minute = parse_unsigned(clock_parts[1].to_owned())
    second = parse_unsigned(clock_parts[2].to_owned())
  }
  make_cookie_utc(year, month, day, hour, minute, second, offset)
}

///|
fn make_cookie_utc(
  year : Int32,
  month : Int32,
  day : Int32,
  hour : Int32,
  minute : Int32,
  second : Int32,
  offset_minutes : Int32,
) -> (Int32, Int32, Int32, Int32, Int32, Int32, Int32)? {
  if year < 0 ||
    month < 1 ||
    month > 12 ||
    day < 1 ||
    day > 31 ||
    hour > 23 ||
    minute > 59 ||
    second > 59 {
    return None
  }
  let days = days_from_civil(year, month, day)
  let seconds = days * 86400L +
    (hour * 3600 + minute * 60 + second - offset_minutes * 60).to_int64()
  let utc = civil_from_days((seconds / 86400L).to_int())
  let remaining = (seconds % 86400L).to_int()
  Some(
    (
      utc.0,
      utc.1,
      utc.2,
      remaining / 3600,
      remaining % 3600 / 60,
      remaining % 60,
      utc.3,
    ),
  )
}

///|
fn format_cookie_utc(
  parts : (Int32, Int32, Int32, Int32, Int32, Int32, Int32),
) -> String? {
  let (year, month, day, hour, minute, second, weekday) = parts
  Some(
    weekday_name(weekday) +
    ", " +
    two_digits(day) +
    " " +
    month_name(month) +
    " " +
    year.to_string() +
    " " +
    two_digits(hour) +
    ":" +
    two_digits(minute) +
    ":" +
    two_digits(second) +
    " GMT",
  )
}

///|
fn parse_unsigned(text : String) -> Int32 {
  let mut value = 0
  for ch in text {
    if ch < '0' || ch > '9' {
      return -1
    }
    value = value * 10 + (ch.to_int() - 48)
  }
  value
}

///|
fn month_number(text : String) -> Int32? {
  match text.to_lower() {
    "jan" => Some(1)
    "feb" => Some(2)
    "mar" => Some(3)
    "apr" => Some(4)
    "may" => Some(5)
    "jun" => Some(6)
    "jul" => Some(7)
    "aug" => Some(8)
    "sep" => Some(9)
    "oct" => Some(10)
    "nov" => Some(11)
    "dec" => Some(12)
    _ => None
  }
}

///|
fn month_name(month : Int32) -> String {
  match month {
    1 => "Jan"
    2 => "Feb"
    3 => "Mar"
    4 => "Apr"
    5 => "May"
    6 => "Jun"
    7 => "Jul"
    8 => "Aug"
    9 => "Sep"
    10 => "Oct"
    11 => "Nov"
    _ => "Dec"
  }
}

///|
fn timezone_minutes(text : String) -> Int32? {
  match text.to_lower() {
    "gmt" | "utc" | "z" => Some(0)
    "est" => Some(-300)
    "edt" => Some(-240)
    "cst" => Some(-360)
    "cdt" => Some(-300)
    "mst" => Some(-420)
    "mdt" => Some(-360)
    "pst" => Some(-480)
    "pdt" => Some(-420)
    _ => {
      if text.length() < 2 {
        return None
      }
      let sign = if text.has_prefix("+") {
        1
      } else if text.has_prefix("-") {
        -1
      } else {
        return None
      }
      let body = text[1:].to_owned()
      let hours = if body.contains(":") {
        match parse_signed_offset(body) {
          Some(value) => value
          None => return None
        }
      } else if body.length() >= 4 {
        let h = parse_unsigned(body[:2].to_owned())
        let m = parse_unsigned(body[2:4].to_owned())
        if h < 0 || m < 0 || m > 59 {
          return None
        }
        h * 60 + m
      } else {
        let h = parse_unsigned(body)
        if h < 0 {
          return None
        }
        h * 60
      }
      Some(sign * hours)
    }
  }
}

///|
fn parse_signed_offset(text : String) -> Int32? {
  let parts = text.split(":").to_array()
  if parts.length() != 2 {
    return None
  }
  let hours = parse_unsigned(parts[0].to_owned())
  let minutes = parse_unsigned(parts[1].to_owned())
  if hours < 0 || minutes < 0 || minutes > 59 {
    return None
  }
  Some(hours * 60 + minutes)
}

///|

///|
fn days_from_civil(year : Int32, month : Int32, day : Int32) -> Int64 {
  let y = if month <= 2 { year - 1 } else { year }
  let adjusted_year = if y >= 0 { y } else { y - 399 }
  let era = adjusted_year / 400
  let yoe = y - era * 400
  let offset = if month > 2 { -3 } else { 9 }
  let mp = month + offset
  let doy = (153 * mp + 2) / 5 + day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  (era * 146097 + doe - 719468).to_int64()
}

///|
fn civil_from_days(days : Int32) -> (Int32, Int32, Int32, Int32) {
  let z = days + 719468
  let adjusted_days = if z >= 0 { z } else { z - 146096 }
  let era = adjusted_days / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let day = doy - (153 * mp + 2) / 5 + 1
  let month_offset = if mp < 10 { 3 } else { -9 }
  let month = mp + month_offset
  let year = if month <= 2 { y + 1 } else { y }
  let weekday = (days + 4) % 7
  let normalized_weekday = if weekday < 0 { weekday + 7 } else { weekday }
  (year, month, day, normalized_weekday)
}

///|
fn weekday_name(day : Int32) -> String {
  match day {
    0 => "Sun"
    1 => "Mon"
    2 => "Tue"
    3 => "Wed"
    4 => "Thu"
    5 => "Fri"
    _ => "Sat"
  }
}

///|
fn two_digits(value : Int32) -> String {
  if value < 10 {
    "0" + value.to_string()
  } else {
    value.to_string()
  }
}

///|
pub struct CookieList {
  items : @property.PropertyList[Cookie]
}

///|
pub fn CookieList::new(
  parent? : &@property.PropertyOwner,
  values? : Array[Json],
) -> CookieList {
  let cookies : Array[Cookie] = []
  match values {
    Some(definitions) =>
      for definition in definitions {
        cookies.push(Cookie::new(definition))
      }
    None => ()
  }
  {
    items: @property.PropertyList::new(
      parent?,
      options=@property.ListOptions::new(
        index_key="name",
        case_insensitive=true,
        allows_multiple_values=true,
      ),
      populate=cookies,
    ),
  }
}

///|
pub fn CookieList::count(self : CookieList) -> Int32 {
  self.items.count()
}

///|
pub fn CookieList::all(self : CookieList) -> Array[Cookie] {
  self.items.all()
}

///|
pub fn CookieList::one(self : CookieList, name : String) -> Cookie? {
  self.items.one(name)
}

///|
pub fn CookieList::add(self : CookieList, cookie : Cookie) -> Unit {
  self.items.add(cookie)
}

///|
pub fn CookieList::to_json(self : CookieList) -> Json {
  self.items.to_json()
}

///|
pub fn CookieList::to_string(self : CookieList) -> String {
  Cookie::unparse(self.all())
}

///|
pub impl @property.PropertyItem for Cookie with fn item_index_value(self, key) {
  match key {
    "name" | "key" => self.name_value
    _ => None
  }
}

///|
pub impl @property.PropertyItem for Cookie with fn item_value(self) {
  Json::string(self.cookie_value.unwrap_or(""))
}

///|
pub impl @property.PropertyItem for Cookie with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Cookie with fn item_disabled(_self) {
  false
}

///|
pub impl @property.PropertyItem for Cookie with fn item_supports_update(_self) {
  true
}

///|
pub impl @property.PropertyItem for Cookie with fn item_update(self, source) {
  self.update(source.to_json())
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.base)
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_raw_parent(self) {
  self.base.raw_parent()
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.base, parent)
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_lookup(self, key) {
  match key {
    "name" | "key" => self.name_value.map(Json::string)
    "value" => self.cookie_value.map(Json::string)
    "expires" => self.expires_value
    "domain" => self.domain_value.map(Json::string)
    "path" => self.path_value.map(Json::string)
    _ => None
  }
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_variables(_self) {
  None
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Cookie with fn owner_remove_member(
  _self,
  _target,
) {

}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_raw_parent(self) {
  @property.PropertyOwner::owner_raw_parent(self.items)
}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.items, parent)
}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_is_list(_self) {
  true
}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_lookup(
  _self,
  _key,
) {
  None
}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_variables(_self) {
  None
}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for CookieList with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.items, target)
}
