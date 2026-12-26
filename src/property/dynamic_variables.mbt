///|
/// Default host generators follow pinned SDK draw order. Injected generators
/// retain the legacy draw contract unless sdk_draws=true is explicitly supplied.
pub struct DynamicVariables {
  clock_millis : () -> Int64
  random_unit : () -> Double
  uuid_generator : () -> String
  sdk_draws : Bool
}

///|
pub fn DynamicVariables::with_generators(
  clock_millis : () -> Int64,
  random_unit : () -> Double,
  uuid_generator : () -> String,
  sdk_draws~ : Bool = false,
) -> DynamicVariables {
  { clock_millis, random_unit, uuid_generator, sdk_draws, }
}

///|
pub fn DynamicVariables::host(sdk_draws~ : Bool = true) -> DynamicVariables {
  // Some backends (notably wasm-gc) have no entropy callback. Seed a separate
  // non-cryptographic stream per instance; advance it even within one clock tick.
  let fallback = [(@env.now() << 32) ^ next_uid().to_uint64()]
  {
    clock_millis: fn() { @env.now().reinterpret_as_int64() },
    random_unit: fn() { host_random_unit(fallback) },
    uuid_generator: fn() { random_uuid() },
    sdk_draws,
  }
}

///|
fn host_random_unit(fallback : Array[UInt64]) -> Double {
  let value = match @env.rand(8) {
    Some(bytes) if bytes.length() >= 8 => {
      let mut value : UInt64 = 0
      for index in 0..<8 {
        value = (value << 8) | bytes[index].to_int().to_uint64()
      }
      value
    }
    _ => {
      // SplitMix64 advances a 64-bit state without requiring new wall-clock ticks.
      fallback[0] = fallback[0] + 0x9e3779b97f4a7c15UL
      let z = fallback[0]
      let z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9UL
      let z = (z ^ (z >> 27)) * 0x94d049bb133111ebUL
      z ^ (z >> 31)
    }
  }
  // Keep 53 bits so floating-point rounding can never produce exactly 1.0.
  (value >> 11).to_double() / 9007199254740992.0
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
/// Remaining 114 dynamic keys (Faker 5.5.3 English datasets). Finite
/// selections and format generators use injected random units.
fn DynamicVariables::dynamic_faker_value(
  self : DynamicVariables,
  key : String,
) -> String? {
  match key {
    "$randomUUID" =>
      Some(
        if self.sdk_draws {
          self.dynamic_sdk_uuid()
        } else {
          (self.uuid_generator)()
        },
      )
    "$randomBoolean" =>
      Some(if (self.random_unit)() >= 0.5 { "true" } else { "false" })
    "$randomSemver" => {
      let major = self.dynamic_integer(10)
      let minor = self.dynamic_integer(10)
      let patch = self.dynamic_integer(10)
      Some(
        major.to_string() + "." + minor.to_string() + "." + patch.to_string(),
      )
    }
    "$randomDatePast" => {
      let span = 1000L +
        bounded_unit_index((self.random_unit)(), 31536000000L - 1000L + 1L)
      Some(response_date_text((self.clock_millis)() - span))
    }
    "$randomDateFuture" => {
      let span = 1000L +
        bounded_unit_index((self.random_unit)(), 31536000000L - 1000L + 1L)
      Some(response_date_text((self.clock_millis)() + span))
    }
    "$randomDateRecent" => {
      let span = 1000L +
        bounded_unit_index((self.random_unit)(), 86400000L - 1000L + 1L)
      Some(response_date_text((self.clock_millis)() - span))
    }
    "$randomLocale" => {
      let locales = dynamic_faker_locales()
      Some(pick_faker_sample(locales, (self.random_unit)()))
    }
    "$randomAvatarImage" if self.sdk_draws => {
      let cloud = self.dynamic_integer(1250)
      let github = self.dynamic_integer(100000001)
      Some(
        if self.dynamic_integer(2) == 0 {
          "https://cloudflare-ipfs.com/ipfs/Qmd3W5DuhgHirLHGVixi6V76LhCkZUz6pnFt5AJBiyvHye/avatar/" +
          cloud.to_string() +
          ".jpg"
        } else {
          "https://avatars.githubusercontent.com/u/" + github.to_string()
        },
      )
    }
    "$randomAvatarImage" => {
      let variant = (self.random_unit)()
      let number = (self.random_unit)()
      if variant < 0.5 {
        let index = bounded_unit_index(number, 1250L).to_int()
        Some(
          "https://cloudflare-ipfs.com/ipfs/Qmd3W5DuhgHirLHGVixi6V76LhCkZUz6pnFt5AJBiyvHye/avatar/" +
          index.to_string() +
          ".jpg",
        )
      } else {
        let index = bounded_unit_index(number, 100000001L).to_int()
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
    "$randomFirstName" => Some(self.dynamic_pick(faker_locale_first_name()))
    "$randomLastName" => Some(self.dynamic_pick(faker_locale_last_name()))
    "$randomFullName" => Some(self.dynamic_full_name())
    "$randomNamePrefix" => Some(self.dynamic_pick(faker_locale_name_prefix()))
    "$randomNameSuffix" => Some(self.dynamic_pick(faker_locale_name_suffix()))
    "$randomJobDescriptor" =>
      Some(self.dynamic_pick(faker_locale_job_descriptor()))
    "$randomJobArea" => Some(self.dynamic_pick(faker_locale_job_area()))
    "$randomJobType" => Some(self.dynamic_pick(faker_locale_job_type()))
    "$randomJobTitle" =>
      Some(
        self.dynamic_pick(faker_locale_job_descriptor()) +
        " " +
        self.dynamic_pick(faker_locale_job_area()) +
        " " +
        self.dynamic_pick(faker_locale_job_type()),
      )
    "$randomCity" =>
      Some(
        if self.sdk_draws {
          self.dynamic_sdk_city()
        } else {
          self.dynamic_city()
        },
      )
    "$randomStreetName" => Some(self.dynamic_street_name())
    "$randomCountry" => Some(self.dynamic_pick(faker_locale_country()))
    "$randomCountryCode" => Some(self.dynamic_pick(faker_locale_country_code()))
    "$randomUserName" => Some(self.dynamic_user_name())
    "$randomEmail" => {
      let provider = self.dynamic_pick(faker_locale_free_email())
      Some(self.dynamic_user_name() + "@" + provider)
    }
    "$randomExampleEmail" => {
      let provider = self.dynamic_pick(faker_locale_example_email())
      Some(self.dynamic_user_name() + "@" + provider)
    }
    "$randomDomainWord" => Some(self.dynamic_domain_word())
    "$randomDomainSuffix" =>
      Some(self.dynamic_pick(faker_locale_domain_suffix()))
    "$randomDomainName" => Some(self.dynamic_domain_name())
    "$randomProtocol" => Some(self.dynamic_pick(["http", "https"]))
    "$randomUrl" =>
      Some(
        self.dynamic_pick(["http", "https"]) +
        "://" +
        self.dynamic_domain_name(),
      )
    "$randomAbbreviation" =>
      Some(self.dynamic_pick(faker_locale_abbreviation()))
    "$randomAdjective" => Some(self.dynamic_pick(faker_locale_adjective()))
    "$randomNoun" => Some(self.dynamic_pick(faker_locale_noun()))
    "$randomVerb" => Some(self.dynamic_pick(faker_locale_verb()))
    "$randomIngverb" => Some(self.dynamic_pick(faker_locale_ingverb()))
    "$randomColor" => Some(self.dynamic_pick(faker_locale_color()))
    "$randomDepartment" => Some(self.dynamic_pick(faker_locale_department()))
    "$randomProductAdjective" =>
      Some(self.dynamic_pick(faker_locale_product_adjective()))
    "$randomProductMaterial" =>
      Some(self.dynamic_pick(faker_locale_product_material()))
    "$randomProduct" => Some(self.dynamic_pick(faker_locale_product()))
    "$randomCompanySuffix" =>
      Some(self.dynamic_pick(faker_locale_company_suffix()))
    "$randomCatchPhraseAdjective" =>
      Some(self.dynamic_pick(faker_locale_catch_phrase_adjective()))
    "$randomCatchPhraseDescriptor" =>
      Some(self.dynamic_pick(faker_locale_catch_phrase_descriptor()))
    "$randomCatchPhraseNoun" =>
      Some(self.dynamic_pick(faker_locale_catch_phrase_noun()))
    "$randomBsAdjective" => Some(self.dynamic_pick(faker_locale_bs_adjective()))
    "$randomBsBuzz" => Some(self.dynamic_pick(faker_locale_bs_buzz()))
    "$randomBsNoun" => Some(self.dynamic_pick(faker_locale_bs_noun()))
    "$randomDatabaseColumn" =>
      Some(self.dynamic_pick(faker_locale_database_column()))
    "$randomDatabaseType" =>
      Some(self.dynamic_pick(faker_locale_database_type()))
    "$randomDatabaseCollation" =>
      Some(self.dynamic_pick(faker_locale_database_collation()))
    "$randomDatabaseEngine" =>
      Some(self.dynamic_pick(faker_locale_database_engine()))
    "$randomMonth" => Some(self.dynamic_pick(faker_locale_month()))
    "$randomWeekday" => Some(self.dynamic_pick(faker_locale_weekday()))
    "$randomTransactionType" =>
      Some(self.dynamic_pick(faker_locale_transaction_type()))
    "$randomLoremWord" => Some(self.dynamic_pick(faker_locale_lorem_word()))
    "$randomCurrencyCode" =>
      Some(self.dynamic_pick(faker_locale_currency_code()))
    "$randomCurrencyName" =>
      Some(self.dynamic_pick(faker_locale_currency_name()))
    "$randomCurrencySymbol" =>
      Some(
        if self.sdk_draws {
          self.dynamic_sdk_currency_symbol()
        } else {
          self.dynamic_pick(faker_locale_currency_symbol())
        },
      )
    "$randomBankAccountName" =>
      Some(self.dynamic_pick(faker_locale_bank_account_name()))
    "$randomProductName" =>
      Some(
        [
          self.dynamic_pick(faker_locale_product_adjective()),
          self.dynamic_pick(faker_locale_product_material()),
          self.dynamic_pick(faker_locale_product()),
        ].join(" "),
      )
    "$randomCatchPhrase" =>
      Some(
        [
          self.dynamic_pick(faker_locale_catch_phrase_adjective()),
          self.dynamic_pick(faker_locale_catch_phrase_descriptor()),
          self.dynamic_pick(faker_locale_catch_phrase_noun()),
        ].join(" "),
      )
    "$randomBs" =>
      Some(
        [
          self.dynamic_pick(faker_locale_bs_buzz()),
          self.dynamic_pick(faker_locale_bs_adjective()),
          self.dynamic_pick(faker_locale_bs_noun()),
        ].join(" "),
      )
    "$randomCompanyName" => {
      let format = self.dynamic_integer(3)
      let first = self.dynamic_pick(faker_locale_last_name())
      match format {
        0 =>
          Some(first + " " + self.dynamic_pick(faker_locale_company_suffix()))
        1 => Some(first + " - " + self.dynamic_pick(faker_locale_last_name()))
        _ =>
          Some(
            first +
            ", " +
            self.dynamic_pick(faker_locale_last_name()) +
            " and " +
            self.dynamic_pick(faker_locale_last_name()),
          )
      }
    }
    "$randomBankAccount" =>
      Some(
        if self.sdk_draws {
          self.dynamic_digit_template("########")
        } else {
          zero_pad_decimal(self.dynamic_integer(100000000), 8)
        },
      )
    "$randomCreditCardMask" =>
      Some(
        if self.sdk_draws {
          self.dynamic_digit_template("####")
        } else {
          zero_pad_decimal(self.dynamic_integer(10000), 4)
        },
      )
    "$randomPrice" => {
      let cents = self.dynamic_integer(100001)
      Some((cents / 100).to_string() + "." + zero_pad_decimal(cents % 100, 2))
    }
    "$randomLoremWords" => Some(self.dynamic_lorem_words(3, " "))
    "$randomLoremSlug" => Some(self.dynamic_lorem_words(3, "-"))
    "$randomLoremSentence" => Some(self.dynamic_lorem_sentence())
    "$randomLoremSentences" => {
      let count = self.dynamic_integer(5) + 2
      Some(self.dynamic_lorem_sentences(count, " "))
    }
    "$randomLoremParagraph" => Some(self.dynamic_lorem_paragraph())
    "$randomLoremParagraphs" => Some(self.dynamic_lorem_paragraphs())
    "$randomLoremLines" => {
      let count = self.dynamic_integer(5) + 1
      Some(self.dynamic_lorem_sentences(count, "\n"))
    }
    "$randomLoremText" => Some(self.dynamic_lorem_text())
    "$randomWord" => Some(self.dynamic_word())
    "$randomWords" => {
      let count = self.dynamic_integer(4) + 2
      Some(self.dynamic_words(count))
    }
    "$randomMimeType" => Some(self.dynamic_pick(faker_locale_mime_type()))
    "$randomFileType" => Some(self.dynamic_pick(faker_locale_file_type()))
    "$randomFileExt" => Some(self.dynamic_pick(faker_locale_file_ext()))
    "$randomCommonFileType" =>
      Some(
        self.dynamic_pick(["video", "audio", "image", "text", "application"]),
      )
    "$randomCommonFileExt" => Some(self.dynamic_common_file_ext())
    "$randomFileName" => Some(self.dynamic_file_name(false))
    "$randomCommonFileName" => Some(self.dynamic_file_name(true))
    "$randomFilePath" => {
      let dir = self.dynamic_faker_value("$randomDirectoryPath").unwrap()
      Some(dir + "/" + self.dynamic_file_name(false))
    }
    "$randomStreetAddress" => {
      let width = 5 - self.dynamic_integer(3)
      let max = match width {
        5 => 100000
        4 => 10000
        _ => 1000
      }
      let house = if self.sdk_draws {
        self.dynamic_digit_template("#".repeat(width))
      } else {
        zero_pad_decimal(self.dynamic_integer(max), width)
      }
      Some(house + " " + self.dynamic_street_name())
    }
    "$randomPhrase" => Some(self.dynamic_hacker_phrase())
    "$randomPassword" if self.sdk_draws => Some(self.dynamic_sdk_password())
    "$randomPassword" => {
      // Conditional uniform selection from the default JS \w pattern avoids
      // unbounded rejection when an injected random source is constant.
      let alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz"
      let result = StringBuilder()
      for _ in 0..<15 {
        let index = self.dynamic_integer(63)
        result.write_string(alphabet[index:index + 1].to_owned())
      }
      Some(result.to_string())
    }
    "$randomBankAccountIban" => Some(self.dynamic_iban())
    "$randomBankAccountBic" => Some(self.dynamic_bic())
    "$randomBitcoin" => Some(self.dynamic_bitcoin())
    "$randomUserAgent" => Some(self.dynamic_user_agent())
    "$randomImageDataUri" => Some(self.dynamic_image_data_uri())
    _ =>
      match dynamic_faker_finite_values(key) {
        Some(samples) =>
          Some(
            if self.sdk_draws && samples.length() == 1 {
              samples[0]
            } else {
              pick_faker_sample(samples, (self.random_unit)())
            },
          )
        None => None
      }
  }
}

///|
/// Sample one of count integer outcomes, clamping an injected boundary value.
fn bounded_unit_index(unit : Double, count : Int64) -> Int64 {
  if unit <= 0.0 || unit != unit {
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
  if self.sdk_draws {
    return self.dynamic_digit_template("!##-!##-####")
  }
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
fn DynamicVariables::dynamic_digit_template(
  self : DynamicVariables,
  template : String,
) -> String {
  let out = StringBuilder(capacity=template.length())
  for ch in template {
    match ch {
      '#' => out.write_string(self.dynamic_integer(10).to_string())
      '!' => out.write_string((self.dynamic_integer(8) + 2).to_string())
      _ => out.write_char(ch)
    }
  }
  out.to_string()
}

///|
fn DynamicVariables::dynamic_sdk_uuid(self : DynamicVariables) -> String {
  let out = StringBuilder(capacity=36)
  let digits = "0123456789abcdef"
  for ch in "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx" {
    if ch == 'x' || ch == 'y' {
      let raw = self.dynamic_integer(16)
      let index = if ch == 'y' { (raw & 3) | 8 } else { raw }
      out.write_string(digits[index:index + 1].to_owned())
    } else {
      out.write_char(ch)
    }
  }
  out.to_string()
}

///|
fn DynamicVariables::dynamic_sdk_city(self : DynamicVariables) -> String {
  match self.dynamic_integer(5) {
    0 =>
      self.dynamic_pick(faker_locale_city_prefix()) +
      " " +
      self.dynamic_pick(faker_locale_first_name()) +
      self.dynamic_pick(faker_locale_city_suffix())
    1 =>
      self.dynamic_pick(faker_locale_city_prefix()) +
      " " +
      self.dynamic_pick(faker_locale_first_name())
    2 =>
      self.dynamic_pick(faker_locale_first_name()) +
      self.dynamic_pick(faker_locale_city_suffix())
    3 =>
      self.dynamic_pick(faker_locale_last_name()) +
      self.dynamic_pick(faker_locale_city_suffix())
    _ => self.dynamic_pick(faker_locale_city_name())
  }
}

///|
fn DynamicVariables::dynamic_sdk_currency_symbol(
  self : DynamicVariables,
) -> String {
  let all = faker_locale_currency_symbol_all()
  // The upstream loops forever on an injected stream stuck on a missing
  // currency symbol. Bound retries, then use the same conditional domain.
  for _ in 0..<256 {
    let value = self.dynamic_pick(all)
    if value.length() > 0 {
      return value
    }
  }
  self.dynamic_pick(faker_locale_currency_symbol())
}

///|
fn DynamicVariables::dynamic_sdk_password(self : DynamicVariables) -> String {
  let out = StringBuilder(capacity=15)
  let mut count = 0
  // Match upstream rejection sampling for ordinary streams. Its unbounded
  // recursion is unsuitable for a constant injected source.
  for _ in 0..<1024 {
    let ch = Int32::unsafe_to_char(self.dynamic_integer(95) + 33)
    if (ch >= '0' && ch <= '9') ||
      (ch >= 'a' && ch <= 'z') ||
      (ch >= 'A' && ch <= 'Z') ||
      ch == '_' {
      out.write_char(ch)
      count += 1
      if count == 15 {
        return out.to_string()
      }
    }
  }
  let alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz"
  for _ in count..<15 {
    let index = self.dynamic_integer(63)
    out.write_string(alphabet[index:index + 1].to_owned())
  }
  out.to_string()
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
fn DynamicVariables::dynamic_pick(
  self : DynamicVariables,
  values : Array[String],
) -> String {
  pick_faker_sample(values, (self.random_unit)())
}

///|
fn DynamicVariables::dynamic_full_name(self : DynamicVariables) -> String {
  let mode = self.dynamic_integer(9)
  let gender = self.dynamic_integer(2)
  let first = if gender == 0 {
    self.dynamic_pick(faker_locale_male_first_name())
  } else {
    self.dynamic_pick(faker_locale_female_first_name())
  }
  let last = self.dynamic_pick(faker_locale_last_name())
  let full = first + " " + last
  if mode == 0 {
    self.dynamic_pick(faker_locale_name_prefix()) + " " + full
  } else if mode == 1 {
    full + " " + self.dynamic_pick(faker_locale_name_suffix())
  } else {
    full
  }
}

///|
fn DynamicVariables::dynamic_city(self : DynamicVariables) -> String {
  let prefixes = faker_locale_city_prefix()
  let firsts = faker_locale_first_name()
  let suffixes = faker_locale_city_suffix()
  let lasts = faker_locale_last_name()
  let cities = faker_locale_city_name()
  let p = prefixes.length().to_int64()
  let f = firsts.length().to_int64()
  let s = suffixes.length().to_int64()
  let l = lasts.length().to_int64()
  let c = cities.length().to_int64()
  // All five equally weighted Faker templates and every contributing table
  // entry are reachable. A mixed-radix draw keeps one injected call per city,
  // as promised by the original dynamic substitution API tests.
  let size = p * f * s * l * c
  let index = bounded_unit_index((self.random_unit)(), 5L * size)
  let mode = index / size
  let prefix = prefixes[(index / (f * s * l * c) % p).to_int()]
  let first = firsts[(index / (s * l * c) % f).to_int()]
  let suffix = suffixes[(index / (l * c) % s).to_int()]
  let last = lasts[(index / c % l).to_int()]
  let city = cities[(index % c).to_int()]
  match mode {
    0L => prefix + " " + first + suffix
    1L => prefix + " " + first
    2L => first + suffix
    3L => last + suffix
    _ => city
  }
}

///|
fn DynamicVariables::dynamic_street_name(self : DynamicVariables) -> String {
  let suffix = self.dynamic_pick(faker_locale_street_suffix())
  let name = if self.dynamic_integer(2) == 0 {
    self.dynamic_pick(faker_locale_last_name())
  } else {
    self.dynamic_pick(faker_locale_first_name())
  }
  if suffix == "" {
    name
  } else {
    name + " " + suffix
  }
}

///|
fn DynamicVariables::dynamic_user_name(self : DynamicVariables) -> String {
  let first = self.dynamic_pick(faker_locale_first_name())
  let last = self.dynamic_pick(faker_locale_last_name())
  let result = match self.dynamic_integer(3) {
    0 => first + self.dynamic_integer(100).to_string()
    1 => first + self.dynamic_pick([".", "_"]) + last
    _ =>
      first +
      self.dynamic_pick([".", "_"]) +
      last +
      self.dynamic_integer(100).to_string()
  }
  // The pinned en names use ASCII letters and apostrophes. Faker's userName
  // removes apostrophes/spaces; its email slugify leaves this result unchanged.
  result.replace_all(old="'", new="").replace_all(old=" ", new="")
}

///|
fn DynamicVariables::dynamic_domain_word(self : DynamicVariables) -> String {
  self
  .dynamic_pick(faker_locale_first_name())
  .replace_all(old="'", new="")
  .to_lower()
}

///|
fn DynamicVariables::dynamic_domain_name(self : DynamicVariables) -> String {
  self.dynamic_domain_word() +
  "." +
  self.dynamic_pick(faker_locale_domain_suffix())
}

///|
fn DynamicVariables::dynamic_lorem_words(
  self : DynamicVariables,
  count : Int32,
  separator : String,
) -> String {
  let words : Array[String] = []
  let source = faker_locale_lorem_word()
  for _ in 0..<count {
    words.push(self.dynamic_pick(source))
  }
  words.join(separator)
}

///|
fn DynamicVariables::dynamic_lorem_sentence(self : DynamicVariables) -> String {
  let count = self.dynamic_integer(8) + 3
  let sentence = self.dynamic_lorem_words(count, " ")
  sentence[0:1].to_owned().to_upper() + sentence[1:].to_owned() + "."
}

///|
fn DynamicVariables::dynamic_lorem_sentences(
  self : DynamicVariables,
  count : Int32,
  separator : String,
) -> String {
  let sentences : Array[String] = []
  for _ in 0..<count {
    sentences.push(self.dynamic_lorem_sentence())
  }
  sentences.join(separator)
}

///|
fn DynamicVariables::dynamic_lorem_paragraph(self : DynamicVariables) -> String {
  let count = self.dynamic_integer(4) + 3
  self.dynamic_lorem_sentences(count, " ")
}

///|
fn DynamicVariables::dynamic_lorem_paragraphs(
  self : DynamicVariables,
) -> String {
  let paragraphs : Array[String] = []
  for _ in 0..<3 {
    paragraphs.push(self.dynamic_lorem_paragraph())
  }
  paragraphs.join("\n \r")
}

///|
fn DynamicVariables::dynamic_lorem_text(self : DynamicVariables) -> String {
  let keys = [
    "$randomLoremWord", "$randomLoremWords", "$randomLoremSentence", "$randomLoremSentences",
    "$randomLoremParagraph", "$randomLoremParagraphs", "$randomLoremLines",
  ]
  self.dynamic_faker_value(self.dynamic_pick(keys)).unwrap()
}

///|
fn DynamicVariables::dynamic_word(self : DynamicVariables) -> String {
  let keys = [
    "$randomDepartment", "$randomProductName", "$randomProductAdjective", "$randomProductMaterial",
    "$randomProduct", "$randomColor", "$randomCatchPhraseAdjective", "$randomCatchPhraseDescriptor",
    "$randomCatchPhraseNoun", "$randomBsAdjective", "$randomBsBuzz", "$randomBsNoun",
    "streetSuffix", "county", "$randomCountry", "state", "$randomBankAccountName",
    "$randomTransactionType", "$randomCurrencyName", "$randomNoun", "$randomVerb",
    "$randomAdjective", "$randomIngverb", "$randomAbbreviation", "$randomJobDescriptor",
    "$randomJobArea", "$randomJobType",
  ]
  let key = self.dynamic_pick(keys)
  let text = match key {
    "streetSuffix" => self.dynamic_pick(faker_locale_street_suffix())
    "county" => self.dynamic_pick(faker_locale_county())
    "state" => self.dynamic_pick(faker_locale_state())
    _ => self.dynamic_faker_value(key).unwrap()
  }
  let parts = text.split(" ").to_array()
  parts[self.dynamic_integer(parts.length())].to_owned()
}

///|
fn DynamicVariables::dynamic_words(
  self : DynamicVariables,
  count : Int32,
) -> String {
  let words : Array[String] = []
  for _ in 0..<count {
    words.push(self.dynamic_word())
  }
  words.join(" ")
}

///|
fn DynamicVariables::dynamic_common_file_ext(self : DynamicVariables) -> String {
  let options = [
    faker_locale_common_ext_0(),
    faker_locale_common_ext_1(),
    faker_locale_common_ext_2(),
    faker_locale_common_ext_3(),
    faker_locale_common_ext_4(),
    faker_locale_common_ext_5(),
    faker_locale_common_ext_6(),
    faker_locale_common_ext_7(),
    faker_locale_common_ext_8(),
  ]
  self.dynamic_pick(options[self.dynamic_integer(options.length())])
}

///|
fn DynamicVariables::dynamic_file_name(
  self : DynamicVariables,
  common : Bool,
) -> String {
  let count = self.dynamic_integer(3) + 1
  let words = self.dynamic_words(count).to_lower()
  let filename = StringBuilder()
  for ch in words {
    if (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') || ch == '_' {
      filename.write_char(ch)
    } else {
      filename.write_char('_')
    }
  }
  let extension = if common {
    self.dynamic_common_file_ext()
  } else {
    self.dynamic_pick(faker_locale_file_ext())
  }
  filename.to_string() + "." + extension
}

///|
fn DynamicVariables::dynamic_hacker_phrase(self : DynamicVariables) -> String {
  let mut text = self.dynamic_pick(faker_locale_hacker_phrase())
  // Faker replaces each occurrence independently, with these field types in
  // insertion order (helpers.mustache).
  for
    (marker, values) in [
      ("{{abbreviation}}", faker_locale_abbreviation()),
      ("{{adjective}}", faker_locale_adjective()),
      ("{{ingverb}}", faker_locale_ingverb()),
      ("{{noun}}", faker_locale_noun()),
      ("{{verb}}", faker_locale_verb()),
    ] {
    let parts = text.split(marker).to_array()
    let builder = StringBuilder()
    for i, part in parts {
      if i > 0 {
        builder.write_string(self.dynamic_pick(values))
      }
      builder.write_string(part.to_owned())
    }
    text = builder.to_string()
  }
  text
}

///|
fn DynamicVariables::dynamic_image_data_uri(self : DynamicVariables) -> String {
  // Postman calls the Faker 5.5.3 dataUri generator without dimensions, so
  // the historical SVG contains undefined/NaN and the default grey fill.
  // Preserve MoonPostman's established five-draw injectable source contract
  // (the reserved draws do not influence the returned no-argument URI).
  if !self.sdk_draws {
    for _ in 0..<5 {
      ignore((self.random_unit)())
    }
  }
  "data:image/svg+xml;charset=UTF-8,%3Csvg%20xmlns%3D%22http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%22%20version%3D%221.1%22%20baseProfile%3D%22full%22%20width%3D%22undefined%22%20height%3D%22undefined%22%3E%3Crect%20width%3D%22100%25%22%20height%3D%22100%25%22%20fill%3D%22grey%22%2F%3E%3Ctext%20x%3D%22NaN%22%20y%3D%22NaN%22%20font-size%3D%2220%22%20alignment-baseline%3D%22middle%22%20text-anchor%3D%22middle%22%20fill%3D%22white%22%3Eundefinedxundefined%3C%2Ftext%3E%3C%2Fsvg%3E"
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
  samples[bounded_unit_index(unit, samples.length().to_int64()).to_int()]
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
  bounded_unit_index(unit, 1001L).to_string()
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
