///|
/// Default dynamic variable generators. The host constructor uses the process
/// clock and host entropy; tests can inject countable clock/random functions.
pub struct DynamicVariables {
  clock_millis : () -> Int64
  random_unit : () -> Double
  uuid_generator : () -> String
}

///|
pub fn DynamicVariables::with_generators(
  clock_millis : () -> Int64,
  random_unit : () -> Double,
  uuid_generator : () -> String,
) -> DynamicVariables {
  { clock_millis, random_unit, uuid_generator, }
}

///|
pub fn DynamicVariables::host() -> DynamicVariables {
  {
    clock_millis: fn() { @env.now().reinterpret_as_int64() },
    random_unit: fn() { host_random_unit() },
    uuid_generator: fn() { random_uuid() },
  }
}

///|
fn host_random_unit() -> Double {
  match @env.rand(8) {
    Some(bytes) if bytes.length() >= 8 => {
      let mut value : UInt64 = 0
      for index in 0..<8 {
        value = (value << 8) | bytes[index].to_int().to_uint64()
      }
      value.to_double() / 18446744073709551616.0
    }
    _ => (@env.now() % 1001).to_double() / 1001.0
  }
}

///|
/// All 118 audited dynamic-variable keys, including the four V1 keys.
pub fn DynamicVariables::keys() -> Array[String] {
  dynamic_faker_all_keys()
}

///|
/// The fixed locale list used by `$randomLocale` (includes three-letter codes).
pub fn DynamicVariables::locales() -> Array[String] {
  dynamic_faker_locales()
}

///|
pub fn DynamicVariables::lookup(
  self : DynamicVariables,
  key : String,
) -> String? {
  match key {
    "$guid" => Some((self.uuid_generator)())
    "$timestamp" => Some(timestamp_seconds((self.clock_millis)()))
    "$isoTimestamp" => Some(iso_timestamp((self.clock_millis)()))
    "$randomInt" => Some(random_int_value((self.random_unit)()))
    _ => self.dynamic_faker_value(key)
  }
}

///|
/// Remaining 114 dynamic keys (Faker 5.5.3 English datasets). Some keys still
/// use fixed sample pools; the expanded phone, network and coordinate domains
/// are generated from injected random units instead of enumerated samples.
fn DynamicVariables::dynamic_faker_value(
  self : DynamicVariables,
  key : String,
) -> String? {
  match key {
    "$randomUUID" => Some((self.uuid_generator)())
    "$randomBoolean" =>
      Some(if (self.random_unit)() >= 0.5 { "true" } else { "false" })
    "$randomSemver" => {
      let major = ((self.random_unit)() * 10.0).to_int()
      let minor = ((self.random_unit)() * 10.0).to_int()
      let patch = ((self.random_unit)() * 10.0).to_int()
      Some(
        major.to_string() + "." + minor.to_string() + "." + patch.to_string(),
      )
    }
    "$randomDatePast" => {
      let span = (self.random_unit)() * 31536000000.0
      Some(response_date_text((self.clock_millis)() - span.to_int64()))
    }
    "$randomDateFuture" => {
      let span = (self.random_unit)() * 31536000000.0
      Some(response_date_text((self.clock_millis)() + span.to_int64()))
    }
    "$randomDateRecent" => {
      let span = (self.random_unit)() * 86400000.0
      Some(response_date_text((self.clock_millis)() - span.to_int64()))
    }
    "$randomLocale" => {
      let locales = dynamic_faker_locales()
      Some(pick_faker_sample(locales, (self.random_unit)()))
    }
    "$randomAvatarImage" => {
      let variant = (self.random_unit)()
      let number = (self.random_unit)()
      if variant < 0.5 {
        let index = (number * 1250.0).to_int()
        Some(
          "https://cloudflare-ipfs.com/ipfs/Qmd3W5DuhgHirLHGVixi6V76LhCkZUz6pnFt5AJBiyvHye/avatar/" +
          index.to_string() +
          ".jpg",
        )
      } else {
        let index = (number * 100000001.0).to_int()
        Some("https://avatars.githubusercontent.com/u/" + index.to_string())
      }
    }
    "$randomPhoneNumber" => Some(self.dynamic_phone_number())
    "$randomPhoneNumberExt" => {
      let extension = self.dynamic_integer(99) + 1
      Some(extension.to_string() + "-" + self.dynamic_phone_number())
    }
    "$randomIP" => {
      let groups : Array[String] = []
      for _ in 0..<4 {
        groups.push(self.dynamic_integer(256).to_string())
      }
      Some(groups.join("."))
    }
    "$randomIPV6" => Some(self.dynamic_hex_groups(8, 4))
    "$randomMACAddress" => Some(self.dynamic_hex_groups(6, 2))
    "$randomHexColor" => {
      // Faker's default RGB algorithm averages each random 0..256 value with
      // a zero base colour, producing components in 0..128 inclusive.
      let red = self.dynamic_integer(257) / 2
      let green = self.dynamic_integer(257) / 2
      let blue = self.dynamic_integer(257) / 2
      Some("#" + hex_byte(red) + hex_byte(green) + hex_byte(blue))
    }
    "$randomLatitude" => Some(self.dynamic_coordinate(900000))
    "$randomLongitude" => Some(self.dynamic_coordinate(1800000))
    "$randomImageDataUri" => Some(self.dynamic_image_data_uri())
    _ =>
      match dynamic_faker_samples(key) {
        Some(samples) => Some(pick_faker_sample(samples, (self.random_unit)()))
        None => None
      }
  }
}

///|
/// Sample one of count integer outcomes, clamping an injected boundary value.
fn bounded_unit_index(unit : Double, count : Int64) -> Int64 {
  if unit <= 0.0 {
    0L
  } else if unit >= 1.0 {
    count - 1L
  } else {
    let value = (unit * count.to_double()).to_int64()
    if value >= count {
      count - 1L
    } else {
      value
    }
  }
}

///|
fn DynamicVariables::dynamic_integer(
  self : DynamicVariables,
  count : Int32,
) -> Int32 {
  bounded_unit_index((self.random_unit)(), count.to_int64()).to_int()
}

///|
fn zero_pad_decimal(value : Int32, width : Int32) -> String {
  let text = value.to_string()
  let out = StringBuilder(capacity=width)
  for _ in text.length()..<width {
    out.write_char('0')
  }
  out.write_string(text)
  out.to_string()
}

///|
/// Faker en's first phone format is !##-!##-####, with ! uniformly 2..9.
/// One draw across 800 * 800 * 10000 outcomes preserves the injector's public
/// call-count contract while covering every combination of the upstream format.
fn DynamicVariables::dynamic_phone_number(self : DynamicVariables) -> String {
  let index = bounded_unit_index((self.random_unit)(), 6400000000L)
  let area = 200 + (index / 8000000L).to_int()
  let exchange = 200 + (index / 10000L % 800L).to_int()
  let tail = (index % 10000L).to_int()
  area.to_string() +
  "-" +
  exchange.to_string() +
  "-" +
  zero_pad_decimal(tail, 4)
}

///|
fn DynamicVariables::dynamic_hex_groups(
  self : DynamicVariables,
  groups : Int32,
  width : Int32,
) -> String {
  let digits = "0123456789abcdef"
  let out = StringBuilder(capacity=groups * (width + 1))
  for group in 0..<groups {
    if group > 0 {
      out.write_char(':')
    }
    for _ in 0..<width {
      let digit = self.dynamic_integer(16)
      out.write_string(digits[digit:digit + 1].to_owned())
    }
  }
  out.to_string()
}

///|
fn DynamicVariables::dynamic_coordinate(
  self : DynamicVariables,
  bound : Int32,
) -> String {
  let value = self.dynamic_integer(2 * bound + 1) - bound
  let magnitude = if value < 0 { -value } else { value }
  let sign = if value < 0 { "-" } else { "" }
  sign +
  (magnitude / 10000).to_string() +
  "." +
  zero_pad_decimal(magnitude % 10000, 4)
}

///|
fn DynamicVariables::dynamic_image_data_uri(self : DynamicVariables) -> String {
  let width = 100 + ((self.random_unit)() * 500.0).to_int()
  let height = 100 + ((self.random_unit)() * 400.0).to_int()
  let red = ((self.random_unit)() * 255.0).to_int()
  let green = ((self.random_unit)() * 255.0).to_int()
  let blue = ((self.random_unit)() * 255.0).to_int()
  let color = "#" + hex_byte(red) + hex_byte(green) + hex_byte(blue)
  "data:image/svg+xml;charset=UTF-8,%3Csvg%20xmlns%3D%22http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%22%20width%3D%22" +
  width.to_string() +
  "%22%20height%3D%22" +
  height.to_string() +
  "%22%3E%3Crect%20width%3D%22100%25%22%20height%3D%22100%25%22%20fill%3D%22" +
  color.replace_all(old="#", new="%23") +
  "%22%2F%3E%3Ctext%20x%3D%2250%25%22%20y%3D%2250%25%22%20font-size%3D%2220%22%20fill%3D%22white%22%3EFaker%3C%2Ftext%3E%3C%2Fsvg%3E"
}

///|
fn hex_byte(value : Int32) -> String {
  let digits = "0123456789abcdef"
  let high = (value >> 4) & 0xF
  let low = value & 0xF
  digits[high:high + 1].to_owned() + digits[low:low + 1].to_owned()
}

///|
fn pick_faker_sample(samples : Array[String], unit : Double) -> String {
  if samples.length() == 0 {
    return ""
  }
  let scaled = if unit < 0.0 {
    0
  } else if unit >= 1.0 {
    samples.length() - 1
  } else {
    (unit * samples.length().to_double()).to_int()
  }
  samples[scaled]
}

///|
fn response_date_text(millis : Int64) -> String {
  let days = floor_div_int64(millis, 86400000L)
  let day_millis = millis - days * 86400000L
  let (year, month, day, weekday) = civil_from_days64(days)
  let weekdays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
  let months = [
    "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov",
    "Dec",
  ]
  let hour = (day_millis / 3600000L).to_int()
  let minute = (day_millis % 3600000L / 60000L).to_int()
  let second = (day_millis % 60000L / 1000L).to_int()
  weekdays[weekday] +
  " " +
  months[month - 1] +
  " " +
  two_digits(day) +
  " " +
  year.to_string() +
  " " +
  two_digits(hour) +
  ":" +
  two_digits(minute) +
  ":" +
  two_digits(second) +
  " GMT+0000 (Coordinated Universal Time)"
}

///|
pub impl VariableSource for DynamicVariables with fn variable_uid(_self) {
  next_uid()
}

///|
pub impl VariableSource for DynamicVariables with fn variable_lookup(self, key) {
  match self.lookup(key) {
    Some(value) => Some(Json::string(value))
    None => None
  }
}

///|
fn floor_div_int64(value : Int64, divisor : Int64) -> Int64 {
  let quotient = value / divisor
  let remainder = value % divisor
  if remainder < 0 {
    quotient - 1
  } else {
    quotient
  }
}

///|
fn timestamp_seconds(millis : Int64) -> String {
  let shifted = millis + 500
  let seconds = if shifted >= 0 {
    shifted / 1000
  } else {
    -((-shifted + 999) / 1000)
  }
  seconds.to_string()
}

///|
fn random_int_value(unit : Double) -> String {
  let value = if unit < 0.0 {
    0
  } else if unit > 1.0 {
    1001
  } else {
    (unit * 1001.0).to_int()
  }
  value.to_string()
}

///|
fn iso_timestamp(millis : Int64) -> String {
  let days = floor_div_int64(millis, 86400000L)
  let day_millis = millis - days * 86400000L
  let (year, month, day, _weekday) = civil_from_days64(days)
  let hour = (day_millis / 3600000L).to_int()
  let minute = (day_millis % 3600000L / 60000L).to_int()
  let second = (day_millis % 60000L / 1000L).to_int()
  let milli = (day_millis % 1000L).to_int()
  year.to_string() +
  "-" +
  two_digits(month) +
  "-" +
  two_digits(day) +
  "T" +
  two_digits(hour) +
  ":" +
  two_digits(minute) +
  ":" +
  two_digits(second) +
  "." +
  three_digits(milli) +
  "Z"
}

///|
fn civil_from_days64(days : Int64) -> (Int64, Int32, Int32, Int32) {
  let z = days + 719468L
  let adjusted = if z >= 0 { z } else { z - 146096L }
  let era = adjusted / 146097L
  let doe = z - era * 146097L
  let yoe = (doe - doe / 1460L + doe / 36524L - doe / 146096L) / 365L
  let y = yoe + era * 400L
  let doy = doe - (365L * yoe + yoe / 4L - yoe / 100L)
  let mp = (5L * doy + 2L) / 153L
  let day = doy - (153L * mp + 2L) / 5L + 1L
  let month_offset = if mp < 10L { 3L } else { -9L }
  let month = mp + month_offset
  let year = if month <= 2L { y + 1L } else { y }
  let weekday = ((days + 4L) % 7L).to_int()
  let normalized_weekday = if weekday < 0 { weekday + 7 } else { weekday }
  (year, month.to_int(), day.to_int(), normalized_weekday)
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
fn three_digits(value : Int32) -> String {
  if value < 10 {
    "00" + value.to_string()
  } else if value < 100 {
    "0" + value.to_string()
  } else {
    value.to_string()
  }
}
