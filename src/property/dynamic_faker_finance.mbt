// Faker 5.5.3 finance fixture formats. These are synthetic test values, not
// verified bank accounts or usable cryptocurrency addresses.

///|
fn DynamicVariables::dynamic_alpha(self : DynamicVariables) -> String {
  self.dynamic_pick(faker_locale_iban_alpha())
}

///|
fn DynamicVariables::dynamic_bic(self : DynamicVariables) -> String {
  let prob = self.dynamic_integer(101)
  let out = StringBuilder()
  for _ in 0..<3 {
    out.write_string(self.dynamic_alpha())
  }
  let vowels = ["A", "E", "I", "O", "U"]
  out.write_string(self.dynamic_pick(vowels))
  out.write_string(self.dynamic_pick(faker_locale_bic_countries()))
  out.write_string(self.dynamic_alpha())
  out.write_char('1')
  if prob < 10 {
    // Upstream selects the vowel before replacing the question marks.
    let vowel = self.dynamic_pick(vowels)
    out.write_string(self.dynamic_alpha())
    out.write_string(vowel)
    out.write_string(self.dynamic_alpha())
  } else if prob < 40 {
    for _ in 0..<3 {
      out.write_string(self.dynamic_integer(10).to_string())
    }
  }
  out.to_string()
}

///|
fn DynamicVariables::dynamic_iban(self : DynamicVariables) -> String {
  let formats = faker_iban_formats()
  let (country, bban) = formats[self.dynamic_integer(formats.length())]
  let out = StringBuilder()
  for (kind, count) in bban {
    let mut remaining = count
    while remaining > 0 {
      if kind == "a" {
        out.write_string(self.dynamic_alpha())
      } else if kind == "c" {
        if self.dynamic_integer(101) < 80 {
          out.write_string(self.dynamic_integer(10).to_string())
        } else {
          out.write_string(self.dynamic_alpha())
        }
      } else if remaining >= 3 && self.dynamic_integer(101) < 30 {
        if self.dynamic_integer(2) == 1 {
          out.write_string(self.dynamic_pick(faker_locale_iban_pattern100()))
          remaining -= 2
        } else {
          out.write_string(self.dynamic_pick(faker_locale_iban_pattern10()))
          remaining -= 1
        }
      } else {
        out.write_string(self.dynamic_integer(10).to_string())
      }
      remaining -= 1
    }
  }
  let body = out.to_string()
  // ISO 13616 check digits, evaluated incrementally to avoid integer overflow.
  let mut remainder = 0
  for ch in body + country + "00" {
    let code = ch.to_int()
    if code >= 65 && code <= 90 {
      remainder = (remainder * 100 + code - 55) % 97
    } else {
      remainder = (remainder * 10 + code - 48) % 97
    }
  }
  country + zero_pad_decimal(98 - remainder, 2) + body
}

///|
fn DynamicVariables::dynamic_bitcoin(self : DynamicVariables) -> String {
  let length = self.dynamic_integer(10) + 25
  let out = StringBuilder()
  out.write_string(self.dynamic_pick(["1", "3"]))
  // Deliberately follows upstream's random base58 text, not address validation.
  let alphabet = "123456789abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ"
  for _ in 1..<length {
    let index = self.dynamic_integer(alphabet.length())
    out.write_string(alphabet[index:index + 1].to_owned())
  }
  out.to_string()
}
