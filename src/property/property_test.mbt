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
  assert_false(@property.json_object_has(property.to_json(), "variable"))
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
