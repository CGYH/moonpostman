///|
fn variable_of(
  key : String,
  value : String,
  disabled~ : Bool = false,
) -> @variable.Variable {
  let variable = @variable.Variable::from_parts(key, Json::string(value))
  variable.update(Some(Json::object({ "disabled": Json::boolean(disabled) })))
  variable
}

///|
test "variable list resolves last enabled duplicate" {
  let list = @variable.VariableList::from_variables([
    variable_of("alpha", "old"),
    variable_of("alpha", "new"),
    variable_of("alpha", "disabled", disabled=true),
  ])
  assert_eq(list.one_normalized("alpha").unwrap().to_string(), "new")
  assert_eq(list.replace("{{alpha}}"), "new")
  assert_eq(
    list.to_object().get("alpha"),
    Some(Json::string("disabled")),
    msg=list.to_json().stringify(),
  )
  assert_eq(
    list.to_object(exclude_disabled=true).get("alpha"),
    Some(Json::string("new")),
  )
}

///|
test "variable list recursively resolves and leaves unknown tokens" {
  let list = @variable.VariableList::from_variables([
    variable_of("alpha", "{{beta}}-bar"),
    variable_of("beta", "{{name}}"),
    variable_of("name", "foo"),
  ])
  let resolved = list.substitute(
    Json::object({ "xyz": Json::string("{{alpha}}") }),
  )
  assert_eq(resolved, Json::object({ "xyz": Json::string("foo-bar") }))
  assert_eq(list.replace("{{missing}}"), "{{missing}}")
}

///|
test "variable list syncs objects and retains type" {
  let list = @variable.VariableList::from_variables([
    @variable.Variable::from_parts(
      "oneNumber",
      Json::number(3.142),
      type_="number",
    ),
  ])
  let operations = list
    .sync_from_object(
      Map([("oneNumber", Json::string("17")), ("created", Json::string("yes"))]),
      track=true,
    )
    .unwrap()
  assert_eq(operations.updated, ["oneNumber"])
  assert_eq(operations.created, ["created"])
  assert_eq(operations.deleted, [])
  assert_eq(list.one("oneNumber").unwrap().type_name(), "number")
  assert_eq(
    list.one("oneNumber").unwrap().get(),
    @variable.Value(Json::number(17)),
  )
  let target = list.sync_to_object(
    target=Map([("extra", Json::string("remove"))]),
  )
  assert_eq(target.get("oneNumber"), Some(Json::number(17)))
  assert_eq(target.get("created"), Some(Json::string("yes")))
  assert_false(target.contains("extra"))
}

///|
test "variable scope resolves prefix and ordered layers" {
  let layer = @variable.VariableList::from_variables([
    variable_of("vault:host", "layer"),
    variable_of("vault:layer", "value"),
  ])
  let scope = @variable.VariableScope::new(
    definition=Json::object({
      "prefix": Json::string("vault:"),
      "values": Json::array([
        Json::object({
          "key": Json::string("vault:host"),
          "value": Json::string("local_scope"),
        }),
      ]),
    }),
    layers=[layer],
  )
  assert_eq(scope.get("host"), @variable.Value(Json::string("local_scope")))
  assert_eq(scope.get("layer"), @variable.Value(Json::string("value")))
  assert_eq(
    scope.replace_text("{{vault:host}}/{{vault:layer}}"),
    "local_scope/value",
  )
  assert_eq(
    scope.to_object().get("vault:host"),
    Some(Json::string("local_scope")),
  )
}

///|
test "variable scope set unset disabled and clear" {
  let scope = @variable.VariableScope::new(
    definition=Json::array([
      Json::object({
        "key": Json::string("key"),
        "value": Json::string("disabled"),
        "disabled": Json::boolean(true),
      }),
    ]),
  )
  assert_false(scope.has("key"))
  scope.set("key", @variable.Value(Json::string("enabled")))
  assert_eq(scope.values.count(), 2)
  assert_eq(scope.get("key"), @variable.Value(Json::string("enabled")))
  scope.unset("key")
  assert_eq(scope.values.count(), 1)
  assert_true(scope.get("key") is Undefined)
  scope.unset("key")
  assert_eq(scope.values.count(), 1)
  scope.clear()
  assert_eq(scope.values.count(), 0)
}

///|
test "variable scope tracks and replays secret mutations" {
  let first = @variable.VariableScope::new()
  let second = @variable.VariableScope::new()
  first.enable_tracking()
  first.set(
    "password",
    @variable.Value(Json::string("secret-value")),
    options=@variable.VariableSetOptions::new(secret=true),
  )
  first.set("other", @variable.Value(Json::string("value")))
  first.unset("other")
  assert_eq(first.mutation_tracker().unwrap().count(), 3)
  first.mutation_tracker().unwrap().apply_on(target=second)
  assert_eq(
    second.values.one("password").unwrap().secret(),
    Some(Json::boolean(true)),
  )
  assert_eq(
    second.get("password"),
    @variable.Value(Json::string("secret-value")),
  )
  assert_eq(second.values.count(), 1)
  assert_false(second.to_json().stringify().contains("_postman_enableTracking"))
}

///|
test "variable scope serializes and restores without layers" {
  let scope = @variable.VariableScope::new(
    definition=Json::object({
      "id": Json::string("scope-id"),
      "name": Json::string("environment"),
      "prefix": Json::string("p:"),
      "values": Json::array([
        Json::object({
          "key": Json::string("p:key"),
          "value": Json::string("value"),
        }),
      ]),
    }),
  )
  assert_eq(scope.id(), Some("scope-id"))
  assert_eq(scope.name(), Some("environment"))
  let restored = @variable.VariableScope::new(definition=scope.to_json())
  assert_eq(restored.to_json(), scope.to_json())
  assert_eq(restored.get("key"), @variable.Value(Json::string("value")))
}

///|
test "variable scope implements five layer precedence" {
  let global = @variable.VariableList::from_variables([
    variable_of("host", "global"),
  ])
  let collection = @variable.VariableList::from_variables([
    variable_of("host", "collection"),
  ])
  let environment = @variable.VariableList::from_variables([
    variable_of("host", "environment"),
  ])
  let data = @variable.VariableList::from_variables([
    variable_of("host", "data"),
  ])
  let local_scope = @variable.VariableScope::from_variable_list(
    @variable.VariableList::from_variables([variable_of("host", "local")]),
    layers=[data, environment, collection, global],
  )
  assert_eq(local_scope.get("host"), @variable.Value(Json::string("local")))
  assert_eq(local_scope.to_object().get("host"), Some(Json::string("local")))
}

///|
test "variable list handles special keys cyclic and poly chained replacements" {
  let special = @variable.VariableList::from_variables([
    variable_of("alp/ha", "slash"),
    variable_of("al\\pha", "backslash"),
  ])
  assert_eq(special.replace("{{alp/ha}}"), "slash")
  assert_eq(special.replace("{{al\\pha}}"), "backslash")
  let cyclic = @variable.VariableList::from_variables([
    variable_of("alpha", "{{beta}}"),
    variable_of("beta", "{{gamma}}"),
    variable_of("gamma", "{{delta}}"),
    variable_of("delta", "{{beta}}"),
  ])
  assert_eq(cyclic.replace("{{alpha}}"), "{{beta}}")
  let poly = @variable.VariableList::from_variables([
    variable_of("alpha", "{{beta-{{gamma}}}}"),
    variable_of("gamma", "delta"),
    variable_of("beta-delta", "epsilon"),
  ])
  assert_eq(poly.replace("{{alpha}}"), "epsilon")
}

///|
test "variable list does not resolve faker dynamic values" {
  let list = @variable.VariableList::from_variables([
    variable_of("somevar", "value"),
  ])
  assert_eq(
    list.replace("{{$guid}} {{$timestamp}} {{somevar}}"),
    "{{$guid}} {{$timestamp}} value",
  )
}

///|
test "variable list assimilate retains descriptions" {
  let list = @variable.VariableList::from_variables([
    variable_of("spacecraftId", "<string>"),
  ])
  let updated = @variable.Variable::new(
    Some(
      Json::object({
        "key": Json::string("spacecraftId"),
        "value": Json::string("<string>"),
        "description": Json::string("PATH_PARAM_DESCRIPTION"),
        "disabled": Json::boolean(false),
      }),
    ),
  )
  list.items.assimilate_members([updated])
  assert_eq(
    list.one("spacecraftId").unwrap().description_content(),
    Some("PATH_PARAM_DESCRIPTION"),
  )
  assert_eq(
    list.one("spacecraftId").unwrap().description_type(),
    Some("text/plain"),
  )
}

///|
test "variable list sync prune and no tracking variants" {
  let list = @variable.VariableList::from_variables([
    variable_of("original1", "one"),
    variable_of("original2", "two"),
  ])
  let result = list
    .sync_from_object(
      Map([
        ("original1", Json::string("updated")),
        ("synced1", Json::string("synced")),
      ]),
      track=true,
    )
    .unwrap()
  assert_eq(result.created, ["synced1"])
  assert_eq(result.updated, ["original1"])
  assert_eq(result.deleted, ["original2"])
  assert_eq(list.sync_from_object(Map([]), prune=false), None)
  assert_eq(list.count(), 2)
}

///|
test "variable scope constructor and json layers" {
  let scope = @variable.VariableScope::new()
  assert_true(scope.id().unwrap().length() == 36)
  assert_eq(scope.values.count(), 0)
  let source = @variable.VariableList::from_variables([
    variable_of("foo", "bar"),
  ])
  let copied = @variable.VariableScope::from_variable_list(source)
  assert_eq(copied.values.count(), 1)
  copied.set("foo", @variable.Value(Json::string("changed")))
  assert_eq(source.one("foo").unwrap().to_string(), "bar")
  assert_false(copied.to_json().stringify().contains("_layers"))
}

///|
test "variable scope get skips disabled and uses nearest enabled layer" {
  let scope = @variable.VariableScope::new(
    definition=Json::array([
      Json::object({
        "key": Json::string("alpha"),
        "value": Json::string("disabled"),
        "disabled": Json::boolean(true),
      }),
    ]),
  )
  scope.add_layer(
    @variable.VariableList::from_variables([
      variable_of("alpha", "first"),
      variable_of("alpha", "last", disabled=true),
    ]),
  )
  scope.add_layer(
    @variable.VariableList::from_variables([variable_of("alpha", "second")]),
  )
  assert_eq(scope.get("alpha"), @variable.Value(Json::string("first")))
  assert_true(scope.has("alpha"))
  assert_true(scope.get("missing") is Undefined)
}

///|
test "variable scope replace handles arrays objects and disabled values" {
  let scope = @variable.VariableScope::new(
    definition=Json::array([
      Json::object({
        "key": Json::string("name"),
        "value": Json::string("Cooper"),
      }),
      Json::object({
        "key": Json::string("job"),
        "value": Json::string("Postman"),
      }),
      Json::object({
        "key": Json::string("off"),
        "value": Json::string("no"),
        "disabled": Json::boolean(true),
      }),
    ]),
  )
  assert_eq(
    scope.replace_text("I am {{name}} and {{job}} {{off}}"),
    "I am Cooper and Postman {{off}}",
  )
  let value = Json::array([
    Json::object({ "name": Json::string("{{name}}") }),
    Json::object({ "job": Json::string("{{job}}") }),
  ])
  assert_eq(
    scope.replace_in(value),
    Json::array([
      Json::object({ "name": Json::string("Cooper") }),
      Json::object({ "job": Json::string("Postman") }),
    ]),
  )
  assert_eq(scope.replace_text("{{ name }}"), "{{ name }}")
}

///|
test "variable scope object precedence and duplicate projection" {
  let global = @variable.VariableList::from_variables([
    variable_of("foo", "global"),
    variable_of("bar", "global"),
    variable_of("baz", "global"),
  ])
  let local_values = @variable.VariableList::from_variables([
    variable_of("bar", "local"),
    variable_of("baz", "local"),
  ])
  let environment = @variable.VariableList::from_variables([
    variable_of("baz", "environment"),
  ])
  let scope = @variable.VariableScope::new(layers=[
    environment, local_values, global,
  ])
  let object = scope.to_object()
  assert_eq(object.get("foo"), Some(Json::string("global")))
  assert_eq(object.get("bar"), Some(Json::string("local")))
  assert_eq(object.get("baz"), Some(Json::string("environment")))
  let duplicate = @variable.VariableList::from_variables([
    variable_of("key", "first"),
    variable_of("key", "last"),
  ])
  assert_eq(duplicate.to_object().get("key"), Some(Json::string("last")))
}

///|
test "variable scope tracking lifecycle and serialization" {
  let scope = @variable.VariableScope::new()
  assert_true(scope.mutation_tracker() is None)
  scope.set("foo", @variable.Value(Json::string("foo")))
  assert_true(scope.mutation_tracker() is None)
  scope.enable_tracking(
    options=Json::object({ "autoCompact": Json::boolean(true) }),
  )
  scope.set("foo", @variable.Value(Json::string("changed")))
  assert_eq(scope.mutation_tracker().unwrap().count(), 1)
  assert_true(scope.mutation_tracker().unwrap().auto_compact())
  scope.enable_tracking()
  assert_eq(scope.mutation_tracker().unwrap().count(), 1)
  scope.disable_tracking()
  scope.set("foo", @variable.Value(Json::string("ignored")))
  assert_eq(scope.mutation_tracker().unwrap().count(), 1)
  assert_false(scope.tracking_enabled())
  let serialized = scope.to_json()
  assert_false(serialized.stringify().contains("_postman_enableTracking"))
  let restored = @variable.VariableScope::new(definition=serialized)
  assert_eq(
    restored.mutation_tracker().unwrap().to_json(),
    scope.mutation_tracker().unwrap().to_json(),
  )
}

///|
test "variable scope replay keeps secret but does not track type" {
  let first = @variable.VariableScope::new()
  let second = @variable.VariableScope::new()
  first.enable_tracking()
  first.set(
    "apiKey",
    @variable.Value(Json::string("12345")),
    options=@variable.VariableSetOptions::new(type_name="string", secret=true),
  )
  first.set(
    "userId",
    @variable.Value(Json::string("42")),
    options=@variable.VariableSetOptions::new(type_name="number"),
  )
  first.mutation_tracker().unwrap().apply_on(target=second)
  assert_eq(
    second.values.one("apiKey").unwrap().secret(),
    Some(Json::boolean(true)),
  )
  assert_eq(second.values.one("apiKey").unwrap().type_name(), "any")
  assert_eq(
    second.values.one("userId").unwrap().get(),
    @variable.Value(Json::string("42")),
  )
}

///|
test "variable scope prefix mutations replay identically" {
  let definition = Json::object({
    "prefix": Json::string("vault:"),
    "values": Json::array([
      Json::object({
        "key": Json::string("vault:foo"),
        "value": Json::string("foo"),
      }),
      Json::object({
        "key": Json::string("vault:bar"),
        "value": Json::string("bar"),
      }),
    ]),
  })
  let first = @variable.VariableScope::new(definition~)
  let second = @variable.VariableScope::new(definition~)
  first.enable_tracking()
  first.set("foo", @variable.Value(Json::string("updated")))
  first.set("baz", @variable.Value(Json::string("created")))
  first.unset("bar")
  first.mutation_tracker().unwrap().apply_on(target=second)
  assert_eq(first.values.to_json(), second.values.to_json())
}

///|
test "variable scope clear tracks each key and enable resets restored mutations" {
  let scope = @variable.VariableScope::new(
    definition=Json::object({
      "values": Json::array([
        Json::object({
          "key": Json::string("foo"),
          "value": Json::string("foo"),
        }),
        Json::object({
          "key": Json::string("bar"),
          "value": Json::string("bar"),
        }),
      ]),
    }),
  )
  scope.enable_tracking()
  scope.clear()
  assert_eq(scope.mutation_tracker().unwrap().count(), 2)
  let restored = @variable.VariableScope::new(
    definition=Json::object({
      "mutations": Json::object({
        "stream": Json::array([
          Json::array([Json::string("foo"), Json::string("foo")]),
        ]),
      }),
    }),
  )
  assert_eq(restored.mutation_tracker().unwrap().count(), 1)
  restored.set("bar", @variable.Value(Json::string("bar")))
  assert_eq(restored.mutation_tracker().unwrap().count(), 1)
  restored.enable_tracking()
  assert_eq(restored.mutation_tracker().unwrap().count(), 0)
  restored.enable_tracking()
  restored.disable_tracking()
  restored.disable_tracking()
  assert_false(restored.tracking_enabled())
}
