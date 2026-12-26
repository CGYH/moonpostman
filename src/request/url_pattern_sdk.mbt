///|
/// Strict SDK pattern evaluation exposes the fixed JavaScript implementation's
/// malformed pattern and invalid-regexp behavior without using backtracking.
pub suberror SdkUrlPatternError {
  InvalidPattern
  InvalidRegexp
}

///|
priv struct SdkPathAtom {
  unit : UInt16
  any : Bool
  repeat : Bool
}

///|
fn sdk_path_line_terminator(text : String) -> Bool {
  for i in 0..<text.length() {
    if text.get(i) is Some(0x0A | 0x0D | 0x2028 | 0x2029) {
      return true
    }
  }
  false
}

///|
// SDK 5.3.1 escapes every regex metacharacter except ? and *. It translates
// every ? to dot but only the FIRST * to dot-star. Later * characters
// quantify their preceding atom, including an escaped literal.
fn sdk_path_atoms(path : String) -> Array[SdkPathAtom] raise SdkUrlPatternError {
  let atoms : Array[SdkPathAtom] = []
  let mut first = true
  for i in 0..<path.length() {
    let unit = path.get(i).unwrap()
    if unit == 0x2A {
      if first {
        first = false
        atoms.push({ unit: 0, any: true, repeat: true, })
      } else {
        if atoms.length() == 0 || atoms[atoms.length() - 1].repeat {
          raise SdkUrlPatternError::InvalidRegexp
        }
        let last = atoms[atoms.length() - 1]
        atoms[atoms.length() - 1] = {
          unit: last.unit,
          any: last.any,
          repeat: true,
        }
      }
    } else {
      atoms.push({ unit, any: unit == 0x3F, repeat: false, })
    }
  }
  // Adjacent repeated atoms of the same kind, or with a dot-star, denote
  // the same language as a single repeat. Compact only AFTER syntax checks.
  let compact : Array[SdkPathAtom] = []
  for atom in atoms {
    if atom.repeat && compact.length() > 0 {
      let last = compact[compact.length() - 1]
      if last.repeat && (last.any || atom.any || last.unit == atom.unit) {
        if atom.any {
          compact[compact.length() - 1] = atom
        }
        continue
      }
    }
    compact.push(atom)
  }
  compact
}

///|
fn sdk_atom_matches(atom : SdkPathAtom, unit : UInt16) -> Bool {
  atom.any || atom.unit == unit
}

///|
// Epsilon closure across consecutive star atoms. Six parallel prefix steps
// propagate over each 64-bit word; carry passes across word boundaries.
fn sdk_path_closure(
  state : Array[UInt64],
  repeats : Array[UInt64],
  jumps : Array[Array[UInt64]],
) -> Unit {
  let mut carry = 0UL
  for w in 0..<state.length() {
    let mut value = state[w] | carry
    for k in 0..<6 {
      value = value | ((value & jumps[w][k]) << (1 << k))
    }
    state[w] = value
    carry = (value & repeats[w]) >> 63
  }
}

///|
// Anchored fixed prefix/suffix followed by a non-backtracking bit-parallel
// position automaton. One bit represents the position before an atom;
// repeated atoms can either be skipped or consume a unit without advancing.
fn sdk_match_atoms(atoms : Array[SdkPathAtom], text : String) -> Bool {
  if sdk_path_line_terminator(text) {
    return false
  }
  let n = atoms.length()
  let mut start = 0
  let mut end = n
  let mut from = 0
  let mut limit = text.length()
  while start < end && !atoms[start].repeat {
    if from == limit || !sdk_atom_matches(atoms[start], text.get(from).unwrap()) {
      return false
    }
    start += 1
    from += 1
  }
  if start == end {
    return from == limit
  }
  while end > start && !atoms[end - 1].repeat {
    if from == limit ||
      !sdk_atom_matches(atoms[end - 1], text.get(limit - 1).unwrap()) {
      return false
    }
    end -= 1
    limit -= 1
  }
  if end == start + 1 {
    let atom = atoms[start]
    if atom.any {
      return true
    }
    for i in from..<limit {
      if !sdk_atom_matches(atom, text.get(i).unwrap()) {
        return false
      }
    }
    return true
  }
  let len = end - start
  let words = len / 64 + 1 // include the accepting position
  let masks : Array[Map[UInt16, UInt64]] = Array(capacity=words)
  let any : Array[UInt64] = Array::make(words, 0UL)
  let repeats : Array[UInt64] = Array::make(words, 0UL)
  let state : Array[UInt64] = Array::make(words, 0UL)
  let jumps : Array[Array[UInt64]] = Array(capacity=words)
  for _ in 0..<words {
    masks.push(Map([]))
  }
  for i in 0..<len {
    let atom = atoms[start + i]
    let w = i / 64
    let bit = 1UL << (i % 64)
    if atom.any {
      any[w] = any[w] | bit
    } else {
      masks[w].set(atom.unit, masks[w].get(atom.unit).unwrap_or(0UL) | bit)
    }
    if atom.repeat {
      repeats[w] = repeats[w] | bit
    }
  }
  for w in 0..<words {
    let arr : Array[UInt64] = []
    let mut jump = repeats[w]
    for k in 0..<6 {
      arr.push(jump)
      jump = jump & (jump >> (1 << k))
    }
    jumps.push(arr)
  }
  state[0] = 1UL
  sdk_path_closure(state, repeats, jumps)
  for i in from..<limit {
    let unit = text.get(i).unwrap()
    let mut carry = 0UL
    for w in 0..<words {
      let matched = state[w] & (any[w] | masks[w].get(unit).unwrap_or(0UL))
      let step = matched ^ (matched & repeats[w])
      state[w] = (matched & repeats[w]) | (step << 1) | carry
      carry = step >> 63
    }
    sdk_path_closure(state, repeats, jumps)
  }
  (state[len / 64] & (1UL << (len % 64))) != 0UL
}

///|
fn sdk_match_path(
  parts : MatchParts,
  atoms : Array[SdkPathAtom],
  path : String,
) -> Bool {
  // Normal zero/one-star SDK patterns use the existing faster exact/glob
  // implementation, after excluding JS regexp dot's four line terminators.
  let mut stars = 0
  for i in 0..<parts.path.length() {
    if parts.path.get(i) == Some(0x2A) {
      stars += 1
    }
    if stars > 1 {
      return sdk_match_atoms(atoms, path)
    }
  }
  !sdk_path_line_terminator(path) && glob_matches(parts.path, path)
}

///|
fn sdk_parts(
  self : UrlMatchPattern,
) -> (MatchParts, Array[SdkPathAtom])? raise SdkUrlPatternError {
  match parse_match_parts(self.pattern(), sdk=true) {
    Some(parts) => Some((parts, sdk_path_atoms(parts.path)))
    None => None
  }
}

///|
pub fn UrlMatchPattern::get_sdk_protocols(
  self : UrlMatchPattern,
) -> Array[String] raise SdkUrlPatternError {
  match sdk_parts(self) {
    Some((parts, _)) => parts.protocols.copy()
    None => []
  }
}

///|
pub fn UrlMatchPattern::test_sdk_path(
  self : UrlMatchPattern,
  path : String,
) -> Bool raise SdkUrlPatternError {
  match sdk_parts(self) {
    Some((parts, atoms)) => sdk_match_path(parts, atoms, path)
    None => raise SdkUrlPatternError::InvalidPattern
  }
}

///|
pub fn UrlMatchPattern::test_sdk_protocol(
  self : UrlMatchPattern,
  protocol : String,
) -> Bool raise SdkUrlPatternError {
  let parts = sdk_parts(self)
  if !is_allowed_protocol(protocol) || protocol == "*" {
    return false
  }
  match parts {
    Some((parts, _)) =>
      parts.protocols.contains("*") || parts.protocols.contains(protocol)
    None => raise SdkUrlPatternError::InvalidPattern
  }
}

///|
fn sdk_host(parts : MatchParts, host : String) -> Bool {
  parts.host == "*" ||
  parts.host == host ||
  (
    parts.host.has_prefix("*.") &&
    (
      host == parts.host[2:].to_owned() ||
      host.has_suffix("." + parts.host[2:].to_owned())
    )
  )
}

///|
pub fn UrlMatchPattern::test_sdk_host(
  self : UrlMatchPattern,
  host : String,
) -> Bool raise SdkUrlPatternError {
  match sdk_parts(self) {
    Some((parts, _)) => sdk_host(parts, host)
    None => raise SdkUrlPatternError::InvalidPattern
  }
}

///|
fn sdk_port(parts : MatchParts, port : String?, protocol : String) -> Bool {
  if port is None && parts.port is None {
    return true
  }
  let default_port = match protocol {
    "http" => Some("80")
    "https" => Some("443")
    "ftp" => Some("21")
    _ => None
  }
  let actual = match port {
    Some(value) if value.length() > 0 => Some(value)
    _ => default_port
  }
  let expected = match parts.port {
    Some("*") => return true
    Some(value) => Some(value)
    None => default_port
  }
  expected == actual
}

///|
pub fn UrlMatchPattern::test_sdk_port(
  self : UrlMatchPattern,
  port : String?,
  protocol? : String,
) -> Bool raise SdkUrlPatternError {
  match sdk_parts(self) {
    Some((parts, _)) => sdk_port(parts, port, protocol.unwrap_or(""))
    None => raise SdkUrlPatternError::InvalidPattern
  }
}

///|
pub fn UrlMatchPattern::matches_sdk_url(
  self : UrlMatchPattern,
  text : String,
) -> Bool raise SdkUrlPatternError {
  if self.pattern() == URL_MATCH_ALL {
    return true
  }
  match sdk_parts(self) {
    None => false
    Some((parts, atoms)) => {
      let url = Url::from_text(text)
      let protocol = url.protocol().unwrap_or("")
      if !is_allowed_protocol(protocol) ||
        protocol == "*" ||
        !(parts.protocols.contains("*") || parts.protocols.contains(protocol)) {
        return false
      }
      sdk_host(parts, url.get_host()) &&
      sdk_port(parts, url.port_text(), protocol) &&
      sdk_match_path(parts, atoms, url.get_path())
    }
  }
}

///|
pub fn UrlMatchPatternList::matches_sdk_url(
  self : UrlMatchPatternList,
  text : String,
) -> Bool raise SdkUrlPatternError {
  // SDK constructs every member before testing. Validate regex syntax even
  // when an earlier member would otherwise short-circuit the search.
  let all = self.all()
  for pattern in all {
    ignore(sdk_parts(pattern))
  }
  for pattern in all {
    if pattern.matches_sdk_url(text) {
      return true
    }
  }
  false
}

///|
fn validate_sdk_match_list(
  list : UrlMatchPatternList,
) -> Unit raise SdkUrlPatternError {
  for pattern in list.all() {
    ignore(sdk_parts(pattern))
  }
}

///|
fn Certificate::validate_sdk_patterns(
  self : Certificate,
) -> Unit raise SdkUrlPatternError {
  match self.matches_value {
    Some(matches) => validate_sdk_match_list(matches)
    None => ()
  }
}

///|
pub fn Certificate::can_apply_to_sdk(
  self : Certificate,
  text : String,
) -> Bool raise SdkUrlPatternError {
  self.validate_sdk_patterns()
  if text.length() == 0 || Url::from_text(text).protocol() != Some("https") {
    return false
  }
  match self.matches_value {
    Some(matches) => matches.matches_sdk_url(text)
    None => false
  }
}

///|
pub fn CertificateList::resolve_one_sdk(
  self : CertificateList,
  text : String,
) -> Certificate? raise SdkUrlPatternError {
  let all = self.items.all()
  for certificate in all {
    certificate.validate_sdk_patterns()
  }
  for certificate in all {
    if certificate.can_apply_to_sdk(text) {
      return Some(certificate)
    }
  }
  None
}

///|
fn ProxyConfig::validate_sdk_patterns(
  self : ProxyConfig,
) -> Unit raise SdkUrlPatternError {
  ignore(sdk_parts(self.match_value))
  match self.bypass_value {
    Some(bypass) => validate_sdk_match_list(bypass)
    None => ()
  }
}

///|
pub fn ProxyConfig::matches_sdk_url(
  self : ProxyConfig,
  text : String,
) -> Bool raise SdkUrlPatternError {
  self.validate_sdk_patterns()
  let url = Url::from_text(text)
  let protocol = url.protocol().unwrap_or("http")
  if protocol != "http" && protocol != "https" {
    return false
  }
  let target = if url.protocol() is None { "http://" + text } else { text }
  match self.bypass_value {
    Some(bypass) => if bypass.matches_sdk_url(target) { return false }
    None => ()
  }
  self.match_value.matches_sdk_url(target)
}

///|
pub fn ProxyConfigList::resolve_sdk(
  self : ProxyConfigList,
  text : String,
) -> ProxyConfig? raise SdkUrlPatternError {
  let all = self.items.all()
  for proxy in all {
    proxy.validate_sdk_patterns()
  }
  for proxy in all {
    if !proxy.disabled() && proxy.matches_sdk_url(text) {
      return Some(proxy)
    }
  }
  None
}
