///|
fn number_text(value : @variable.VariableValue) -> String {
  match value {
    @variable.Value(Json::Number(number, ..)) =>
      Json::number(number).stringify()
    _ => "not-number"
  }
}

///|
test "variable initializes with any and undefined" {
  let variable = @variable.Variable::empty()
  assert_eq(variable.type_name(), "any")
  assert_true(variable.raw() is Undefined)
  assert_eq(variable.to_string(), "")
}

///|
test "variable conversion follows JavaScript scalar rules" {
  assert_eq(@variable.js_number(@variable.Value(Json::string(""))), 0.0)
  assert_eq(@variable.js_number(@variable.Value(Json::null())), 0.0)
  assert_eq(@variable.js_number(@variable.Value(Json::boolean(true))), 1.0)
  assert_eq(@variable.js_number(@variable.Value(Json::boolean(false))), 0.0)
  assert_eq(@variable.js_number(@variable.Value(Json::string("3.142"))), 3.142)
  assert_true(
    @variable.js_number(@variable.Value(Json::string("foo"))) !=
    @variable.js_number(@variable.Value(Json::string("foo"))),
  )
  assert_eq(
    @variable.js_string(
      Json::array([Json::number(1), Json::string("2"), Json::boolean(true)]),
    ),
    "1,2,true",
  )
  assert_eq(@variable.js_string(Json::array([Json::null(), Json::null()])), ",")
  assert_eq(@variable.js_string(Json::object({})), "[object Object]")
}

///|
test "variable array and object use stored JSON text and validate root on get" {
  let array = @variable.Variable::from_parts(
    "a",
    Json::array([Json::number(1), Json::string("2"), Json::boolean(true)]),
    type_="array",
  )
  assert_eq(array.raw(), @variable.Value(Json::string("[1,\"2\",true]")))
  assert_eq(
    array.get(),
    @variable.Value(
      Json::array([Json::number(1), Json::string("2"), Json::boolean(true)]),
    ),
  )
  let object = @variable.Variable::from_parts(
    "o",
    Json::object({ "foo": Json::string("bar") }),
    type_="object",
  )
  assert_eq(object.raw(), @variable.Value(Json::string("{\"foo\":\"bar\"}")))
  assert_eq(
    object.get(),
    @variable.Value(Json::object({ "foo": Json::string("bar") })),
  )
  let malformed = @variable.Variable::from_parts(
    "bad",
    Json::string("not json"),
    type_="array",
  )
  assert_eq(malformed.raw(), @variable.Value(Json::string("not json")))
  assert_true(malformed.get() is Undefined)
  let null_array = @variable.Variable::from_parts(
    "n",
    Json::null(),
    type_="array",
  )
  assert_eq(null_array.raw(), @variable.Value(Json::string("null")))
  assert_true(null_array.get() is Undefined)
}

///|
test "variable metadata and to_json round trip" {
  let variable = @variable.Variable::new(
    Some(
      Json::object({
        "key": Json::string("apiKey"),
        "value": Json::string("123"),
        "type": Json::string("string"),
        "system": Json::boolean(false),
        "secret": Json::boolean(true),
        "disabled": Json::boolean(false),
        "description": Json::string("demo"),
        "source": Json::object({ "provider": Json::string("postman") }),
      }),
    ),
  )
  assert_eq(variable.system(), Some(Json::boolean(false)))
  assert_eq(variable.secret(), Some(Json::boolean(true)))
  assert_eq(variable.description_content(), Some("demo"))
  assert_eq(variable.to_string(), "123")
  assert_eq(
    @variable.Variable::new(Some(variable.to_json())).to_json(),
    variable.to_json(),
  )
}

///|
test "variable value_type recasts existing values" {
  let variable = @variable.Variable::from_parts(
    "v",
    Json::number(3.142),
    type_="string",
  )
  assert_eq(variable.to_string(), "3.142")
  assert_eq(variable.value_type(name="NUMBER"), "number")
  assert_eq(number_text(variable.get()), "3.142")
  let array = @variable.Variable::from_parts(
    "a",
    Json::array([Json::number(1), Json::number(2)]),
    type_="string",
  )
  assert_eq(array.to_string(), "1,2")
  let _ = array.value_type(name="array")
  assert_true(array.get() is Undefined)
}

///|
test "variable system and secret preserve explicit false and update" {
  let variable = @variable.Variable::empty()
  assert_eq(variable.system(), None)
  assert_eq(variable.secret(), None)
  variable.update(
    Some(
      Json::object({
        "system": Json::boolean(true),
        "secret": Json::boolean(true),
      }),
    ),
  )
  assert_eq(variable.system(), Some(Json::boolean(true)))
  assert_eq(variable.secret(), Some(Json::boolean(true)))
  variable.update(
    Some(
      Json::object({
        "system": Json::boolean(false),
        "secret": Json::boolean(false),
      }),
    ),
  )
  assert_eq(variable.system(), Some(Json::boolean(false)))
  assert_eq(variable.secret(), Some(Json::boolean(false)))
}

///|
test "variable source and disabled metadata update" {
  let source = Json::object({
    "provider": Json::string("postman"),
    "postman": Json::object({
      "type": Json::string("local"),
      "secretId": Json::string("123"),
      "vaultId": Json::string("456"),
    }),
  })
  let variable = @variable.Variable::new(
    Some(Json::object({ "source": source, "disabled": Json::boolean(true) })),
  )
  assert_eq(variable.source(), Some(source))
  assert_true(variable.disabled())
  variable.update(Some(Json::object({ "disabled": Json::boolean(false) })))
  assert_false(variable.disabled())
}

///|
test "variable description updates after construction" {
  let variable = @variable.Variable::empty()
  variable.update(Some(Json::object({ "description": Json::string("Hello") })))
  assert_eq(variable.description_content(), Some("Hello"))
  variable.update(Some(Json::object({ "description": Json::string("world") })))
  assert_eq(variable.description_content(), Some("world"))
}

///|
test "variable any preserves all JSON types and to_string scalar edges" {
  let variable = @variable.Variable::empty()
  variable.set(@variable.Value(Json::string("")))
  assert_eq(variable.to_string(), "")
  variable.set(@variable.Value(Json::boolean(false)))
  assert_eq(variable.to_string(), "false")
  variable.set(@variable.Value(Json::number(0)))
  assert_eq(variable.to_string(), "0")
  variable.set(@variable.Value(Json::null()))
  assert_eq(variable.to_string(), "null")
  let object = Json::object({ "foo": Json::string("bar") })
  variable.set(@variable.Value(object))
  assert_eq(variable.get(), @variable.Value(object))
  variable.set(@variable.Undefined)
  assert_eq(variable.to_string(), "")
}

///|
test "variable number handles null booleans whitespace and invalid text" {
  assert_eq(@variable.js_number(@variable.Value(Json::null())), 0.0)
  assert_eq(@variable.js_number(@variable.Value(Json::boolean(true))), 1.0)
  assert_eq(@variable.js_number(@variable.Value(Json::boolean(false))), 0.0)
  assert_eq(@variable.js_number(@variable.Value(Json::string("   "))), 0.0)
  let invalid = @variable.js_number(
    @variable.Value(Json::string("not-a-number")),
  )
  assert_true(invalid != invalid)
}

///|
test "variable string array and object conversions match JavaScript" {
  let variable = @variable.Variable::from_parts(
    "v",
    Json::array([
      Json::number(1),
      Json::number(2),
      Json::object({ "3": Json::boolean(true) }),
    ]),
    type_="string",
  )
  assert_eq(variable.to_string(), "1,2,[object Object]")
  let object = @variable.Variable::from_parts(
    "o",
    Json::object({ "foo": Json::string("bar") }),
    type_="string",
  )
  assert_eq(object.to_string(), "[object Object]")
}

///|
test "variable object rejects array and null roots on get" {
  let variable = @variable.Variable::empty()
  let _ = variable.value_type(name="object")
  variable.set(
    @variable.Value(Json::array([Json::object({ "foo": Json::string("bar") })])),
  )
  assert_true(variable.get() is Undefined)
  variable.set(@variable.Value(Json::null()))
  assert_eq(variable.raw(), @variable.Value(Json::string("null")))
  assert_true(variable.get() is Undefined)
}

///|
test "variable value_of sets and key remains unchanged by update" {
  let variable = @variable.Variable::from_parts("foo", Json::string("bar"))
  let result = variable.value_of(value=@variable.Value(Json::string("newVal")))
  assert_eq(result, @variable.Value(Json::string("newVal")))
  variable.update(Some(Json::object({ "key": Json::string("changed") })))
  assert_eq(variable.key_string(), Some("foo"))
}

///|
test "variable value_type handles missing unknown and case insensitive types" {
  let variable = @variable.Variable::from_parts(
    "foo",
    Json::string("123"),
    type_="string",
  )
  assert_eq(variable.value_type(), "string")
  assert_eq(variable.value_type(name="NUMBER"), "number")
  assert_eq(variable.get(), @variable.Value(Json::number(123)))
  assert_eq(variable.value_type(name="random"), "number")
  assert_eq(variable.get(), @variable.Value(Json::number(123)))
}

///|
test "variable non object update leaves original unchanged" {
  let variable = @variable.Variable::from_parts("foo", Json::string("bar"))
  variable.update(None)
  variable.update(Some(Json::string("ignored")))
  assert_eq(variable.key_string(), Some("foo"))
  assert_eq(variable.get(), @variable.Value(Json::string("bar")))
}

///|
test "variable cast only casts out without mutating stored value" {
  let variable = @variable.Variable::empty()
  variable.set(@variable.Value(Json::number(123)))
  assert_eq(
    variable.cast(@variable.Value(Json::number(456))),
    @variable.Value(Json::number(456)),
  )
  assert_eq(variable.get(), @variable.Value(Json::number(123)))
}

///|
test "variable nan and typed null stringify consistently" {
  let nan = 0.0 / 0.0
  let variable = @variable.Variable::from_parts("nan", Json::number(nan))
  assert_eq(variable.to_string(), "NaN")
  let number_null = @variable.Variable::from_parts(
    "n",
    Json::null(),
    type_="number",
  )
  assert_eq(number_null.to_string(), "0")
  let boolean_string = @variable.Variable::from_parts(
    "b",
    Json::string("false"),
    type_="boolean",
  )
  assert_eq(boolean_string.to_string(), "true")
}

///|
test "variable lazy provider evaluates per read and survives type change" {
  let calls = [0]
  let variable = @variable.Variable::new_with_provider(
    Some(
      Json::object({
        "key": Json::string("lazy"),
        "type": Json::string("number"),
      }),
    ),
    fn() {
      calls[0] += 1
      Json::string(calls[0].to_string())
    },
  )
  assert_true(variable.has_provider())
  assert_eq(variable.get(), @variable.Value(Json::number(1)))
  assert_eq(variable.get(), @variable.Value(Json::number(2)))
  assert_eq(calls[0], 2)
  assert_eq(variable.value_of(), @variable.Value(Json::number(3)))
  assert_eq(variable.to_string(), "4")
  let list = @variable.VariableList::new()
  list.add(variable)
  assert_eq(list.replace("{{lazy}}"), "5")
  assert_eq(calls[0], 5)
  assert_eq(list.to_object().get("lazy"), Some(Json::number(6)))
  let before_export = calls[0]
  let exported = variable.to_json()
  assert_eq(calls[0], before_export)
  assert_eq(
    @property.json_object_get(exported, "value"),
    Some(Json::object({})),
  )
  let reimported = @variable.Variable::new(Some(exported))
  assert_false(reimported.has_provider())
  variable.set(@variable.Value(Json::number(9)))
  assert_false(variable.has_provider())
  assert_eq(variable.get(), @variable.Value(Json::number(9)))
  assert_eq(calls[0], before_export)
  let preserved = @variable.Variable::new_with_provider(
    Some(
      Json::object({
        "key": Json::string("lazyBool"),
        "type": Json::string("string"),
      }),
    ),
    fn() {
      calls[0] += 1
      Json::string("foo")
    },
  )
  let before_type_change = calls[0]
  assert_eq(preserved.value_type(name="boolean"), "boolean")
  assert_eq(calls[0], before_type_change)
  assert_true(preserved.has_provider())
  assert_eq(preserved.get(), @variable.Value(Json::boolean(true)))
  assert_eq(calls[0], before_type_change + 1)
}

///|
test "variable custom converter registration reads and writes" {
  let upper = @variable.VariableConverter::new(
    fn(value) {
      match value {
        @variable.Value(Json::String(text)) =>
          @variable.Value(Json::string(text.to_upper()))
        _ => value
      }
    },
    fn(value) {
      match value {
        @variable.Value(Json::String(text)) =>
          @variable.Value(Json::string(text.to_upper()))
        _ => value
      }
    },
  )
  @variable.register_variable_type("Upper", upper)
  assert_true(@variable.is_registered_variable_type("UPPER"))
  let variable = @variable.Variable::from_parts(
    "custom",
    Json::string("abc"),
    type_="UpPeR",
  )
  assert_eq(variable.type_name(), "upper")
  assert_eq(variable.get(), @variable.Value(Json::string("ABC")))
  variable.set(@variable.Value(Json::string("def")))
  assert_eq(variable.get(), @variable.Value(Json::string("DEF")))
  assert_eq(
    @property.json_object_get(variable.to_json(), "type"),
    Some(Json::string("upper")),
  )
  assert_eq(
    @property.json_object_get(variable.to_json(), "value"),
    Some(Json::string("DEF")),
  )
  @variable.unregister_variable_type("UPPER")
  assert_false(@variable.is_registered_variable_type("upper"))
  assert_eq(variable.type_name(), "upper")
}

///|
test "variable array and object preserve malformed text until get" {
  let array = @variable.Variable::from_parts(
    "a",
    Json::string("{bad"),
    type_="array",
  )
  let object = @variable.Variable::from_parts(
    "o",
    Json::string("[bad"),
    type_="object",
  )
  assert_eq(array.raw(), @variable.Value(Json::string("{bad")))
  assert_eq(object.raw(), @variable.Value(Json::string("[bad")))
  assert_true(array.get() is Undefined)
  assert_true(object.get() is Undefined)
}
