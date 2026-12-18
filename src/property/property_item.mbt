///|
pub impl PropertyItem for Property with fn item_index_value(self, key) {
  match key {
    "id" => self.id_value
    "name" => self.name_value
    _ =>
      match self.extra.get(key) {
        Some(value) => json_string_value(value)
        None => None
      }
  }
}

///|
pub impl PropertyItem for Property with fn item_value(self) {
  self.to_json()
}

///|
pub impl PropertyItem for Property with fn item_json(self) {
  self.to_json()
}

///|
pub impl PropertyItem for Property with fn item_disabled(self) {
  self.is_disabled()
}

///|
pub impl PropertyItem for Property with fn item_supports_update(_self) {
  true
}

///|
pub impl PropertyItem for Property with fn item_update(self, source) {
  match source.id_value {
    Some(value) => self.id_value = Some(value)
    None => ()
  }
  match source.name_value {
    Some(value) => self.name_value = Some(value)
    None => ()
  }
  match source.disabled_value {
    Some(value) => self.disabled_value = Some(value)
    None => ()
  }
  match source.description_value {
    Some(value) => self.description_value = Some(value)
    None => ()
  }
  source.extra.each(fn(key, value) { self.extra.set(key, value) })
}
