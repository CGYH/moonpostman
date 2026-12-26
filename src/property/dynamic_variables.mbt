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
/// Remaining 114 dynamic keys (Faker 5.5.3 English datasets). Pure-dataset
/// generators select from fixed sample pools; UUID/boolean/semver/dates use
/// the injected uuid/random/clock sources directly.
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
    "$randomImageDataUri" => Some(self.dynamic_image_data_uri())
    _ =>
      match dynamic_faker_samples(key) {
        Some(samples) => Some(pick_faker_sample(samples, (self.random_unit)()))
        None => None
      }
  }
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
