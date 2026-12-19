///|
/// JavaScript's undefined is distinct from JSON null and must not be collapsed.
#derive(Eq, Debug)
pub(all) enum VariableValue {
  Undefined
  Value(Json)
}

///|
pub fn VariableValue::to_string(self : VariableValue) -> String {
  match self {
    Undefined => "undefined"
    Value(value) => value.stringify()
  }
}

///|
/// JavaScript ToString for the JSON values accepted by this package.
pub fn js_string(value : Json) -> String {
  match value {
    Json::Null => "null"
    Json::True => "true"
    Json::False => "false"
    Json::Number(number, ..) =>
      if number != number {
        "NaN"
      } else if number == 1.0 / 0.0 {
        "Infinity"
      } else if number == -1.0 / 0.0 {
        "-Infinity"
      } else {
        Json::number(number).stringify()
      }
    Json::String(text) => text
    Json::Array(items) => {
      let builder = StringBuilder(capacity=16)
      for index, item in items {
        if index > 0 {
          builder.write_char(',')
        }
        match item {
          Json::Null => ()
          _ => builder.write_string(js_string(item))
        }
      }
      builder.to_string()
    }
    Json::Object(_) => "[object Object]"
  }
}

///|
/// JavaScript Number conversion for data values, including array ToPrimitive.
pub fn js_number(value : VariableValue) -> Double {
  match value {
    Undefined => 0.0 / 0.0
    Value(Json::Null) => 0.0
    Value(Json::True) => 1.0
    Value(Json::False) => 0.0
    Value(Json::Number(number, ..)) => number
    Value(Json::String(text)) => parse_number_string(text)
    Value(Json::Array(items)) =>
      parse_number_string(js_string(Json::array(items)))
    Value(Json::Object(_)) => 0.0 / 0.0
  }
}

///|
fn parse_number_string(text : String) -> Double {
  let trimmed = text.trim().to_owned()
  if trimmed.length() == 0 {
    return 0.0
  }
  @string.parse_double(trimmed) catch {
    _ => 0.0 / 0.0
  }
}

///|
pub fn js_truthy(value : VariableValue) -> Bool {
  match value {
    Undefined => false
    Value(Json::Null) => false
    Value(Json::False) => false
    Value(Json::Number(number, ..)) => number != 0.0 && number == number
    Value(Json::String(text)) => text.length() > 0
    _ => true
  }
}

///|
pub fn json_to_value(value : Json?) -> VariableValue {
  match value {
    Some(item) => Value(item)
    None => Undefined
  }
}

///|
pub fn value_to_json(value : VariableValue) -> Json? {
  match value {
    Undefined => None
    Value(item) => Some(item)
  }
}
