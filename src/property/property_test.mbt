///|
fn object_text(json : Json, key : String) -> String {
  match @property.json_object_get(json, key) {
    Some(Json::String(text)) => text
    Some(value) => value.stringify()
    None => ""
  }
}

///|
fn snapshot_of(pairs : Array[(String, String)]) -> @property.VariableSnapshot {
  let pairs_json : Array[(String, Json)] = []
  for pair in pairs {
    pairs_json.push((pair.0, Json::string(pair.1)))
  }
  @property.VariableSnapshot::from_pairs(pairs_json)
}

///|
fn poly_chained(n : Int32) -> String {
  let mut text = ""
  for index in 0..<n {
    text = "{{" + index.to_string() + text
  }
  let mut suffix = ""
  for _index in 0..<n {
    suffix += "}}"
  }
  text + suffix
}

///|
fn numbered_variables(n : Int32) -> @property.VariableSnapshot {
  let entries : Array[@property.VariableEntry] = []
  for index in 0..<n {
    entries.push(
      @property.VariableEntry::new(index.to_string(), Json::string("")),
    )
  }
  @property.VariableSnapshot::new(entries)
}

///|
fn captures_unresolvable(property : @property.Property) -> Bool {
  try {
    let _ = property.to_object_resolved()
    false
  } catch {
    @property.PropertyError::VariablesUnresolvable => true
    @property.PropertyError::IdSourceRequired => false
  }
}

///|
test "Property sanity: empty property constructs" {
  let property = @property.Property::empty()
  assert_eq(property.id(), None)
  assert_eq(property.name(), None)
  assert_eq(property.disabled(), None)
}

///|
test "Property describe sets content and default mime type" {
  let property = @property.Property::empty()
  property.describe("Hello Postman")
  assert_eq(property.description_content(), Some("Hello Postman"))
  assert_eq(property.description_type(), Some("text/plain"))
}

///|
test "Property describe reuses an existing description value" {
  let property = @property.Property::new(
    Some(Json::object({ "description": Json::string("Sample description") })),
  )
  property.describe("New description")
  assert_eq(
    property.description_json(),
    Some(
      Json::object({
        "content": Json::string("New description"),
        "type": Json::string("text/plain"),
      }),
    ),
  )
}

///|
test "Property id prefers info over the definition root" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "id": Json::string("root-id"),
        "info": Json::object({ "id": Json::string("info-id") }),
      }),
    ),
  )
  assert_eq(property.id(), Some("info-id"))
}

///|
test "Property id falls back to the root and then to meta postman_id" {
  let rooted = @property.Property::new(
    Some(Json::object({ "id": Json::string("root-id") })),
  )
  assert_eq(rooted.id(), Some("root-id"))
  let meta_id = @property.Property::new(
    Some(Json::object({ "_postman_id": Json::string("meta-id") })),
  )
  assert_eq(meta_id.id(), Some("meta-id"))
}

///|
test "Property id is generated only when required and no source exists" {
  let source = @property.IdSource::new()
  let property = @property.Property::new_with_options(
    Some(Json::object({ "name": Json::string("no id") })),
    true,
    Some(source),
  ) catch {
    _ => abort("expected id generation to succeed")
  }
  let id = property.id().unwrap()
  assert_eq(id.length(), 36)
  assert_eq(id, "00000000-0000-4000-8000-000000000001")
  let second = source.next()
  assert_eq(second, "00000000-0000-4000-8000-000000000002")
  let not_required = @property.Property::new(
    Some(Json::object({ "name": Json::string("still no id") })),
  )
  assert_eq(not_required.id(), None)
}

///|
test "Property id generation without a source raises" {
  let raised = try {
    let _ = @property.Property::new_with_options(None, true, None)
    false
  } catch {
    @property.PropertyError::IdSourceRequired => true
    @property.PropertyError::VariablesUnresolvable => false
  }
  assert_true(raised)
}

///|
test "Property name ignores missing, empty and non-string values" {
  assert_eq(@property.Property::empty().name(), None)
  assert_eq(
    @property.Property::new(Some(Json::object({ "name": Json::string("") }))).name(),
    None,
  )
  assert_eq(
    @property.Property::new(Some(Json::object({ "name": Json::null() }))).name(),
    None,
  )
  assert_eq(
    @property.Property::new(
      Some(Json::object({ "name": Json::string("kept") })),
    ).name(),
    Some("kept"),
  )
}

///|
test "Property disabled records presence separately from the value" {
  assert_eq(@property.Property::empty().disabled(), None)
  assert_eq(
    @property.Property::new(Some(Json::object({ "disabled": Json::null() }))).disabled(),
    Some(false),
  )
  assert_eq(
    @property.Property::new(
      Some(Json::object({ "disabled": Json::string("yay") })),
    ).disabled(),
    Some(true),
  )
  assert_eq(
    @property.Property::new(
      Some(Json::object({ "disabled": Json::boolean(false) })),
    ).disabled(),
    Some(false),
  )
}

///|
test "Property toObjectResolved raises when no variables exist" {
  assert_true(captures_unresolvable(@property.Property::empty()))
}

///|
test "Property toObjectResolved excludes its own variables field" {
  let property = @property.Property::empty()
  property.set_variables(
    @property.VariableSnapshot::from_pairs([
      ("alpha", Json::string("foo")),
      ("beta", Json::string("bar")),
    ]),
  )
  assert_eq(property.to_object_resolved(), Json::object({}))
}

///|
test "Property toObjectResolved does not resolve disabled variables" {
  let property = @property.Property::empty()
  let parent = TestOwner::new("parent").with_variables(
    @property.VariableSnapshot::new([
      @property.VariableEntry::new(
        "disabled",
        Json::string("disabled-value"),
        disabled=true,
      ),
      @property.VariableEntry::new("enabled", Json::string("enabled-value")),
    ]),
  )
  property.set_parent(parent)
  let _ = property.set_field(
    "disabledLabel",
    Json::string("substituted-{{disabled}}"),
  )
  let _ = property.set_field("enabled", Json::string("substituted-{{enabled}}"))
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "disabledLabel"), "substituted-{{disabled}}")
  assert_eq(object_text(resolved, "enabled"), "substituted-enabled-value")
}

///|
test "Property toObjectResolved walks one parent up" {
  let property = @property.Property::empty()
  let parent = TestOwner::new("parent").with_variables(
    snapshot_of([("var1", "parent-value-1"), ("var2", "parent-value-2")]),
  )
  property.set_parent(parent)
  let _ = property.set_field("testProp1", Json::string("substituted-{{var1}}"))
  let _ = property.set_field("testProp2", Json::string("substituted-{{var2}}"))
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "testProp1"), "substituted-parent-value-1")
  assert_eq(object_text(resolved, "testProp2"), "substituted-parent-value-2")
}

///|
test "Property toObjectResolved prefers variables stored on itself" {
  let property = @property.Property::empty()
  property.set_variables(snapshot_of([("var1", "child-value-1")]))
  let parent = TestOwner::new("parent").with_variables(
    snapshot_of([("var1", "parent-value-1"), ("var2", "parent-value-2")]),
  )
  property.set_parent(parent)
  let _ = property.set_field("testProp1", Json::string("substituted-{{var1}}"))
  let _ = property.set_field("testProp2", Json::string("substituted-{{var2}}"))
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "testProp1"), "substituted-child-value-1")
  assert_eq(object_text(resolved, "testProp2"), "substituted-parent-value-2")
}

///|
test "Property toObjectResolved can use a reference scope" {
  let property = @property.Property::empty()
  property.set_variables(snapshot_of([("var1", "child-value-1")]))
  let parent = TestOwner::new("parent").with_variables(
    snapshot_of([("var1", "parent-value-1"), ("var2", "parent-value-2")]),
  )
  property.set_parent(parent)
  let _ = property.set_field("testProp1", Json::string("substituted-{{var1}}"))
  let _ = property.set_field("testProp2", Json::string("substituted-{{var2}}"))
  let scope = TestOwner::new("scope").with_variables(
    snapshot_of([("var1", "external-value-1"), ("var2", "external-value-2")]),
  )
  let resolved = property.to_object_resolved(scope~)
  assert_eq(object_text(resolved, "testProp1"), "substituted-external-value-1")
  assert_eq(object_text(resolved, "testProp2"), "substituted-external-value-2")
}

///|
test "Property toObjectResolved rides up the reference scope tree" {
  let property = @property.Property::empty()
  property.set_variables(snapshot_of([("var1", "child-value-1")]))
  let parent = TestOwner::new("parent").with_variables(
    snapshot_of([("var1", "parent-value-1"), ("var2", "parent-value-2")]),
  )
  property.set_parent(parent)
  let orphan = @property.Property::empty()
  let _ = orphan.set_field("testProp1", Json::string("substituted-{{var1}}"))
  let _ = orphan.set_field("testProp2", Json::string("substituted-{{var2}}"))
  orphan.set_variables(
    snapshot_of([("var1", "orphan-value-1"), ("var2", "orphan-value-2")]),
  )
  let resolved = orphan.to_object_resolved(scope=property)
  assert_eq(object_text(resolved, "testProp1"), "substituted-child-value-1")
  assert_eq(object_text(resolved, "testProp2"), "substituted-parent-value-2")
}

///|
test "Property toObjectResolved picks the last enabled duplicate" {
  let property = @property.Property::empty()
  property.set_variables(
    @property.VariableSnapshot::new([
      @property.VariableEntry::new("var1", Json::string("child-value-1")),
      @property.VariableEntry::new("var1", Json::string("child-value-2")),
      @property.VariableEntry::new(
        "var1",
        Json::string("child-value-3"),
        disabled=true,
      ),
    ]),
  )
  let parent = TestOwner::new("parent").with_variables(
    @property.VariableSnapshot::new([
      @property.VariableEntry::new("var1", Json::string("parent-value-1")),
      @property.VariableEntry::new(
        "var1",
        Json::string("parent-value-2"),
        disabled=true,
      ),
      @property.VariableEntry::new("var2", Json::string("parent-value-1")),
      @property.VariableEntry::new(
        "var2",
        Json::string("parent-value-2"),
        disabled=true,
      ),
    ]),
  )
  property.set_parent(parent)
  let _ = property.set_field("testProp1", Json::string("substituted-{{var1}}"))
  let _ = property.set_field("testProp2", Json::string("substituted-{{var2}}"))
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "testProp1"), "substituted-child-value-2")
  assert_eq(object_text(resolved, "testProp2"), "substituted-parent-value-1")
}

///|
test "Property toObjectResolved honors ignoreOwnVariables" {
  let property = @property.Property::empty()
  property.set_variables(snapshot_of([("var1", "ignore_me_please")]))
  let _ = property.set_field("testProp1", Json::string("prop-{{var1}}"))
  let overrides : Array[&@property.VariableSource] = [
    snapshot_of([("var1", "value-1")]),
  ]
  let resolved = property.to_object_resolved(
    overrides~,
    ignore_own_variables=true,
  )
  assert_eq(object_text(resolved, "testProp1"), "prop-value-1")
}

///|
test "Property toObjectResolved ignores scope variables when requested" {
  let property = @property.Property::empty()
  let scope = TestOwner::new("scope").with_variables(
    snapshot_of([("var1", "ignore_me_please")]),
  )
  let _ = property.set_field("testProp1", Json::string("prop-{{var1}}"))
  let overrides : Array[&@property.VariableSource] = [
    snapshot_of([("var1", "value-1")]),
  ]
  let resolved = property.to_object_resolved(
    scope~,
    overrides~,
    ignore_own_variables=true,
  )
  assert_eq(object_text(resolved, "testProp1"), "prop-value-1")
}

///|
test "Property findSubstitutions returns an empty array for invalid input" {
  assert_eq(@property.find_substitutions(Json::null()), [])
}

///|
test "Property findSubstitutions extracts variables from a string" {
  assert_eq(
    @property.find_substitutions(
      Json::string("hello {{world}} of {{computers}}!"),
    ),
    ["world", "computers"],
  )
}

///|
test "Property findSubstitutions walks arrays and skips non-strings" {
  let value = Json::array([
    Json::string("a {{var}}"),
    Json::string("b {{vbr}}"),
    Json::number(0),
    Json::number(1),
    Json::boolean(false),
    Json::null(),
  ])
  assert_eq(@property.find_substitutions(value), ["var", "vbr"])
}

///|
test "Property findSubstitutions walks objects in insertion order" {
  let value = Json::object({
    "key1": Json::string("a {{var}}"),
    "key2": Json::string("b {{vbr}}"),
  })
  assert_eq(@property.find_substitutions(value), ["var", "vbr"])
}

///|
test "Property findSubstitutions is recursive" {
  let value = Json::object({
    "obj": Json::object({ "key1": Json::string("{{var1}}") }),
    "arr": Json::array([Json::string("{{var2}}")]),
  })
  assert_eq(@property.find_substitutions(value), ["var1", "var2"])
}

///|
test "Property findSubstitutions removes duplicates" {
  assert_eq(
    @property.find_substitutions(
      Json::string("{{foo}} {{bar}} | {{foo}} {{bar}}"),
    ),
    ["foo", "bar"],
  )
}

///|
test "Property findSubstitutions handles shared containers once" {
  let shared = Json::array([Json::string("{{var2}}")])
  let value = Json::object({
    "first": shared,
    "second": shared,
    "obj": Json::object({ "key1": Json::string("{{var1}}") }),
  })
  assert_eq(@property.find_substitutions(value), ["var2", "var1"])
}

///|
test "V5 findSubstitutions handles cyclic container without looping" {
  let members : Map[String, Json] = Map([])
  members.set("x", Json::string("{{a}}"))
  let cyclic = Json::object(members)
  members.set("self", cyclic)
  assert_eq(@property.find_substitutions(cyclic), ["a"])
}

///|
test "Property instance findSubstitutions covers the whole JSON" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "description": Json::string("This is a {{variable}} in description!"),
      }),
    ),
  )
  assert_eq(property.find_substitutions(), ["variable"])
}

///|
test "Property replaceSubstitutions resolves poly chained variables 19 times" {
  let text = poly_chained(21)
  let sources : Array[&@property.VariableSource] = [numbered_variables(21)]
  let result = @property.replace_substitutions(text, sources)
  assert_eq(result, "{{20{{19}}}}")
}

///|
test "Property replaceSubstitutions resolves multiple poly chained variables" {
  let text = poly_chained(20) +
    "{{ - " +
    poly_chained(19) +
    "}}" +
    "{{hello{{world}}}} {{random}}"
  let entries : Array[@property.VariableEntry] = []
  for index in 0..<20 {
    entries.push(
      @property.VariableEntry::new(index.to_string(), Json::string("")),
    )
  }
  entries.push(@property.VariableEntry::new("world", Json::string("World")))
  entries.push(
    @property.VariableEntry::new("helloWorld", Json::string("Hello World")),
  )
  let variables = @property.VariableSnapshot::new(entries)
  let sources : Array[&@property.VariableSource] = [variables]
  assert_eq(
    @property.replace_substitutions(text, sources),
    "{{19}}{{ - }}Hello World {{random}}",
  )
}

///|
test "Property replaceSubstitutions resolves all unique variables" {
  let builder = StringBuilder(capacity=64)
  for index in 0..<20 {
    builder.write_string("{{" + index.to_string() + "}}")
  }
  builder.write_string("{{xyz{{1{{0}}}}}}")
  let text = builder.to_string()
  let variables = numbered_variables(20)
  let sources : Array[&@property.VariableSource] = [variables]
  assert_eq(@property.replace_substitutions(text, sources), "{{xyz}}")
}

///|
test "Property replaceSubstitutionsIn does not mutate the original object" {
  let original = Json::object({ "foo": Json::string("{{var}}") })
  let variables = @property.VariableSnapshot::from_pairs([
    ("var", Json::string("bar")),
  ])
  let sources : Array[&@property.VariableSource] = [variables]
  let resolved = @property.replace_substitutions_in(original, sources)
  assert_eq(
    @property.json_object_get(resolved, "foo"),
    Some(Json::string("bar")),
  )
  assert_eq(
    @property.json_object_get(original, "foo"),
    Some(Json::string("{{var}}")),
  )
}

///|
test "Property toObjectResolved consumes array variable definitions" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "variable": Json::array([
          Json::object({
            "key": Json::string("token"),
            "value": Json::string("from-definition"),
          }),
        ]),
        "url": Json::string("{{token}}"),
      }),
    ),
  )
  let resolved = property.to_object_resolved()
  assert_eq(
    property.variables().unwrap().variable_lookup("token"),
    Some(Json::string("from-definition")),
  )
  assert_eq(object_text(resolved, "url"), "from-definition")
  assert_false(@property.json_object_has(resolved, "variable"))
}

///|
test "Property toObjectResolved excludes serialized variable definitions" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "variable": Json::array([
          Json::object({
            "key": Json::string("token"),
            "value": Json::string("resolved"),
          }),
        ]),
        "url": Json::string("{{token}}"),
      }),
    ),
  )
  property.set_variables(snapshot_of([("token", "resolved")]))
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "url"), "resolved")
  assert_false(@property.json_object_has(resolved, "variable"))
}

///|
test "Property toObjectResolved ignores a null variable-definition field" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "variable": Json::null(),
        "url": Json::string("{{token}}"),
      }),
    ),
  )
  property.set_variables(snapshot_of([("token", "resolved")]))
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "url"), "resolved")
  assert_eq(@property.json_object_get(resolved, "variable"), Some(Json::null()))
}

///|
test "Property variable resolution respects source order" {
  let sources : Array[&@property.VariableSource] = [
    @property.VariableSnapshot::from_pairs([("host", Json::string("local"))]),
    @property.VariableSnapshot::from_pairs([("host", Json::string("global"))]),
  ]
  assert_eq(@property.replace_substitutions("{{host}}", sources), "local")
  let unresolved = Json::object({
    "method": Json::string("POST"),
    "url": Json::string("{{host}}:{{port}}/{{path}}"),
    "header": Json::array([
      Json::object({
        "key": Json::string("{{headerName}}"),
        "value": Json::string("application/json"),
      }),
    ]),
    "body": Json::object({
      "mode": Json::string("urlencoded"),
      "urlencoded": Json::array([
        Json::object({
          "key": Json::string("{{greeting}}"),
          "value": Json::string("{{greeting_value}}"),
        }),
      ]),
    }),
  })
  let source1 = @property.VariableSnapshot::from_pairs([
    ("greeting", Json::string("yo")),
    ("greeting_value", Json::string("omg")),
  ])
  let source2 = @property.VariableSnapshot::from_pairs([
    ("host", Json::string("postman-echo.com")),
    ("port", Json::string("80")),
    ("path", Json::string("post")),
  ])
  let source3 = @property.VariableSnapshot::from_pairs([
    ("path", Json::string("get")),
    ("headerName", Json::string("Content-Type")),
  ])
  let sources : Array[&@property.VariableSource] = [source1, source2, source3]
  let resolved = @property.replace_substitutions_in(unresolved, sources)
  assert_eq(object_text(resolved, "url"), "postman-echo.com:80/post")
  match @property.json_object_get(resolved, "header") {
    Some(Json::Array(items)) =>
      assert_eq(
        @property.json_object_get(items[0], "key"),
        Some(Json::string("Content-Type")),
      )
    _ => abort("expected a header array")
  }
}

///|
test "Property variable resolution handles deeply nested structures" {
  let unresolved = Json::object({
    "one": Json::string("{{alpha}}-{{beta}}-{{gamma}}"),
    "two": Json::object({
      "a": Json::string("{{alpha}}"),
      "b": Json::string("{{beta}}"),
      "c": Json::string("{{gamma}}"),
    }),
    "three": Json::array([
      Json::string("{{alpha}}"),
      Json::string("{{beta}}"),
      Json::string("{{gamma}}"),
    ]),
    "seven": Json::object({
      "a": Json::string("{{alpha}}"),
      "b": Json::array([
        Json::string("{{alpha}}"),
        Json::string("{{beta}}"),
        Json::string("{{gamma}}"),
      ]),
      "c": Json::object({
        "a": Json::string("{{delta}}"),
        "b": Json::string("{{epsilon}}"),
        "c": Json::string("{{theta}}"),
      }),
    }),
  })
  let variables = @property.VariableSnapshot::from_pairs([
    ("alpha", Json::string("arbitrary")),
    ("beta", Json::string("complex")),
    ("gamma", Json::string("large")),
    ("delta", Json::string("nested")),
    ("epsilon", Json::string("JSON")),
    ("theta", Json::string("property")),
  ])
  let sources : Array[&@property.VariableSource] = [variables]
  let resolved = @property.replace_substitutions_in(unresolved, sources)
  assert_eq(object_text(resolved, "one"), "arbitrary-complex-large")
  match @property.json_object_get(resolved, "seven") {
    Some(seven) => assert_eq(object_text(seven, "a"), "arbitrary")
    _ => abort("expected seven")
  }
}

///|
test "Property preserves unknown definition fields without duplicating reserved ones" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "url": Json::string("{{token}}"),
        "custom": Json::string("kept"),
        "id": Json::string("root-id"),
        "info": Json::object({
          "id": Json::string("info-id"),
          "name": Json::string("info-name"),
          "_postman_id": Json::string("meta-id"),
        }),
        "_root_meta": Json::string("ignored"),
      }),
    ),
  )
  assert_eq(property.id(), Some("info-id"))
  assert_eq(property.name(), Some("info-name"))
  assert_eq(property.meta().contains("root_meta"), false)
  let json = property.to_json()
  assert_eq(
    @property.json_object_get(json, "url"),
    Some(Json::string("{{token}}")),
  )
  assert_eq(
    @property.json_object_get(json, "custom"),
    Some(Json::string("kept")),
  )
  assert_eq(
    @property.json_object_get(json, "id"),
    Some(Json::string("info-id")),
  )
  assert_eq(
    @property.json_object_get(json, "name"),
    Some(Json::string("info-name")),
  )
  assert_false(@property.json_object_has(json, "info"))
  assert_false(@property.json_object_has(json, "_root_meta"))
  match @property.json_object_get(json, "_") {
    Some(Json::Object(meta)) =>
      assert_eq(meta.get("postman_id"), Some(Json::string("meta-id")))
    _ => abort("expected underscore meta")
  }
}

///|
test "Property adapts array variable definitions into a variable source" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "variable": Json::array([
          Json::object({
            "key": Json::string("token"),
            "value": Json::string("first"),
          }),
          Json::object({
            "key": Json::string("token"),
            "value": Json::string("second"),
          }),
          Json::object({
            "key": Json::string("token"),
            "value": Json::string("disabled-last"),
            "disabled": Json::boolean(true),
          }),
          Json::object({
            "key": Json::string("other"),
            "value": Json::string("x"),
          }),
          Json::object({ "value": Json::string("missing-key") }),
          Json::string("not an object"),
          Json::null(),
        ]),
        "url": Json::string("{{token}}-{{other}}"),
      }),
    ),
  )
  let variables = property.variables().unwrap()
  assert_eq(variables.variable_lookup("token"), Some(Json::string("second")))
  assert_eq(variables.variable_lookup("other"), Some(Json::string("x")))
  assert_eq(variables.variable_lookup("missing-key"), None)
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "url"), "second-x")
  assert_false(@property.json_object_has(resolved, "variable"))
  assert_true(@property.json_object_has(property.to_json(), "variable"))
}

///|
test "Property with an empty variable array yields an empty variable source" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "variable": Json::array([]),
        "url": Json::string("{{token}}"),
      }),
    ),
  )
  assert_true(property.variables() is Some(_))
  assert_eq(property.variables().unwrap().variable_lookup("token"), None)
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "url"), "{{token}}")
  assert_false(@property.json_object_has(resolved, "variable"))
}

///|
test "Property toObjectResolved orders primary, ancestors, then overrides" {
  let override_first = snapshot_of([("host", "override-first")])
  let override_second = snapshot_of([("host", "override-second")])
  let property = @property.Property::empty()
  let _ = property.set_field("url", Json::string("{{host}}"))
  property.set_variables(snapshot_of([("host", "primary")]))
  let parent = TestOwner::new("parent").with_variables(
    snapshot_of([("host", "ancestor")]),
  )
  property.set_parent(parent)
  let resolved = property.to_object_resolved(overrides=[
    override_first, override_second,
  ])
  assert_eq(object_text(resolved, "url"), "primary")

  let child = @property.Property::empty()
  let _ = child.set_field("url", Json::string("{{host}}"))
  let owner = TestOwner::new("owner").with_variables(
    snapshot_of([("host", "ancestor")]),
  )
  child.set_parent(owner)
  let ancestor_resolved = child.to_object_resolved(overrides=[
    override_first, override_second,
  ])
  assert_eq(object_text(ancestor_resolved, "url"), "ancestor")

  let bare = @property.Property::empty()
  let _ = bare.set_field("url", Json::string("{{host}}"))
  let override_resolved = bare.to_object_resolved(scope=owner, overrides=[
    override_first, override_second,
  ])
  assert_eq(object_text(override_resolved, "url"), "ancestor")
  let override_only = bare.to_object_resolved(
    overrides=[override_first, override_second],
    ignore_own_variables=true,
  )
  assert_eq(object_text(override_only, "url"), "override-first")
}

///|
test "Property toObjectResolved keeps the property unchanged when dropping a variable array" {
  let property = @property.Property::empty()
  let _ = property.set_field("url", Json::string("{{token}}"))
  let _ = property.set_field(
    "variable",
    Json::array([
      Json::object({
        "key": Json::string("token"),
        "value": Json::string("resolved"),
      }),
    ]),
  )
  property.set_variables(snapshot_of([("token", "resolved")]))
  let resolved = property.to_object_resolved()
  assert_eq(object_text(resolved, "url"), "resolved")
  assert_false(@property.json_object_has(resolved, "variable"))
  assert_true(@property.json_object_has(property.to_json(), "variable"))
}

///|
test "IdSource random produces version four identifiers and keeps deterministic seeds" {
  let source = @property.IdSource::random()
  let first = source.next()
  let second = source.next()
  assert_eq(first.length(), 36)
  assert_eq(first[14:15].to_owned(), "4")
  assert_true(["8", "9", "a", "b"].contains(first[19:20].to_owned()))
  assert_true(first != second)
  let seeded = @property.IdSource::from_seed(9)
  let seeded_first = seeded.next()
  let seeded_second = seeded.next()
  assert_eq(seeded_first, "00000000-0000-4000-8000-00000000000a")
  assert_eq(seeded_second, "00000000-0000-4000-8000-00000000000b")
}

///|
test "empty id and empty meta id fall back to generation" {
  let source = @property.IdSource::from_seed(20)
  let property = @property.Property::new_with_options(
    Some(
      Json::object({
        "id": Json::string(""),
        "_postman_id": Json::string(""),
        "name": Json::string("empty ids"),
      }),
    ),
    true,
    Some(source),
  ) catch {
    _ => abort("expected empty ids to fall back")
  }
  assert_eq(property.id(), Some("00000000-0000-4000-8000-000000000015"))
}

///|
test "Property resolves info, root id, metadata and explicit underscore containers in order" {
  let info_property = @property.Property::new(
    Some(
      Json::object({
        "id": Json::string("root-id"),
        "name": Json::string("root-name"),
        "info": Json::object({
          "name": Json::string("info-name"),
          "_": Json::object({ "postman_id": Json::string("info-meta-id") }),
        }),
      }),
    ),
  )
  assert_eq(info_property.id(), Some("info-meta-id"))
  assert_eq(info_property.name(), Some("info-name"))
  assert_eq(
    info_property.meta().get("postman_id"),
    Some(Json::string("info-meta-id")),
  )
  let root_meta = @property.Property::new(
    Some(
      Json::object({
        "_": Json::object({
          "postman_id": Json::string("root-meta-id"),
          "private": Json::string("kept"),
        }),
      }),
    ),
  )
  assert_eq(root_meta.id(), Some("root-meta-id"))
  assert_eq(root_meta.meta().get("private"), Some(Json::string("kept")))
  let root_only = @property.Property::new(
    Some(
      Json::object({
        "id": Json::string("root-id"),
        "name": Json::string("root-name"),
        "_postman_id": Json::string("top-meta-id"),
      }),
    ),
  )
  assert_eq(root_only.id(), Some("root-id"))
  assert_eq(root_only.name(), Some("root-name"))
  assert_eq(
    root_only.meta().get("postman_id"),
    Some(Json::string("top-meta-id")),
  )
}

///|
test "Property name and id can be removed without regeneration or resurrection" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "id": Json::string("keep-id"),
        "name": Json::string("keep-name"),
        "x-extension": Json::string("kept"),
      }),
    ),
  )
  property.set_name(None)
  property.set_id(None)
  let json = property.to_json()
  assert_false(@property.json_object_has(json, "name"))
  assert_false(@property.json_object_has(json, "id"))
  assert_eq(
    @property.json_object_get(json, "x-extension"),
    Some(Json::string("kept")),
  )
  assert_eq(property.to_json(), json)
  property.set_name(Some("renamed"))
  property.set_id(Some("new-id"))
  let renamed = property.to_json()
  assert_eq(
    @property.json_object_get(renamed, "name"),
    Some(Json::string("renamed")),
  )
  assert_eq(
    @property.json_object_get(renamed, "id"),
    Some(Json::string("new-id")),
  )
}

///|
test "Property describe_json updates objects, empty content, non-string content and extensions" {
  let property = @property.Property::new(
    Some(Json::object({ "description": Json::string("initial") })),
  )
  property.describe_json(
    Json::object({
      "content": Json::string("updated"),
      "type": Json::string("text/html"),
      "x-extra": Json::number(1),
    }),
  )
  assert_eq(property.description_content(), Some("updated"))
  assert_eq(property.description_type(), Some("text/html"))
  match property.description_json() {
    Some(Json::Object(fields)) => {
      assert_eq(fields.get("content"), Some(Json::string("updated")))
      assert_eq(fields.get("type"), Some(Json::string("text/html")))
      assert_eq(fields.get("x-extra"), Some(Json::number(1)))
    }
    _ => abort("expected description object")
  }
  property.describe("plain-text")
  assert_eq(property.description_content(), Some("plain-text"))
  assert_eq(property.description_type(), Some("text/plain"))
  match property.to_json() {
    Json::Object(fields) =>
      match fields.get("description") {
        Some(Json::Object(description)) => {
          assert_eq(
            description.get("content"),
            Some(Json::string("plain-text")),
          )
          assert_eq(description.get("type"), Some(Json::string("text/plain")))
        }
        _ => abort("expected outer description object")
      }
    _ => abort("expected property object")
  }
  let empty = @property.Property::new(
    Some(
      Json::object({
        "description": Json::object({
          "content": Json::string(""),
          "type": Json::string(""),
        }),
      }),
    ),
  )
  assert_eq(empty.description_content(), Some(""))
  assert_eq(empty.description_type(), Some("text/plain"))
  let non_string = @property.Property::new(
    Some(
      Json::object({
        "description": Json::object({
          "content": Json::number(42),
          "type": Json::string("text/plain"),
        }),
      }),
    ),
  )
  assert_eq(non_string.description_content(), None)
  assert_eq(non_string.description_content_json(), Some(Json::number(42)))
  property.describe_json(Json::object({ "content": Json::null() }))
  assert_eq(property.description_content(), None)
  assert_eq(property.description_content_json(), Some(Json::null()))
  assert_eq(property.description_type(), Some("text/plain"))
}

///|
test "dynamic faker all 118 keys resolve with domain checks" {
  let keys = @property.DynamicVariables::keys()
  assert_eq(keys.length(), 118)
  for index, key in keys {
    for other in 0..<index {
      assert_true(keys[other] != key, msg="duplicate key " + key)
    }
  }
  let dynamic = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.37 },
    fn() { "00000000-0000-4000-8000-000000000001" },
  )
  for key in keys {
    match dynamic.lookup(key) {
      Some(value) => assert_true(value.length() > 0, msg="empty value " + key)
      None => abort("missing dynamic key " + key)
    }
  }
  assert_true(dynamic.lookup("$notADynamicKey") is None)
  let phone = dynamic.lookup("$randomPhoneNumber").unwrap()
  let phone_parts = phone.split("-").to_array()
  assert_eq(phone_parts.length(), 3)
  assert_eq(phone_parts[0].to_owned().length(), 3)
  assert_eq(phone_parts[1].to_owned().length(), 3)
  assert_eq(phone_parts[2].to_owned().length(), 4)
  let ext = dynamic.lookup("$randomPhoneNumberExt").unwrap()
  let ext_parts = ext.split("-").to_array()
  assert_eq(ext_parts.length(), 4)
  let prefix = ext_parts[0].to_owned()
  assert_true(prefix.length() >= 1 && prefix.length() <= 2)
  let words = dynamic.lookup("$randomWords").unwrap()
  let word_count = words.split(" ").to_array().length()
  assert_true(word_count >= 2 && word_count <= 5)
  let locales = @property.DynamicVariables::locales()
  assert_eq(locales.length(), 128)
  assert_true(locales.contains("fil") && locales.contains("ceb"))
  let locale = dynamic.lookup("$randomLocale").unwrap()
  assert_true(locales.contains(locale))
  assert_true(dynamic.lookup("$randomEmail").unwrap().contains("@"))
  assert_true(
    dynamic.lookup("$randomExampleEmail").unwrap().contains("example."),
  )
  assert_true(dynamic.lookup("$randomIP").unwrap().contains("."))
  assert_true(dynamic.lookup("$randomIPV6").unwrap().contains(":"))
  assert_eq(
    dynamic.lookup("$randomMACAddress").unwrap().split(":").to_array().length(),
    6,
  )
  assert_true(dynamic.lookup("$randomHexColor").unwrap().has_prefix("#"))
  assert_eq(dynamic.lookup("$randomHexColor").unwrap().length(), 7)
  assert_true(dynamic.lookup("$randomImageUrl").unwrap().has_prefix("http"))
  let data_uri = dynamic.lookup("$randomImageDataUri").unwrap()
  assert_true(data_uri.has_prefix("data:image/svg+xml"))
  assert_true(
    data_uri.contains("width%3D%22") && data_uri.contains("height%3D%22"),
  )
  assert_true(dynamic.lookup("$randomLatitude").unwrap().contains("."))
  assert_true(dynamic.lookup("$randomLongitude").unwrap().contains("."))
  assert_eq(
    dynamic.lookup("$randomBoolean"),
    Some("false"),
    msg="false must not be dropped",
  )
  let semver = dynamic.lookup("$randomSemver").unwrap()
  let semver_parts = semver.split(".").to_array()
  assert_eq(semver_parts.length(), 3)
  for part in semver_parts {
    let text = part.to_owned()
    assert_true(text.length() > 0)
    for ch in text {
      assert_true(ch >= '0' && ch <= '9')
    }
  }
  let fixed = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.5 },
    fn() { "00000000-0000-4000-8000-000000000001" },
  )
  assert_true(fixed.lookup("$randomDatePast").unwrap().contains("GMT+0000"))
  assert_true(fixed.lookup("$randomDateFuture").unwrap().contains("GMT+0000"))
  assert_true(fixed.lookup("$randomDateRecent").unwrap().contains("GMT+0000"))
  assert_true(fixed.lookup("$randomDatePast").unwrap().contains("1969"))
  assert_true(fixed.lookup("$randomDateFuture").unwrap().contains("1970"))
  let true_dynamic = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.99 },
    fn() { "00000000-0000-4000-8000-000000000001" },
  )
  assert_eq(true_dynamic.lookup("$randomBoolean"), Some("true"))
}

///|
test "dynamic faker source call counts and avatar variants" {
  let random_calls = [0]
  let uuid_calls = [0]
  let dynamic = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() {
      random_calls[0] += 1
      0.37
    },
    fn() {
      uuid_calls[0] += 1
      "00000000-0000-4000-8000-000000000001"
    },
  )
  let _ = dynamic.lookup("$randomPhoneNumber")
  assert_eq(random_calls[0], 1)
  let _ = dynamic.lookup("$randomSemver")
  assert_eq(random_calls[0], 4)
  let _ = dynamic.lookup("$randomDatePast")
  assert_eq(random_calls[0], 5)
  let _ = dynamic.lookup("$randomBoolean")
  assert_eq(random_calls[0], 6)
  let _ = dynamic.lookup("$randomUUID")
  assert_eq(random_calls[0], 6)
  assert_eq(uuid_calls[0], 1)
  let _ = dynamic.lookup("$randomImageDataUri")
  assert_eq(random_calls[0], 11)
  let _ = dynamic.lookup("$randomAvatarImage")
  assert_eq(random_calls[0], 13)
  let cloudflare = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.2 },
    fn() { "00000000-0000-4000-8000-000000000001" },
  )
  assert_true(
    cloudflare
    .lookup("$randomAvatarImage")
    .unwrap()
    .has_prefix("https://cloudflare-ipfs.com/"),
  )
  let github = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.8 },
    fn() { "00000000-0000-4000-8000-000000000001" },
  )
  assert_true(
    github
    .lookup("$randomAvatarImage")
    .unwrap()
    .has_prefix("https://avatars.githubusercontent.com/u/"),
  )
}

///|
test "V5 replacement scalar null array object and root differences" {
  let plain = @property.VariableSnapshot::from_pairs([
    ("a", Json::array([Json::number(1), Json::number(2)])),
    ("b", Json::object({ "id": Json::number(1) })),
    ("c", Json::null()),
    ("z", Json::number(0)),
    ("f", Json::boolean(false)),
    ("e", Json::string("")),
  ])
  let sources : Array[&@property.VariableSource] = [plain]
  assert_eq(
    @property.replace_substitutions(
      "{{a}}|{{b}}|{{c}}|{{z}}|{{f}}|{{e}}|{{missing}}", sources,
    ),
    "1,2|[object Object]|{{c}}|0|false||{{missing}}",
  )
  let root_string = Json::string("{{a}}")
  assert_eq(
    @property.replace_substitutions_in(root_string, sources),
    root_string,
    msg="root string unchanged by replaceSubstitutionsIn",
  )
  let root_array = @property.replace_substitutions_in(
    Json::array([
      Json::number(7),
      Json::string("{{a}}"),
      Json::object({
        "x": Json::number(7),
        "y": Json::string("{{z}}"),
        "nested": Json::array([Json::string("{{b}}")]),
      }),
    ]),
    sources,
  )
  assert_eq(
    root_array,
    Json::object({
      "0": Json::number(7),
      "1": Json::string("1,2"),
      "2": Json::object({
        "x": Json::number(7),
        "y": Json::string("0"),
        "nested": Json::array([Json::string("[object Object]")]),
      }),
    }),
    msg="root array becomes numeric-key object; nested arrays stay arrays",
  )
  let original = Json::object({
    "a": Json::string("{{a}}"),
    "nested": Json::array([Json::string("{{a}}")]),
  })
  let resolved = @property.replace_substitutions_in(original, sources)
  assert_eq(
    resolved,
    Json::object({
      "a": Json::string("1,2"),
      "nested": Json::array([Json::string("1,2")]),
    }),
  )
  assert_eq(
    @property.json_object_get(original, "a"),
    Some(Json::string("{{a}}")),
    msg="source object not mutated",
  )
  assert_eq(
    @property.json_object_get(
      @property.json_object_get(original, "nested").unwrap(),
      "0",
    ),
    None,
  )
  assert_eq(@property.replace_substitutions("{{a}}", sources), "1,2")
  assert_eq(
    @property.replace_substitutions("{{c}}", sources),
    "{{c}}",
    msg="plain snapshot null is unresolved",
  )
}

///|
test "V5 token edge cases chains cycles and find first order" {
  let variables = @property.VariableSnapshot::from_pairs([
    ("a", Json::string("A")),
    ("Case", Json::string("upper")),
    ("a/b", Json::string("slash")),
    ("a\\b", Json::string("back")),
    ("", Json::string("empty")),
    (" ", Json::string("space")),
    ("b", Json::string("B")),
    ("self", Json::string("x{{self}}")),
  ])
  let sources : Array[&@property.VariableSource] = [variables]
  let cases : Array[(String, String)] = [
    ("{{}}", "empty"),
    ("{{ }}", "space"),
    ("{{Case}}", "upper"),
    ("{{a/b}}", "slash"),
    ("{{a\\b}}", "back"),
    ("{{a}}{{a}}", "AA"),
    ("{{a{{b}}}}", "{{aB}}"),
    ("{{a", "{{a"),
    ("a}}", "a}}"),
    ("{{missing}}", "{{missing}}"),
    ("{{self}}", "xxxxxxxxxxxxxxxxxxx{{self}}"),
    ("{{a}}{{a/b}}", "Aslash"),
    ("{{Case}} {{case}}", "upper {{case}}"),
  ]
  for pair in cases {
    assert_eq(
      @property.replace_substitutions(pair.0, sources),
      pair.1,
      msg=pair.0,
    )
  }
  for count in [18, 19, 20] {
    let pairs : Array[(String, Json)] = []
    for index in 1..<=count {
      let value = if index == count {
        "done"
      } else {
        "{{v" + (index + 1).to_string() + "}}"
      }
      pairs.push(("v" + index.to_string(), Json::string(value)))
    }
    let chain = @property.VariableSnapshot::from_pairs(pairs)
    let chain_sources : Array[&@property.VariableSource] = [chain]
    assert_eq(
      @property.replace_substitutions("{{v1}}", chain_sources),
      if count >= 20 {
        "{{v20}}"
      } else {
        "done"
      },
      msg="chain " + count.to_string(),
    )
  }
  let cycle = @property.VariableSnapshot::from_pairs([
    ("a", Json::string("{{b}}")),
    ("b", Json::string("{{a}}")),
  ])
  let cycle_sources : Array[&@property.VariableSource] = [cycle]
  assert_eq(
    @property.replace_substitutions("{{a}}", cycle_sources),
    "{{b}}",
    msg="two-variable cycle stops at pass limit",
  )
  let found = @property.find_substitutions(
    Json::object({
      "a": Json::string("{{x}} {{y}}"),
      "b": Json::array([
        Json::string("{{x}}"),
        Json::string("{{z}}"),
        Json::number(3),
      ]),
      "c": Json::string("{{y}}"),
    }),
  )
  assert_eq(found, ["x", "y", "z"])
}

///|
test "V5 all 118 dynamic keys through public replace path" {
  let dynamic = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.37 },
    fn() { "00000000-0000-4000-8000-000000000001" },
  )
  for key in @property.DynamicVariables::keys() {
    let token = "{{" + key + "}}"
    let resolved = @property.replace_substitutions(token, [], dynamics=dynamic)
    assert_eq(resolved, dynamic.lookup(key).unwrap(), msg=key)
  }
  assert_eq(
    @property.replace_substitutions("{{$randomCity}}", [], dynamics=dynamic),
    dynamic.lookup("$randomCity").unwrap(),
  )
}

///|
test "dynamic faker overrides disabled unknown repeat evaluation and document regression" {
  let random_calls = [0]
  let dynamic = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() {
      random_calls[0] += 1
      0.37
    },
    fn() { "00000000-0000-4000-8000-000000000001" },
  )
  let override_sources : Array[&@property.VariableSource] = [
    @property.VariableSnapshot::from_pairs([
      ("$randomCity", Json::string("override city")),
    ]),
  ]
  assert_eq(
    @property.replace_substitutions(
      "{{$randomCity}}",
      override_sources,
      dynamics=dynamic,
    ),
    "override city",
  )
  assert_eq(random_calls[0], 0, msg="override must not call generator")
  assert_eq(
    @property.replace_substitutions("{{$randomCity}}", [], dynamics=dynamic),
    dynamic.lookup("$randomCity").unwrap(),
  )
  assert_eq(random_calls[0], 2)
  assert_eq(
    @property.replace_substitutions(
      "{{$randomCity}}/{{$randomCity}}",
      [],
      dynamics=dynamic,
    )
    .split("/")
    .to_array()
    .length(),
    2,
    msg="repeated token evaluated twice",
  )
  assert_eq(
    @property.replace_substitutions("{{$notADynamic}}", [], dynamics=dynamic),
    "{{$notADynamic}}",
    msg="unknown dynamic remains unresolved",
  )
  assert_eq(@property.find_substitutions(Json::string("{{$randomCity}}")), [
    "$randomCity",
  ])
  let words = @property.replace_substitutions(
    "{{$randomWords}}",
    [],
    dynamics=@property.DynamicVariables::with_generators(
      fn() { 0L },
      fn() { 0.0 },
      fn() { "00000000-0000-4000-8000-000000000001" },
    ),
  )
  let count = words.split(" ").to_array().length()
  assert_true(count >= 2 && count <= 5, msg="pool selection uses injected unit")
}

///|
test "default dynamic variables round timestamp and iso time" {
  let cases : Array[(Int64, String)] = [
    (1499L, "1"),
    (1500L, "2"),
    (1999L, "2"),
    (-1499L, "-1"),
    (-1500L, "-1"),
    (-1999L, "-2"),
    (4102444800000L, "4102444800"),
  ]
  for pair in cases {
    let dynamic = @property.DynamicVariables::with_generators(
      fn() { pair.0 },
      fn() { 0.5 },
      fn() { "00000000-0000-4000-8000-000000000001" },
    )
    assert_eq(dynamic.lookup("$timestamp"), Some(pair.1))
  }
  let iso_cases : Array[(Int64, String)] = [
    (0L, "1970-01-01T00:00:00.000Z"),
    (1499L, "1970-01-01T00:00:01.499Z"),
    (-1L, "1969-12-31T23:59:59.999Z"),
    (946684800000L, "2000-01-01T00:00:00.000Z"),
    (951782400000L, "2000-02-29T00:00:00.000Z"),
  ]
  for pair in iso_cases {
    let dynamic = @property.DynamicVariables::with_generators(
      fn() { pair.0 },
      fn() { 0.5 },
      fn() { "00000000-0000-4000-8000-000000000001" },
    )
    assert_eq(dynamic.lookup("$isoTimestamp"), Some(pair.1))
  }
}

///|
test "default dynamic variables floor random bounds and preserve override priority" {
  let cases : Array[(Double, String)] = [
    (0.0, "0"),
    (1.0 / 1001.0, "1"),
    (1000.0 / 1001.0, "1000"),
    (0.999999, "1000"),
  ]
  for pair in cases {
    let dynamic = @property.DynamicVariables::with_generators(
      fn() { 0L },
      fn() { pair.0 },
      fn() { "00000000-0000-4000-8000-000000000001" },
    )
    assert_eq(dynamic.lookup("$randomInt"), Some(pair.1))
  }
  let clock_calls = [0]
  let random_calls = [0]
  let uuid_calls = [0]
  let dynamic = @property.DynamicVariables::with_generators(
    fn() {
      clock_calls[0] += 1
      1499L
    },
    fn() {
      random_calls[0] += 1
      0.5
    },
    fn() {
      uuid_calls[0] += 1
      "00000000-0000-4000-8000-000000000001"
    },
  )
  let sources : Array[&@property.VariableSource] = [
    @property.VariableSnapshot::from_pairs([
      ("$timestamp", Json::string("fixed")),
    ]),
  ]
  assert_eq(
    @property.replace_substitutions(
      "{{$timestamp}} {{$guid}} {{$randomInt}}",
      sources,
      dynamics=dynamic,
    ),
    "fixed 00000000-0000-4000-8000-000000000001 500",
  )
  assert_eq(clock_calls[0], 0)
  assert_eq(uuid_calls[0], 1)
  assert_eq(random_calls[0], 1)
  let unused_calls = [0]
  let unused = @property.DynamicVariables::with_generators(
    fn() {
      unused_calls[0] += 1
      0L
    },
    fn() {
      unused_calls[0] += 1
      0.0
    },
    fn() {
      unused_calls[0] += 1
      "00000000-0000-4000-8000-000000000001"
    },
  )
  assert_eq(
    @property.find_substitutions(Json::string("{{$guid}} {{$timestamp}}")),
    ["$guid", "$timestamp"],
  )
  let override_sources : Array[&@property.VariableSource] = [
    @property.VariableSnapshot::from_pairs([("$guid", Json::string("override"))]),
  ]
  assert_eq(
    @property.replace_substitutions(
      "{{$guid}}",
      override_sources,
      dynamics=unused,
    ),
    "override",
  )
  assert_eq(unused_calls[0], 0)
  let repeated = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.0 },
    fn() {
      unused_calls[0] += 1
      "00000000-0000-4000-8000-000000000001"
    },
  )
  assert_eq(
    @property.replace_substitutions(
      "{{$guid}}/{{$guid}}",
      [],
      dynamics=repeated,
    ),
    "00000000-0000-4000-8000-000000000001/00000000-0000-4000-8000-000000000001",
  )
  assert_eq(unused_calls[0], 2)
}

///|
test "V2 finite generator ranges cover every alphanumeric and directory entry" {
  let alphabet = "0123456789abcdefghijklmnopqrstuvwxyz"
  for i in 0..<36 {
    let source = @property.DynamicVariables::with_generators(
      fn() { 0L },
      fn() { (i.to_double() + 0.5) / 36.0 },
      fn() { "unused" },
    )
    assert_eq(
      source.lookup("$randomAlphaNumeric"),
      Some(alphabet[i:i + 1].to_owned()),
    )
  }
  let first = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.0 },
    fn() { "unused" },
  )
  let last = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.9999999999999999 },
    fn() { "unused" },
  )
  assert_eq(first.lookup("$randomDirectoryPath"), Some("/Applications"))
  assert_eq(last.lookup("$randomDirectoryPath"), Some("/var/yp"))
  assert_eq(first.lookup("$randomPhoneNumber"), Some("200-200-0000"))
  assert_eq(last.lookup("$randomPhoneNumber"), Some("999-999-9999"))
  assert_eq(first.lookup("$randomPhoneNumberExt"), Some("1-200-200-0000"))
  assert_eq(last.lookup("$randomPhoneNumberExt"), Some("99-999-999-9999"))
  assert_eq(first.lookup("$randomIP"), Some("0.0.0.0"))
  assert_eq(last.lookup("$randomIP"), Some("255.255.255.255"))
  assert_eq(
    first.lookup("$randomIPV6"),
    Some("0000:0000:0000:0000:0000:0000:0000:0000"),
  )
  assert_eq(
    last.lookup("$randomIPV6"),
    Some("ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"),
  )
  assert_eq(first.lookup("$randomMACAddress"), Some("00:00:00:00:00:00"))
  assert_eq(last.lookup("$randomMACAddress"), Some("ff:ff:ff:ff:ff:ff"))
  assert_eq(first.lookup("$randomHexColor"), Some("#000000"))
  assert_eq(last.lookup("$randomHexColor"), Some("#808080"))
  assert_eq(first.lookup("$randomLatitude"), Some("-90.0000"))
  assert_eq(last.lookup("$randomLatitude"), Some("90.0000"))
  assert_eq(first.lookup("$randomLongitude"), Some("-180.0000"))
  assert_eq(last.lookup("$randomLongitude"), Some("180.0000"))
}

///|
test "V2 generated network addresses and phone numbers are not limited to sample pools" {
  for
    key in [
      "$randomPhoneNumber", "$randomPhoneNumberExt", "$randomIP", "$randomIPV6",
      "$randomMACAddress", "$randomHexColor", "$randomLatitude", "$randomLongitude",
    ] {
    let values : Array[String] = []
    let state = [1234567L]
    let source = @property.DynamicVariables::with_generators(
      fn() { 0L },
      fn() {
        state[0] = state[0] * 48271L % 2147483647L
        state[0].to_double() / 2147483647.0
      },
      fn() { "unused" },
    )
    for _ in 0..<64 {
      let value = source.lookup(key).unwrap()
      if !values.contains(value) {
        values.push(value)
      }
    }
    assert_eq(values.length(), 64, msg=key)
  }
}

///|
test "V2 pinned Faker name city email and domain full locale endpoints" {
  let low = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.0 },
    fn() { "unused" },
  )
  let high = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.9999999999999999 },
    fn() { "unused" },
  )
  assert_eq(low.lookup("$randomFirstName"), Some("Aaliyah"))
  assert_eq(high.lookup("$randomFirstName"), Some("Zula"))
  assert_eq(low.lookup("$randomLastName"), Some("Abbott"))
  assert_eq(high.lookup("$randomLastName"), Some("Zulauf"))
  assert_eq(low.lookup("$randomFullName"), Some("Mr. James Abbott"))
  assert_eq(high.lookup("$randomFullName"), Some("Kristie Zulauf"))
  assert_eq(low.lookup("$randomCity"), Some("North Aaliyahtown"))
  assert_eq(high.lookup("$randomCity"), Some("Yuma"))
  assert_eq(low.lookup("$randomStreetName"), Some("Abbott Alley"))
  assert_eq(high.lookup("$randomStreetName"), Some("Zula Wells"))
  assert_eq(low.lookup("$randomCountry"), Some("Afghanistan"))
  assert_eq(high.lookup("$randomCountry"), Some("Zimbabwe"))
  assert_eq(low.lookup("$randomCountryCode"), Some("AD"))
  assert_eq(high.lookup("$randomCountryCode"), Some("ZW"))
  assert_eq(low.lookup("$randomEmail"), Some("Aaliyah0@gmail.com"))
  assert_eq(high.lookup("$randomEmail"), Some("Zula_Zulauf99@hotmail.com"))
  assert_eq(low.lookup("$randomExampleEmail"), Some("Aaliyah0@example.org"))
  assert_eq(
    high.lookup("$randomExampleEmail"),
    Some("Zula_Zulauf99@example.net"),
  )
  assert_eq(low.lookup("$randomUrl"), Some("http://aaliyah.com"))
  assert_eq(high.lookup("$randomUrl"), Some("https://zula.org"))
  assert_eq(low.lookup("$randomJobTitle"), Some("Lead Solutions Supervisor"))
  assert_eq(
    high.lookup("$randomJobTitle"),
    Some("Principal Metrics Strategist"),
  )
}

///|
test "V2 all pinned English name and country entries are reachable and city email are not sampled" {
  for
    (key, count) in [
      ("$randomFirstName", 3007),
      ("$randomLastName", 473),
      ("$randomCountry", 244),
      ("$randomCountryCode", 249),
    ] {
    let values : Map[String, Bool] = Map([])
    for i in 0..<count {
      let source = @property.DynamicVariables::with_generators(
        fn() { 0L },
        fn() { (i.to_double() + 0.5) / count.to_double() },
        fn() { "unused" },
      )
      values.set(source.lookup(key).unwrap(), true)
    }
    assert_eq(values.length(), count, msg=key)
  }
  for
    key in [
      "$randomCity", "$randomEmail", "$randomExampleEmail", "$randomUserName",
    ] {
    let state = [1234567L]
    let source = @property.DynamicVariables::with_generators(
      fn() { 0L },
      fn() {
        state[0] = state[0] * 48271L % 2147483647L
        state[0].to_double() / 2147483647.0
      },
      fn() { "unused" },
    )
    let values : Map[String, Bool] = Map([])
    for _ in 0..<64 {
      values.set(source.lookup(key).unwrap(), true)
    }
    assert_true(values.length() >= 60, msg=key)
  }
}

///|
test "V1 host randomInt progresses even within the same clock tick" {
  let dynamic = @property.DynamicVariables::host()
  let values : Map[String, Bool] = Map([])
  for _ in 0..<128 {
    values.set(dynamic.lookup("$randomInt").unwrap(), true)
  }
  assert_true(
    values.length() >= 64,
    msg="host random source must not collapse to one value per millisecond",
  )
}

///|
test "V2 pinned finite Faker domains cover every locale index" {
  for
    (key, count, unique, first, last) in [
      ("$randomAbbreviation", 29, 29, "TCP", "JBOD"),
      ("$randomAdjective", 18, 18, "auxiliary", "mobile"),
      ("$randomNoun", 24, 24, "driver", "matrix"),
      ("$randomVerb", 18, 18, "back up", "parse"),
      ("$randomIngverb", 16, 16, "backing up", "parsing"),
      ("$randomColor", 31, 31, "red", "silver"),
      ("$randomDepartment", 22, 22, "Books", "Industrial"),
      ("$randomProductAdjective", 17, 17, "Small", "Tasty"),
      ("$randomProductMaterial", 11, 11, "Steel", "Frozen"),
      ("$randomProduct", 24, 24, "Chair", "Chips"),
      ("$randomCompanySuffix", 4, 4, "Inc", "Group"),
      ("$randomCatchPhraseAdjective", 100, 100, "Adaptive", "Vision-oriented"),
      ("$randomCatchPhraseDescriptor", 101, 101, "24 hour", "zero tolerance"),
      ("$randomCatchPhraseNoun", 104, 104, "ability", "workforce"),
      ("$randomBsAdjective", 65, 65, "clicks-and-mortar", "rich"),
      ("$randomBsBuzz", 60, 60, "implement", "recontextualize"),
      ("$randomBsNoun", 45, 45, "synergies", "blockchains"),
      ("$randomDatabaseColumn", 14, 14, "id", "updatedAt"),
      ("$randomDatabaseType", 24, 24, "int", "point"),
      ("$randomDatabaseCollation", 7, 7, "utf8_unicode_ci", "cp1250_general_ci"),
      ("$randomDatabaseEngine", 6, 6, "InnoDB", "ARCHIVE"),
      ("$randomMonth", 12, 12, "January", "December"),
      ("$randomWeekday", 7, 7, "Sunday", "Saturday"),
      ("$randomTransactionType", 4, 4, "deposit", "invoice"),
      ("$randomLoremWord", 249, 182, "alias", "repellat"),
      ("$randomCurrencyCode", 170, 170, "AED", "ZWL"),
      ("$randomCurrencyName", 170, 170, "UAE Dirham", "Zimbabwe Dollar"),
      ("$randomCurrencySymbol", 108, 62, "؋", "N$"),
      (
        "$randomBankAccountName", 8, 8, "Checking Account", "Personal Loan Account",
      ),
    ] {
    let values : Map[String, Bool] = Map([])
    for i in 0..<count {
      let source = @property.DynamicVariables::with_generators(
        fn() { 0L },
        fn() { (i.to_double() + 0.5) / count.to_double() },
        fn() { "unused" },
      )
      let value = source.lookup(key).unwrap()
      if i == 0 {
        assert_eq(value, first, msg=key)
      }
      if i == count - 1 {
        assert_eq(value, last, msg=key)
      }
      values.set(value, true)
    }
    assert_eq(values.length(), unique, msg=key)
  }
}

///|
test "V2 company commerce and financial compositions are generated" {
  let first = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.0 },
    fn() { "unused" },
  )
  let last = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.9999999999999999 },
    fn() { "unused" },
  )
  assert_eq(first.lookup("$randomProductName"), Some("Small Steel Chair"))
  assert_eq(last.lookup("$randomProductName"), Some("Tasty Frozen Chips"))
  assert_eq(first.lookup("$randomCompanyName"), Some("Abbott Inc"))
  assert_eq(
    last.lookup("$randomCompanyName"),
    Some("Zulauf, Zulauf and Zulauf"),
  )
  assert_eq(first.lookup("$randomBankAccount"), Some("00000000"))
  assert_eq(last.lookup("$randomBankAccount"), Some("99999999"))
  assert_eq(first.lookup("$randomCreditCardMask"), Some("0000"))
  assert_eq(last.lookup("$randomCreditCardMask"), Some("9999"))
  assert_eq(first.lookup("$randomPrice"), Some("0.00"))
  assert_eq(last.lookup("$randomPrice"), Some("1000.00"))
  assert_eq(
    first.lookup("$randomCatchPhrase"),
    Some("Adaptive 24 hour ability"),
  )
  assert_eq(
    last.lookup("$randomCatchPhrase"),
    Some("Vision-oriented zero tolerance workforce"),
  )
  assert_eq(
    first.lookup("$randomBs"),
    Some("implement clicks-and-mortar synergies"),
  )
  assert_eq(last.lookup("$randomBs"), Some("recontextualize rich blockchains"))
}

///|
test "V2 upstream composite generator endpoint comparisons" {
  let low = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.0 },
    fn() { "unused" },
  )
  assert_eq(
    low.lookup("$randomLoremWords"),
    Some("alias alias alias"),
    msg="$randomLoremWords",
  )
  assert_eq(
    low.lookup("$randomLoremSentence"),
    Some("Alias alias alias."),
    msg="$randomLoremSentence",
  )
  assert_eq(
    low.lookup("$randomLoremSlug"),
    Some("alias-alias-alias"),
    msg="$randomLoremSlug",
  )
  assert_eq(
    low.lookup("$randomLoremSentences"),
    Some("Alias alias alias. Alias alias alias."),
    msg="$randomLoremSentences",
  )
  assert_eq(
    low.lookup("$randomLoremParagraph"),
    Some("Alias alias alias. Alias alias alias. Alias alias alias."),
    msg="$randomLoremParagraph",
  )
  assert_eq(
    low.lookup("$randomLoremParagraphs"),
    Some(
      "Alias alias alias. Alias alias alias. Alias alias alias.\n \rAlias alias alias. Alias alias alias. Alias alias alias.\n \rAlias alias alias. Alias alias alias. Alias alias alias.",
    ),
    msg="$randomLoremParagraphs",
  )
  assert_eq(
    low.lookup("$randomLoremText"),
    Some("alias"),
    msg="$randomLoremText",
  )
  assert_eq(
    low.lookup("$randomLoremLines"),
    Some("Alias alias alias."),
    msg="$randomLoremLines",
  )
  assert_eq(low.lookup("$randomWord"), Some("Books"), msg="$randomWord")
  assert_eq(
    low.lookup("$randomMimeType"),
    Some("application/1d-interleaved-parityfec"),
    msg="$randomMimeType",
  )
  assert_eq(
    low.lookup("$randomFileType"),
    Some("application"),
    msg="$randomFileType",
  )
  assert_eq(low.lookup("$randomFileExt"), Some("ez"), msg="$randomFileExt")
  assert_eq(
    low.lookup("$randomCommonFileType"),
    Some("video"),
    msg="$randomCommonFileType",
  )
  assert_eq(
    low.lookup("$randomCommonFileExt"),
    Some("pdf"),
    msg="$randomCommonFileExt",
  )
  assert_eq(
    low.lookup("$randomFileName"),
    Some("books.ez"),
    msg="$randomFileName",
  )
  assert_eq(
    low.lookup("$randomCommonFileName"),
    Some("books.pdf"),
    msg="$randomCommonFileName",
  )
  assert_eq(
    low.lookup("$randomStreetAddress"),
    Some("00000 Abbott Alley"),
    msg="$randomStreetAddress",
  )
  assert_eq(
    low.lookup("$randomPhrase"),
    Some(
      "If we back up the driver, we can get to the TCP driver through the auxiliary TCP driver!",
    ),
    msg="$randomPhrase",
  )
  assert_eq(low.lookup("$randomWords"), Some("Books Books"), msg="$randomWords")
  assert_eq(
    low.lookup("$randomFilePath"),
    Some("/Applications/books.ez"),
    msg="$randomFilePath",
  )
  let high = @property.DynamicVariables::with_generators(
    fn() { 0L },
    fn() { 0.999999 },
    fn() { "unused" },
  )
  assert_eq(
    high.lookup("$randomLoremWords"),
    Some("repellat repellat repellat"),
    msg="$randomLoremWords",
  )
  assert_eq(
    high.lookup("$randomLoremSentence"),
    Some(
      "Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.",
    ),
    msg="$randomLoremSentence",
  )
  assert_eq(
    high.lookup("$randomLoremSlug"),
    Some("repellat-repellat-repellat"),
    msg="$randomLoremSlug",
  )
  assert_eq(
    high.lookup("$randomLoremSentences"),
    Some(
      "Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.",
    ),
    msg="$randomLoremSentences",
  )
  assert_eq(
    high.lookup("$randomLoremParagraph"),
    Some(
      "Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.",
    ),
    msg="$randomLoremParagraph",
  )
  assert_eq(
    high.lookup("$randomLoremParagraphs"),
    Some(
      "Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\n \rRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\n \rRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat. Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.",
    ),
    msg="$randomLoremParagraphs",
  )
  assert_eq(
    high.lookup("$randomLoremText"),
    Some(
      "Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.",
    ),
    msg="$randomLoremText",
  )
  assert_eq(
    high.lookup("$randomLoremLines"),
    Some(
      "Repellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.\nRepellat repellat repellat repellat repellat repellat repellat repellat repellat repellat.",
    ),
    msg="$randomLoremLines",
  )
  assert_eq(high.lookup("$randomWord"), Some("Strategist"), msg="$randomWord")
  assert_eq(
    high.lookup("$randomMimeType"),
    Some("x-shader/x-vertex"),
    msg="$randomMimeType",
  )
  assert_eq(
    high.lookup("$randomFileType"),
    Some("x-shader"),
    msg="$randomFileType",
  )
  assert_eq(high.lookup("$randomFileExt"), Some("ice"), msg="$randomFileExt")
  assert_eq(
    high.lookup("$randomCommonFileType"),
    Some("application"),
    msg="$randomCommonFileType",
  )
  assert_eq(
    high.lookup("$randomCommonFileExt"),
    Some("shtml"),
    msg="$randomCommonFileExt",
  )
  assert_eq(
    high.lookup("$randomFileName"),
    Some("strategist_strategist_strategist.ice"),
    msg="$randomFileName",
  )
  assert_eq(
    high.lookup("$randomCommonFileName"),
    Some("strategist_strategist_strategist.shtml"),
    msg="$randomCommonFileName",
  )
  assert_eq(
    high.lookup("$randomStreetAddress"),
    Some("999 Zula Wells"),
    msg="$randomStreetAddress",
  )
  assert_eq(
    high.lookup("$randomPhrase"),
    Some(
      "I'll parse the mobile JBOD matrix, that should matrix the JBOD matrix!",
    ),
    msg="$randomPhrase",
  )
  assert_eq(
    high.lookup("$randomWords"),
    Some("Strategist Strategist Strategist Strategist Strategist"),
    msg="$randomWords",
  )
  assert_eq(
    high.lookup("$randomFilePath"),
    Some("/var/yp/strategist_strategist_strategist.ice"),
    msg="$randomFilePath",
  )
  assert_eq(low.lookup("$randomPassword"), Some("000000000000000"))
  assert_eq(high.lookup("$randomPassword"), Some("zzzzzzzzzzzzzzz"))
}

///|
test "V2 MIME and extension full pinned domains are reachable" {
  for
    (key, count) in [
      ("$randomMimeType", 1860),
      ("$randomFileType", 12),
      ("$randomFileExt", 1043),
    ] {
    let values : Map[String, Bool] = Map([])
    for i in 0..<count {
      let source = @property.DynamicVariables::with_generators(
        fn() { 0L },
        fn() { (i.to_double() + 0.5) / count.to_double() },
        fn() { "unused" },
      )
      values.set(source.lookup(key).unwrap(), true)
    }
    assert_eq(values.length(), count, msg=key)
  }
}

///|
test "V2 finance formats and user agents match pinned upstream deterministic sources" {
  for
    (unit, iban, bic, bitcoin, ua) in [
      (
        0.007352941176470588, "AL37010101000000000000000000", "AAAAADA1AAA", "1111111111111111111111111",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/13.0.800.0 Safari/531.0.0",
      ),
      (
        0.022058823529411766, "AD8701010100000000000000", "AAAAAIA1AAA", "1222222222222222222222222",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/13.0.802.0 Safari/531.0.0",
      ),
      (
        0.03676470588235294, "AT690101001010101010", "AAAAAOA1AAA", "1333333333333333333333333",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/13.0.803.0 Safari/531.0.0",
      ),
      (
        0.051470588235294115, "AZ62BBBB01010101010101010100", "BBBAATB1BAB", "1333333333333333333333333",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/14.0.805.0 Safari/531.0.0",
      ),
      (
        0.0661764705882353, "BH32BBBB00000000000000", "BBBAAZB1BAB", "1444444444444444444444444",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/14.0.806.0 Safari/531.0.0",
      ),
      (
        0.08088235294117647, "BE56010010101010", "CCCABEC1CAC", "1555555555555555555555555",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/15.0.808.0 Safari/531.0.0",
      ),
      (
        0.09558823529411764, "BA590101000101010100", "CCCABIC1CAC", "1666666666666666666666666",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/15.0.809.0 Safari/531.0.0",
      ),
      (
        0.11029411764705882, "BR4301010101010110101010111C1", "CCCABNC1111", "17777777777777777777777777",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/15.0.811.0 Safari/531.0.0",
      ),
      (
        0.125, "BG54DDDD02021111111111", "DDDABSD1111", "18888888888888888888888888",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/16.0.812.0 Safari/532.0.0",
      ),
      (
        0.13970588235294118, "CR2702102020202020211", "DDDABWD1111", "19999999999999999999999999",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/16.0.813.0 Safari/532.0.0",
      ),
      (
        0.15441176470588236, "HR8802020210202020211", "EEEACCE1111", "19999999999999999999999999",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/17.0.815.0 Safari/532.0.0",
      ),
      (
        0.16911764705882354, "CY02020202111111111111111111", "EEEACGE1111", "1aaaaaaaaaaaaaaaaaaaaaaaaa",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/17.0.816.0 Safari/532.0.0",
      ),
      (
        0.18382352941176472, "CZ5002020202110202020211", "EEEACLE1111", "1bbbbbbbbbbbbbbbbbbbbbbbbb",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/17.0.818.0 Safari/532.0.0",
      ),
      (
        0.19852941176470587, "DK4402110202020211", "FFFACPF1111", "1ccccccccccccccccccccccccc",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/18.0.819.0 Safari/532.0.0",
      ),
      (
        0.21323529411764705, "DO68FFFF02020202020202020222", "FFFECSF1222", "1dddddddddddddddddddddddddd",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/18.0.821.0 Safari/532.0.0",
      ),
      (
        0.22794117647058823, "TL160320303030303030322", "FFFECXF1222", "1eeeeeeeeeeeeeeeeeeeeeeeeee",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/19.0.822.0 Safari/532.0.0",
      ),
      (
        0.2426470588235294, "EE570322030303030322", "GGGEDEG1222", "1ffffffffffffffffffffffffff",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/532.0.0 (KHTML, like Gecko) Chrome/19.0.824.0 Safari/532.0.0",
      ),
      (
        0.25735294117647056, "FO7103220303030322", "GGGEDMG1222", "1ffffffffffffffffffffffffff",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.0.0 (KHTML, like Gecko) Chrome/19.0.825.0 Safari/533.0.0",
      ),
      (
        0.27205882352941174, "FI6603032203030322", "HHHEECH1222", "1gggggggggggggggggggggggggg",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.0.0 (KHTML, like Gecko) Chrome/20.0.827.0 Safari/533.0.0",
      ),
      (
        0.2867647058823529, "FR9403030303222222222222222", "HHHEERH1222", "1hhhhhhhhhhhhhhhhhhhhhhhhhh",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.0.0 (KHTML, like Gecko) Chrome/20.0.828.0 Safari/533.0.0",
      ),
      (
        0.3014705882352941, "GE88HH3333333333333333", "HHHEFIH1333", "1iiiiiiiiiiiiiiiiiiiiiiiiiii",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.0.0 (KHTML, like Gecko) Chrome/21.0.830.0 Safari/533.0.0",
      ),
      (
        0.3161764705882353, "DE20333333333333333333", "IIIEFOI1333", "1jjjjjjjjjjjjjjjjjjjjjjjjjjj",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.0.0 (KHTML, like Gecko) Chrome/21.0.831.0 Safari/533.0.0",
      ),
      (
        0.33088235294117646, "GI32IIII333333333333333", "IIIEGBI1333", "1kkkkkkkkkkkkkkkkkkkkkkkkkkk",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.0.0 (KHTML, like Gecko) Chrome/21.0.833.0 Safari/533.0.0",
      ),
      (
        0.34558823529411764, "GR5733333333333333333333333", "IIIEGGI1333", "1mmmmmmmmmmmmmmmmmmmmmmmmmmm",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.1.1 (KHTML, like Gecko) Chrome/22.0.834.0 Safari/533.1.1",
      ),
      (
        0.3602941176470588, "GL0533333333333333", "JJJEGMJ1333", "1mmmmmmmmmmmmmmmmmmmmmmmmmmm",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/533.1.1 (KHTML, like Gecko) Chrome/22.0.836.0 Safari/533.1.1",
      ),
      (
        0.375, "GT74333333333333333333333333", "JJJEGRJ1333", "1nnnnnnnnnnnnnnnnnnnnnnnnnnn",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/534.1.1 (KHTML, like Gecko) Chrome/23.0.837.0 Safari/534.1.1",
      ),
      (
        0.3897058823529412, "HU62333333333333333333333333", "KKKEGWK1333", "1ooooooooooooooooooooooooooo",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/534.1.1 (KHTML, like Gecko) Chrome/23.0.838.0 Safari/534.1.1",
      ),
      (
        0.40441176470588236, "IS494444444444444444444444", "KKKIHMK1", "1pppppppppppppppppppppppppppp",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/534.1.1 (KHTML, like Gecko) Chrome/23.0.840.0 Safari/534.1.1",
      ),
      (
        0.41911764705882354, "IE02444444444444444444", "KKKIHUK1", "1qqqqqqqqqqqqqqqqqqqqqqqqqqqq",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/534.1.1 (KHTML, like Gecko) Chrome/24.0.841.0 Safari/534.1.1",
      ),
      (
        0.4338235294117647, "IL694444444444444444444", "LLLIILL1", "1rrrrrrrrrrrrrrrrrrrrrrrrrrrr",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/534.1.1 (KHTML, like Gecko) Chrome/24.0.843.0 Safari/534.1.1",
      ),
      (
        0.4485294117647059, "IT33L4444444444444444444444", "LLLIIQL1", "1ssssssssssssssssssssssssssss",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/534.1.1 (KHTML, like Gecko) Chrome/25.0.844.0 Safari/534.1.1",
      ),
      (
        0.4632352941176471, "JO80MMMM4444444444444444444444", "MMMIJEM1", "1ssssssssssssssssssssssssssss",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 5.1; Trident/5.0)",
      ),
      (
        0.47794117647058826, "KZ514444444444444444", "MMMIKEM1", "1tttttttttttttttttttttttttttt",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 5.1; Trident/5.0)",
      ),
      (
        0.49264705882352944, "XK764444444444444444", "MMMIKMM1", "1uuuuuuuuuuuuuuuuuuuuuuuuuuuu",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 5.1; Trident/5.0)",
      ),
      (
        0.5073529411764706, "KW38NNNN5555555555555555555555", "NNNIKWN1", "3vvvvvvvvvvvvvvvvvvvvvvvvvvvvv",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.2; Trident/5.1; .NET CLR 3.5.55661.5)",
      ),
      (
        0.5220588235294118, "LV68NNNN5555555555555", "NNNILBN1", "3wwwwwwwwwwwwwwwwwwwwwwwwwwwww",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.2; Trident/5.1; .NET CLR 3.5.56985.5)",
      ),
      (
        0.5367647058823529, "LB27555555555555555555555555", "NNNILRN1", "3xxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.2; Trident/5.1; .NET CLR 3.5.58308.5)",
      ),
      (
        0.5514705882352942, "LI7655555555555555555", "OOOILVO1", "3xxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.2; Trident/5.1; .NET CLR 3.5.59632.5)",
      ),
      (
        0.5661764705882353, "LT715555555555555555", "OOOIMDO1", "3yyyyyyyyyyyyyyyyyyyyyyyyyyyyy",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.2; Trident/5.1; .NET CLR 3.5.60955.5)",
      ),
      (
        0.5808823529411765, "LU685555555555555555", "PPPIMHP1", "3zzzzzzzzzzzzzzzzzzzzzzzzzzzzz",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.2; Trident/5.1; .NET CLR 3.5.62279.5)",
      ),
      (
        0.5955882352941176, "MK53555555555555555", "PPPIMNP1", "3AAAAAAAAAAAAAAAAAAAAAAAAAAAAA",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.2; Trident/5.1; .NET CLR 3.5.63602.5)",
      ),
      (
        0.6102941176470589, "MT23PPPP66666666666666666666666", "PPPOMQP1", "3BBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.6.64926.6)",
      ),
      (
        0.625, "MR9066666666666666666666666", "QQQOMUQ1", "3CCCCCCCCCCCCCCCCCCCCCCCCCCCCCC",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.6.66250.6)",
      ),
      (
        0.6397058823529411, "MU38QQQQ6666666666666666666QQQ", "QQQOMYQ1", "3DDDDDDDDDDDDDDDDDDDDDDDDDDDDDD",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.6.67573.6)",
      ),
      (
        0.6544117647058824, "MC3866666666666666666666666", "RRRONER1", "3DDDDDDDDDDDDDDDDDDDDDDDDDDDDDD",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.6.68897.6)",
      ),
      (
        0.6691176470588235, "MD2066666666666666666666", "RRRONLR1", "3EEEEEEEEEEEEEEEEEEEEEEEEEEEEEE",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.6.70220.6)",
      ),
      (
        0.6838235294117647, "ME20666666666666666666", "RRRONTR1", "3FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.6.71544.6)",
      ),
      (
        0.6985294117647058, "NL43SSSS6666666666", "SSSOPAS1", "3GGGGGGGGGGGGGGGGGGGGGGGGGGGGGG",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.6.72867.6)",
      ),
      (
        0.7132352941176471, "NO2677777777777", "SSSOPHS1", "3HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.7.74191.7)",
      ),
      (
        0.7279411764705882, "PK20SSSS7777777777777777", "SSSOPNS1", "3JJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJ",
        "Mozilla/5.0 (Windows NT 6.2; Win64; x64; rv:13.7) Gecko/20100101 Firefox/13.7.7",
      ),
      (
        0.7426470588235294, "PS657777777777777777777777777", "TTTOPWT1", "3KKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK",
        "Mozilla/5.0 (Windows NT 6.2; Win64; x64; rv:13.7) Gecko/20100101 Firefox/13.7.7",
      ),
      (
        0.7573529411764706, "PL02777777777777777777777777", "TTTOROT1", "3KKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK",
        "Mozilla/5.0 (Windows NT 6.3; Win64; x64; rv:13.7) Gecko/20100101 Firefox/13.7.7",
      ),
      (
        0.7720588235294118, "PT94777777777777777777777", "UUUOSAU1", "3LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL",
        "Mozilla/5.0 (Windows NT 6.3; Win64; x64; rv:13.7) Gecko/20100101 Firefox/13.7.7",
      ),
      (
        0.7867647058823529, "QA40UUUU777777777777777777777", "UUUOSEU1", "3MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMM",
        "Mozilla/5.0 (Windows NT 6.3; Win64; x64; rv:13.7) Gecko/20100101 Firefox/13.7.7",
      ),
      (
        0.8014705882352942, "RO96UUUUUUUUUUUUUUUUUUUU", "UUUUSIU1", "3NNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN",
        "Mozilla/5.0 (Windows NT 6.3; Win64; x64; rv:13.8) Gecko/20100101 Firefox/13.8.8",
      ),
      (
        0.8161764705882353, "SM64V8888888888VVVVVVVVVVVV", "VVVUSMV1", "3PPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPP",
        "Mozilla/5.0 (Windows NT 6.3; Win64; x64; rv:13.8) Gecko/20100101 Firefox/13.8.8",
      ),
      (
        0.8308823529411765, "SA1288VVVVVVVVVVVVVVVVVV", "VVVUSSV1", "3QQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQ",
        "Mozilla/5.0 (Windows NT 6.3; Win64; x64; rv:14.8) Gecko/20100101 Firefox/14.8.8",
      ),
      (
        0.8455882352941176, "RS84888888888888888888", "VVVUSXV1", "3RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10.10.8; rv:14.8) Gecko/20100101 Firefox/14.8.8",
      ),
      (
        0.8602941176470589, "SK9588888888888888888888", "WWWUTCW1", "3RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10.10.8; rv:14.8) Gecko/20100101 Firefox/14.8.8",
      ),
      (
        0.875, "SI94888888888888888", "WWWUTHW1", "3SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10.10.8; rv:14.8) Gecko/20100101 Firefox/14.8.8",
      ),
      (
        0.8897058823529411, "ES0388888888888888888888", "XXXUTMX1", "3TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10.10.8; rv:14.8) Gecko/20100101 Firefox/14.8.8",
      ),
      (
        0.9044117647058824, "SE9199999999999999999999", "XXXUTTX1", "3UUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUU",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10.10.9; rv:14.9) Gecko/20100101 Firefox/14.9.9",
      ),
      (
        0.9191176470588235, "CH5099999XXXXXXXXXXXX", "XXXUUAX1", "3VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_10_9 rv:6.0; TY) AppleWebKit/538.2.2 (KHTML, like Gecko) Version/7.1.10 Safari/538.2.2",
      ),
      (
        0.9338235294117647, "TN5599999999999999999999", "YYYUUYY1", "3WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_10_9 rv:6.0; UK) AppleWebKit/538.2.2 (KHTML, like Gecko) Version/7.1.10 Safari/538.2.2",
      ),
      (
        0.9485294117647058, "TR789999999999999999999999", "YYYUVEY1", "3XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_10_9 rv:6.0; UZ) AppleWebKit/538.2.2 (KHTML, like Gecko) Version/7.1.10 Safari/538.2.2",
      ),
      (
        0.9632352941176471, "AE199999999999999999999", "ZZZUVUZ1", "3XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_10_9 rv:6.0; VI) AppleWebKit/538.2.2 (KHTML, like Gecko) Version/7.1.10 Safari/538.2.2",
      ),
      (
        0.9779411764705882, "GB10ZZZZ99999999999999", "ZZZUYTZ1", "3YYYYYYYYYYYYYYYYYYYYYYYYYYYYYYYYY",
        "Mozilla/5.0 (Macintosh; U; PPC Mac OS X 10_10_9 rv:6.0; VO) AppleWebKit/538.2.2 (KHTML, like Gecko) Version/7.1.10 Safari/538.2.2",
      ),
      (
        0.9926470588235294, "VG81ZZZZ9999999999999999", "ZZZUZRZ1", "3ZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZ",
        "Opera/14.99 (X11; Linux x86_64; U; ZH Presto/2.9.190 Version/12.00)",
      ),
      (
        0.0, "AL37010101000000000000000000", "AAAAACA1AAA", "1111111111111111111111111",
        "Mozilla/5.0 (Windows; U; Windows NT 5.0) AppleWebKit/531.0.0 (KHTML, like Gecko) Chrome/13.0.800.0 Safari/531.0.0",
      ),
      (
        0.999999, "VG81ZZZZ9999999999999999", "ZZZUZWZ1", "3ZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZ",
        "Opera/14.99 (X11; Linux x86_64; U; ZH Presto/2.9.190 Version/12.00)",
      ),
      (
        0.45, "IT33L4444444444444444444444", "LLLIIRL1", "1ssssssssssssssssssssssssssss",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/534.1.1 (KHTML, like Gecko) Chrome/25.0.845.0 Safari/534.1.1",
      ),
      (
        0.46, "JO17LLLL4444444444444444444444", "LLLIITL1", "1ssssssssssssssssssssssssssss",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 5.1; Trident/5.0)",
      ),
      (
        0.72, "NO2677777777777", "SSSOPLS1", "3HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; Trident/6.1; .NET CLR 3.7.74800.7)",
      ),
      (
        0.73, "PK20SSSS7777777777777777", "SSSOPNS1", "3JJJJJJJJJJJJJJJJJJJJJJJJJJJJJJJ",
        "Mozilla/5.0 (Windows NT 6.2; Win64; x64; rv:13.7) Gecko/20100101 Firefox/13.7.7",
      ),
      (
        0.91, "SE9199999999999999999999", "XXXUTVX1", "3UUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUU",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10.10.9; rv:15.9) Gecko/20100101 Firefox/15.9.9",
      ),
      (
        0.92, "CH5099999XXXXXXXXXXXX", "XXXUUAX1", "3VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_10_9 rv:6.0; TY) AppleWebKit/538.2.2 (KHTML, like Gecko) Version/7.1.10 Safari/538.2.2",
      ),
      (
        0.98, "GB10ZZZZ99999999999999", "ZZZUYTZ1", "3YYYYYYYYYYYYYYYYYYYYYYYYYYYYYYYYY",
        "Mozilla/5.0 (Macintosh; U; PPC Mac OS X 10_10_9 rv:6.0; YI) AppleWebKit/538.2.2 (KHTML, like Gecko) Version/7.1.10 Safari/538.2.2",
      ),
      (
        0.99, "VG81ZZZZ9999999999999999", "ZZZUZMZ1", "3ZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZ",
        "Opera/14.99 (X11; Linux x86_64; U; ZH Presto/2.9.190 Version/12.00)",
      ),
    ] {
    let source = @property.DynamicVariables::with_generators(
      fn() { 0L },
      fn() { unit },
      fn() { "unused" },
    )
    assert_eq(source.lookup("$randomBankAccountIban"), Some(iban), msg="IBAN")
    assert_eq(source.lookup("$randomBankAccountBic"), Some(bic), msg="BIC")
    assert_eq(source.lookup("$randomBitcoin"), Some(bitcoin), msg="Bitcoin")
    assert_eq(source.lookup("$randomUserAgent"), Some(ua), msg="UserAgent")
  }
}

///|
test "V2 finance and UA composition match upstream variable random draws" {
  for
    (seed, iban, bic, bitcoin, ua) in [
      (
        1L, "AL77009130015P8SH89EX9336565", "MUBACWU1", "1BzJjrpUZzaGks58br3vtzF64",
        "Mozilla/5.0 (Windows NT 5.3; Win64; x64; rv:7.1) Gecko/20100101 Firefox/7.1.9",
      ),
      (
        2L, "AL2108300541117LPU8I88Q7312F", "ZODEIQO1", "1eatCSPPZ9kpEU9fmT51Wamb8E",
        "Mozilla/5.0 (Windows NT 6.0; rv:8.9) Gecko/20100101 Firefox/8.9.9",
      ),
      (
        3L, "AL12007512264598H9858GO362HN", "IFOOGFG1", "3JdWjeJYJu61neowj7vpJ2hcuazuSY",
        "Mozilla/5.0 (Windows; U; Windows NT 6.1) AppleWebKit/537.0.2 (KHTML, like Gecko) Chrome/33.0.839.0 Safari/537.0.2",
      ),
      (
        4L, "AL34480030335XE56R6725734392", "XDIOJMI1", "1KDCYiENkPivGL91SjGngkyLEQXstuGsmB",
        "Mozilla/5.0 (Windows; U; Windows NT 6.0) AppleWebKit/533.1.0 (KHTML, like Gecko) Chrome/28.0.838.0 Safari/533.1.0",
      ),
      (
        5L, "AL96085349093QM45V5659L9094J", "DXKUBFX1", "3c4xXTPuFhoDSdbwkTntkaXXPMXym7n",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_7_3)  AppleWebKit/537.0.2 (KHTML, like Gecko) Chrome/39.0.835.0 Safari/537.0.2",
      ),
      (
        6L, "AL5068044348097597D74C72550Q", "DIRIBGS1", "1TCtsXsZc1JsL3Dd2Nt3ypZk9ZKWF",
        "Mozilla/5.0 (Windows; U; Windows NT 6.2) AppleWebKit/531.2.1 (KHTML, like Gecko) Chrome/34.0.855.0 Safari/531.2.1",
      ),
      (
        7L, "AL5520037269659795700965V609", "KNIIJEP1", "14bc5TnW39TkcwUd6gwg4HDtQJk",
        "Mozilla/5.0 (Windows; U; Windows NT 5.2) AppleWebKit/538.2.0 (KHTML, like Gecko) Chrome/21.0.811.0 Safari/538.2.0",
      ),
      (
        8L, "AL6280050197670V3123G4415787", "YEOISEG1", "1WCVvvigWBjAFDB2owi2JCoKwE7wjEV",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10.6.0; rv:15.3) Gecko/20100101 Firefox/15.3.9",
      ),
      (
        9L, "AL604007568026Y6886767618886", "YQSAALT1", "3dDPXHbVcth16FazYkxcd4QAuvHuCV2",
        "Mozilla/5.0 (Windows NT 5.0; WOW64; rv:5.5) Gecko/20100101 Firefox/5.5.2",
      ),
      (
        10L, "AL65061688097G99060J09X9C997", "GUVUCFU1", "1o76VLDZmyLhKqn3FMJWEjUUDzU8",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 5.3; Trident/5.1; .NET CLR 4.9.74548.9)",
      ),
      (
        11L, "AL1966004191969Q6EOLG5669072", "NUCIMHY1", "3n8sPwZVmNFF1QqVRpx9nq2Jah6PxUfzQp",
        "Mozilla/5.0 (Windows NT 6.3; WOW64; rv:12.8) Gecko/20100101 Firefox/12.8.7",
      ),
      (
        13L, "AL43006416125695O4418362B2QZ", "BYMUBYC1", "1wB5GmPUv85mVZFgKuy5wLdSP4t9",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 5.0; Trident/6.1; .NET CLR 4.3.44758.7)",
      ),
      (
        17L, "AL75203765876X4213P9B7425331", "GUGIBFM1853", "1sSNMSGKibYvCzWQsA8aCfPiQVNzr",
        "Mozilla/5.0 (X11; Linux i686 AppleWebKit/535.1.1 (KHTML, like Gecko) Chrome/19.0.861.0 Safari/535.1.1",
      ),
      (
        19L, "AL674379006026U601127W502533", "JQGUMML1", "13YkQgRX7gnErrjoHzT1NLgPpC9dPaxP",
        "Mozilla/5.0 (Windows NT 5.0; rv:6.8) Gecko/20100101 Firefox/6.8.8",
      ),
      (
        23L, "AL988280100461S8R77850C860U3", "QKDUUSE1", "11e6tUPgL4GuKX1aRAKjv9w9Xo",
        "Mozilla/5.0 (Windows NT 5.0; rv:13.6) Gecko/20100101 Firefox/13.6.0",
      ),
      (
        29L, "AL5840965005880398850Y9U7554", "OMQIDOW1LOC", "3mMJKfHddJ4P5CyMxHW9ixNNJif3vN3n",
        "Mozilla/5.0 (Windows; U; Windows NT 6.3) AppleWebKit/532.0.2 (KHTML, like Gecko) Chrome/26.0.878.0 Safari/532.0.2",
      ),
      (
        31L, "AL50609100403ENF89C10OG3JX52", "FYYAMOQ1", "3VJBLbLT5Do8nZpGaCuXUT4P5V",
        "Mozilla/5.0 (Windows; U; Windows NT 5.3) AppleWebKit/536.1.2 (KHTML, like Gecko) Chrome/13.0.821.0 Safari/536.1.2",
      ),
      (
        37L, "AL18090007535XLW92305Q46495E", "FPQAEEW1178", "1CefCHm4RoSPLsmoDiqWstNq47tEc",
        "Mozilla/5.0 (Windows; U; Windows NT 6.1) AppleWebKit/538.2.2 (KHTML, like Gecko) Chrome/28.0.894.0 Safari/538.2.2",
      ),
      (
        41L, "AL9266176812YU1897136222Z519", "EZLIEHT1", "3ZTgFEHDJF8ha7wEaJDQJ9YPMiCE",
        "Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 5.0; Trident/3.0; .NET CLR 2.7.22646.1)",
      ),
      (
        43L, "AL22860290080753038Q81940532", "GPOOSIN1UUN", "35EP33pAhxvZBF6UZ1SNLd7dBTrKVpguY",
        "Mozilla/5.0 (Windows; U; Windows NT 6.0) AppleWebKit/535.2.1 (KHTML, like Gecko) Chrome/16.0.886.0 Safari/535.2.1",
      ),
      (
        47L, "AL45242323082192376A45386113", "NRYIYUF1TOQ", "3D8GQJqz4cLKGYdFo88jYL3ykVfB",
        "Mozilla/5.0 (Windows NT 5.3; Win64; x64; rv:6.9) Gecko/20100101 Firefox/6.9.5",
      ),
      (
        51L, "AL39632456217018942T71120516", "KUHEIRN1", "1o1mBqmC5fTyUwUHQwoLptSJrTwMpJij",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_6_8 rv:2.0; ET) AppleWebKit/531.2.0 (KHTML, like Gecko) Version/6.1.1 Safari/531.2.0",
      ),
      (
        61L, "AL110040042045142DWZ03C81011", "OOAAGQS1661", "3k6aL8rwcZBqNDRDXgKvj8G4N",
        "Mozilla/5.0 (Windows NT 5.3; Win64; x64; rv:5.4) Gecko/20100101 Firefox/5.4.4",
      ),
      (
        71L, "AL470034273743662J2984O0Q669", "WCQUHNZ1", "37uiafwsYDALmp9onDNb7RCJ8FxK4m4Pb",
        "Mozilla/5.0 (Windows NT 5.2; Win64; x64; rv:12.7) Gecko/20100101 Firefox/12.7.1",
      ),
      (
        81L, "AL257042033190808AI4V90V9358", "UOCESIR1", "3TrxnBnKhz8Vbr8M2QRUAypszspDfcwpuJ",
        "Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.0; Trident/6.0)",
      ),
      (
        91L, "AL2370326009870A809510ZS945U", "NLJAMZN1172", "3uHivVyttWHTcoSxGkv5Mtn3eakeCd",
        "Mozilla/5.0 (Windows NT 6.2; Win64; x64; rv:13.2) Gecko/20100101 Firefox/13.2.7",
      ),
      (
        101L, "AL2770020500875308B655E96V55", "SBGEMKV1432", "3JjBNdhyxP2G1CBLVdt5rJ6nhGP5t",
        "Mozilla/5.0 (Macintosh; U; Intel Mac OS X 10_8_4 rv:6.0; FR) AppleWebKit/538.0.1 (KHTML, like Gecko) Version/4.1.7 Safari/538.0.1",
      ),
      (
        123L, "AL7290330658V3O68251967W97O8", "NZIESZG1", "3YFN4YaVb4nQtkA1udVucqWtkUSY6xJwhy",
        "Mozilla/5.0 (Windows; U; Windows NT 5.1) AppleWebKit/538.0.1 (KHTML, like Gecko) Chrome/33.0.879.0 Safari/538.0.1",
      ),
      (
        456L, "AL63238800549714101596321935", "RMZUESS1", "18f7Ssu9KwGQKJzs1U92oAqHJ2q",
        "Mozilla/5.0 (Windows; U; Windows NT 6.0) AppleWebKit/537.0.2 (KHTML, like Gecko) Chrome/39.0.881.0 Safari/537.0.2",
      ),
      (
        789L, "AD730560613771R126Y912D4", "WWBANAM1", "3nqHf5zWjRf47Vik8cB8CGyqMMQSGC1x",
        "Mozilla/5.0 (compatible; MSIE 8.0; Windows NT 6.2; Trident/7.1; .NET CLR 2.6.15646.2)",
      ),
      (
        1001L, "AD8900584069J20P464V304O", "VZSANZD1", "3BJ3Q93wjH3rhpNiC6dbeiVGdkETAMvL",
        "Mozilla/5.0 (compatible; MSIE 7.0; Windows NT 6.2; Trident/6.1; .NET CLR 4.3.69354.2)",
      ),
      (
        10001L, "TL791050584460080960373", "JWWIOMQ1", "1Eos267jeGMirKBAZRCSfN3aoV",
        "Mozilla/5.0 (Windows NT 5.0; rv:7.1) Gecko/20100101 Firefox/7.1.4",
      ),
    ] {
    let state = [seed]
    let source = @property.DynamicVariables::with_generators(
      fn() { 0L },
      fn() {
        state[0] = state[0] * 48271L % 2147483647L
        state[0].to_double() / 2147483647.0
      },
      fn() { "unused" },
    )
    assert_eq(source.lookup("$randomBankAccountIban"), Some(iban), msg="IBAN")
    assert_eq(source.lookup("$randomBankAccountBic"), Some(bic), msg="BIC")
    assert_eq(source.lookup("$randomBitcoin"), Some(bitcoin), msg="Bitcoin")
    assert_eq(source.lookup("$randomUserAgent"), Some(ua), msg="UserAgent")
  }
}
