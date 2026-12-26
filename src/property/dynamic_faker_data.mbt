// Generated from @faker-js/faker 5.5.3 English locale generators.
// Complete finite domains and constant default image URLs; no sampled pools.
// AlphaNumeric is the full Faker character set; DirectoryPath is the full list
// from pinned Postman Collection 5.3.1 lib/superstring/dynamic-variables.js
// (Apache-2.0, see THIRD_PARTY.md). Faker data: MIT, LICENSE-faker.

///|
fn dynamic_faker_finite_values(key : String) -> Array[String]? {
  match key {
    "$randomAbstractImage" => Some(["http://placeimg.com/640/480/abstract"])
    "$randomAlphaNumeric" =>
      Some([
        "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e",
        "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t",
        "u", "v", "w", "x", "y", "z",
      ])
    "$randomAnimalsImage" => Some(["http://placeimg.com/640/480/animals"])
    "$randomBusinessImage" => Some(["http://placeimg.com/640/480/business"])
    "$randomCatsImage" => Some(["http://placeimg.com/640/480/cats"])
    "$randomCityImage" => Some(["http://placeimg.com/640/480/city"])
    "$randomDirectoryPath" =>
      Some([
        "/Applications", "/bin", "/boot", "/boot/defaults", "/dev", "/etc", "/etc/defaults",
        "/etc/mail", "/etc/namedb", "/etc/periodic", "/etc/ppp", "/home", "/home/user",
        "/home/user/dir", "/lib", "/Library", "/lost+found", "/media", "/mnt", "/net",
        "/Network", "/opt", "/opt/bin", "/opt/include", "/opt/lib", "/opt/sbin",
        "/opt/share", "/private", "/private/tmp", "/private/var", "/proc", "/rescue",
        "/root", "/sbin", "/selinux", "/srv", "/sys", "/System", "/tmp", "/Users",
        "/usr", "/usr/X11R6", "/usr/bin", "/usr/include", "/usr/lib", "/usr/libdata",
        "/usr/libexec", "/usr/local/bin", "/usr/local/src", "/usr/obj", "/usr/ports",
        "/usr/sbin", "/usr/share", "/usr/src", "/var", "/var/log", "/var/mail", "/var/spool",
        "/var/tmp", "/var/yp",
      ])
    "$randomFashionImage" => Some(["http://placeimg.com/640/480/fashion"])
    "$randomFoodImage" => Some(["http://placeimg.com/640/480/food"])
    "$randomImageUrl" => Some(["http://placeimg.com/640/480"])
    "$randomNatureImage" => Some(["http://placeimg.com/640/480/nature"])
    "$randomNightlifeImage" => Some(["http://placeimg.com/640/480/nightlife"])
    "$randomPeopleImage" => Some(["http://placeimg.com/640/480/people"])
    "$randomSportsImage" => Some(["http://placeimg.com/640/480/sports"])
    "$randomTransportImage" => Some(["http://placeimg.com/640/480/transport"])
    _ => None
  }
}

///|
fn dynamic_faker_locales() -> Array[String] {
  [
    "af", "am", "an", "ar", "ast", "az", "be", "bg", "bh", "bn", "br", "bs", "ca",
    "ceb", "ckb", "co", "cs", "cy", "da", "de", "el", "en", "eo", "es", "et", "eu",
    "fa", "fi", "fil", "fo", "fr", "fy", "ga", "gd", "gl", "gn", "gu", "ha", "haw",
    "he", "hi", "hmn", "hr", "ht", "hu", "hy", "ia", "id", "ig", "is", "it", "ja",
    "jv", "ka", "kk", "km", "kn", "ko", "ku", "ky", "la", "lb", "ln", "lo", "lt",
    "lv", "mg", "mi", "mk", "ml", "mn", "mo", "mr", "ms", "mt", "my", "nb", "ne",
    "nl", "nn", "no", "ny", "oc", "om", "or", "pa", "pl", "ps", "pt", "qu", "rm",
    "ro", "ru", "sd", "sh", "si", "sk", "sl", "sm", "sn", "so", "sq", "sr", "st",
    "su", "sv", "sw", "ta", "te", "tg", "th", "ti", "tk", "to", "tr", "tt", "tw",
    "ug", "uk", "ur", "uz", "vi", "wa", "xh", "yi", "yo", "zh", "zu",
  ]
}

///|
fn dynamic_faker_all_keys() -> Array[String] {
  [
    "$guid", "$timestamp", "$isoTimestamp", "$randomInt", "$randomPhoneNumber", "$randomPhoneNumberExt",
    "$randomLocale", "$randomWords", "$randomFilePath", "$randomDirectoryPath", "$randomCity",
    "$randomStreetName", "$randomStreetAddress", "$randomCountry", "$randomCountryCode",
    "$randomLatitude", "$randomLongitude", "$randomColor", "$randomDepartment", "$randomProductName",
    "$randomProductAdjective", "$randomProductMaterial", "$randomProduct", "$randomCompanyName",
    "$randomCompanySuffix", "$randomCatchPhrase", "$randomBs", "$randomCatchPhraseAdjective",
    "$randomCatchPhraseDescriptor", "$randomCatchPhraseNoun", "$randomBsAdjective",
    "$randomBsBuzz", "$randomBsNoun", "$randomDatabaseColumn", "$randomDatabaseType",
    "$randomDatabaseCollation", "$randomDatabaseEngine", "$randomDatePast", "$randomDateFuture",
    "$randomDateRecent", "$randomMonth", "$randomWeekday", "$randomBankAccount",
    "$randomBankAccountName", "$randomCreditCardMask", "$randomPrice", "$randomTransactionType",
    "$randomCurrencyCode", "$randomCurrencyName", "$randomCurrencySymbol", "$randomBitcoin",
    "$randomBankAccountIban", "$randomBankAccountBic", "$randomAbbreviation", "$randomAdjective",
    "$randomNoun", "$randomVerb", "$randomIngverb", "$randomPhrase", "$randomAvatarImage",
    "$randomImageUrl", "$randomAbstractImage", "$randomAnimalsImage", "$randomBusinessImage",
    "$randomCatsImage", "$randomCityImage", "$randomFoodImage", "$randomNightlifeImage",
    "$randomFashionImage", "$randomPeopleImage", "$randomNatureImage", "$randomSportsImage",
    "$randomTransportImage", "$randomImageDataUri", "$randomEmail", "$randomExampleEmail",
    "$randomUserName", "$randomProtocol", "$randomUrl", "$randomDomainName", "$randomDomainSuffix",
    "$randomDomainWord", "$randomIP", "$randomIPV6", "$randomUserAgent", "$randomHexColor",
    "$randomMACAddress", "$randomPassword", "$randomLoremWord", "$randomLoremWords",
    "$randomLoremSentence", "$randomLoremSlug", "$randomLoremSentences", "$randomLoremParagraph",
    "$randomLoremParagraphs", "$randomLoremText", "$randomLoremLines", "$randomFirstName",
    "$randomLastName", "$randomFullName", "$randomJobTitle", "$randomNamePrefix",
    "$randomNameSuffix", "$randomJobDescriptor", "$randomJobArea", "$randomJobType",
    "$randomUUID", "$randomBoolean", "$randomWord", "$randomAlphaNumeric", "$randomFileName",
    "$randomCommonFileName", "$randomMimeType", "$randomCommonFileType", "$randomCommonFileExt",
    "$randomFileType", "$randomFileExt", "$randomSemver",
  ]
}
