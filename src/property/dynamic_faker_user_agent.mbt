// Port of Faker 5.5.3 vendor/user-agent.js.
// Copyright (c) 2012-2014 Jeffrey Mealo; MIT and Beer-Ware notices in
// LICENSE-user-agent. Preserve historical formats including their whitespace.

///|
fn DynamicVariables::ua_rand(
  self : DynamicVariables,
  min : Int32,
  max : Int32,
) -> Int32 {
  min + self.dynamic_integer(max - min + 1)
}

///|
fn DynamicVariables::ua_number(
  self : DynamicVariables,
  min : Int32,
  max : Int32,
) -> String {
  self.ua_rand(min, max).to_string()
}

///|
fn DynamicVariables::ua_os(self : DynamicVariables, browser : String) -> String {
  if browser == "iexplorer" {
    // Original chooses from a one-element array.
    ignore(self.dynamic_integer(1))
    return "win"
  }
  let roll = self.dynamic_integer(101)
  let (win, mac) = match browser {
    "chrome" => (89, 98)
    "firefox" => (83, 99)
    "opera" => (91, 94)
    _ => (4, 100)
  }
  if roll <= win {
    "win"
  } else if roll <= mac {
    "mac"
  } else {
    "lin"
  }
}

///|
fn DynamicVariables::ua_proc(self : DynamicVariables, arch : String) -> String {
  match arch {
    "lin" => self.dynamic_pick(["i686", "x86_64"])
    "win" => self.dynamic_pick(["", "WOW64", "Win64; x64"])
    _ => {
      let roll = self.dynamic_integer(101)
      if roll <= 48 {
        "Intel"
      } else if roll <= 49 {
        "PPC"
      } else if roll <= 97 {
        "U; Intel"
      } else {
        "U; PPC"
      }
    }
  }
}

///|
fn DynamicVariables::ua_nt(self : DynamicVariables) -> String {
  self.ua_number(5, 6) + "." + self.ua_number(0, 3)
}

///|
fn DynamicVariables::ua_osx(
  self : DynamicVariables,
  separator : String,
) -> String {
  ["10", self.ua_number(5, 10), self.ua_number(0, 9)].join(separator)
}

///|
fn DynamicVariables::ua_webkit(self : DynamicVariables) -> String {
  [self.ua_number(531, 538), self.ua_number(0, 2), self.ua_number(0, 2)].join(
    ".",
  )
}

///|
fn DynamicVariables::ua_presto(self : DynamicVariables) -> String {
  " Presto/2.9." +
  self.ua_number(160, 190) +
  " Version/" +
  self.ua_number(10, 12) +
  ".00)"
}

///|
fn DynamicVariables::ua_lang(self : DynamicVariables) -> String {
  self.dynamic_pick(faker_locale_ua_languages())
}

///|
fn DynamicVariables::dynamic_user_agent(self : DynamicVariables) -> String {
  let roll = self.dynamic_integer(101)
  let browser = if roll <= 45 {
    "chrome"
  } else if roll <= 72 {
    "iexplorer"
  } else if roll <= 91 {
    "firefox"
  } else if roll <= 98 {
    "safari"
  } else {
    "opera"
  }
  let arch = self.ua_os(browser)
  match browser {
    "firefox" => {
      let base = self.ua_number(5, 15) + "." + self.ua_number(0, 9)
      let version = base + "." + self.ua_number(0, 9)
      let proc = self.ua_proc(arch)
      let os = match arch {
        "win" =>
          "(Windows NT " +
          self.ua_nt() +
          (if proc == "" { "" } else { "; " + proc })
        "mac" => "(Macintosh; " + proc + " Mac OS X " + self.ua_osx(".")
        _ => "(X11; Linux " + proc
      }
      "Mozilla/5.0 " +
      os +
      "; rv:" +
      base +
      ") Gecko/20100101 Firefox/" +
      version
    }
    "iexplorer" => {
      let version = self.ua_rand(7, 11)
      if version >= 11 {
        "Mozilla/5.0 (Windows NT 6." +
        self.ua_number(1, 3) +
        "; Trident/7.0; " +
        self.dynamic_pick(["Touch; ", ""]) +
        "rv:11.0) like Gecko"
      } else {
        let prefix = "Mozilla/5.0 (compatible; MSIE " +
          version.to_string() +
          ".0; Windows NT " +
          self.ua_nt() +
          "; Trident/" +
          self.ua_number(3, 7) +
          "." +
          self.ua_number(0, 1)
        let suffix = if self.dynamic_integer(2) == 1 {
          "; .NET CLR " +
          [
            self.ua_number(1, 4),
            self.ua_number(0, 9),
            self.ua_number(10000, 99999),
            self.ua_number(0, 9),
          ].join(".")
        } else {
          ""
        }
        prefix + suffix + ")"
      }
    }
    "opera" => {
      let presto = self.ua_presto()
      let os = match arch {
        "win" =>
          "(Windows NT " + self.ua_nt() + "; U; " + self.ua_lang() + presto
        "lin" =>
          "(X11; Linux " +
          self.ua_proc(arch) +
          "; U; " +
          self.ua_lang() +
          presto
        _ =>
          "(Macintosh; Intel Mac OS X " +
          self.ua_osx(".") +
          " U; " +
          self.ua_lang() +
          self.ua_presto()
      }
      "Opera/" + self.ua_number(9, 14) + "." + self.ua_number(0, 99) + " " + os
    }
    "safari" => {
      let webkit = self.ua_webkit()
      let version = [
        self.ua_number(4, 7),
        self.ua_number(0, 1),
        self.ua_number(0, 10),
      ].join(".")
      let os = if arch == "mac" {
        "(Macintosh; " +
        self.ua_proc("mac") +
        " Mac OS X " +
        self.ua_osx("_") +
        " rv:" +
        self.ua_number(2, 6) +
        ".0; " +
        self.ua_lang() +
        ") "
      } else {
        "(Windows; U; Windows NT " + self.ua_nt() + ")"
      }
      "Mozilla/5.0 " +
      os +
      "AppleWebKit/" +
      webkit +
      " (KHTML, like Gecko) Version/" +
      version +
      " Safari/" +
      webkit
    }
    _ => {
      let webkit = self.ua_webkit()
      let os = match arch {
        "mac" =>
          "(Macintosh; " +
          self.ua_proc("mac") +
          " Mac OS X " +
          self.ua_osx("_") +
          ") "
        "win" => "(Windows; U; Windows NT " + self.ua_nt() + ")"
        _ => "(X11; Linux " + self.ua_proc(arch)
      }
      let version = self.ua_number(13, 39) +
        ".0." +
        self.ua_number(800, 899) +
        ".0"
      "Mozilla/5.0 " +
      os +
      " AppleWebKit/" +
      webkit +
      " (KHTML, like Gecko) Chrome/" +
      version +
      " Safari/" +
      webkit
    }
  }
}
