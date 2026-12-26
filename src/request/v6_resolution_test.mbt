///|
fn v6_snapshot() -> @property.VariableSnapshot {
  @property.VariableSnapshot::from_pairs([("v", Json::string("resolved"))])
}

///|
test "V6 request current fields re-resolution overrides and removal" {
  let collection = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("C"),
        "name": Json::string("T"),
      }),
      "variable": Json::array([
        Json::object({ "key": Json::string("root"), "value": Json::string("R") }),
      ]),
      "item": Json::array([
        Json::object({
          "id": Json::string("i"),
          "name": Json::string("I"),
          "request": Json::object({
            "url": Json::string("https://h/{{a}}"),
            "header": Json::array([]),
          }),
        }),
      ]),
    }),
  )
  let item = match collection.one_deep("i") {
    Some(@request.GroupEntry::RequestItem(item)) => item
    _ => abort("item")
  }
  let request = item.ensure_request()
  request.add_header(
    Json::object({ "key": Json::string("X"), "value": Json::string("{{test}}") }),
  )
  assert_eq(request.find_substitutions(), ["a", "test"])
  let overrides : Array[&@property.VariableSource] = [
    @property.VariableSnapshot::from_pairs([
      ("a", Json::string("path")),
      ("test", Json::string("resolved")),
    ]),
  ]
  let resolved = request.to_object_resolved(overrides~)
  let url = @property.json_object_get(resolved, "url").unwrap()
  assert_eq(
    @property.json_object_get(url, "host"),
    Some(Json::array([Json::string("h")])),
  )
  assert_eq(
    @property.json_object_get(url, "path"),
    Some(Json::array([Json::string("path")])),
  )
  assert_eq(
    @property.json_object_get(resolved, "method"),
    Some(Json::string("GET")),
  )
  match @property.json_object_get(resolved, "header") {
    Some(Json::Array(headers)) => {
      let header = headers[0]
      assert_eq(
        @property.json_object_get(header, "key"),
        Some(Json::string("X")),
      )
      assert_eq(
        @property.json_object_get(header, "value"),
        Some(Json::string("resolved")),
      )
    }
    _ => abort("header")
  }
  request.upsert_header(
    Json::object({
      "key": Json::string("X"),
      "value": Json::string("{{test}}-2"),
    }),
  )
  assert_eq(request.find_substitutions(), ["a", "test"])
  let changed = request.to_object_resolved(overrides~)
  match @property.json_object_get(changed, "header") {
    Some(Json::Array(headers)) =>
      assert_eq(
        @property.json_object_get(headers[0], "value"),
        Some(Json::string("resolved-2")),
        msg="re-resolution sees changed header",
      )
    _ => abort("changed header")
  }
  request.remove_header("X")
  assert_eq(request.find_substitutions(), ["a"])
  let removed = request.to_object_resolved(overrides~)
  assert_true(
    @property.json_object_get(removed, "header") is None,
    msg="header removed from current request model",
  )
}

///|
test "V6 parent chain folder variables scope ignore and no source error" {
  let collection = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("C"),
        "name": Json::string("T"),
      }),
      "variable": Json::array([
        Json::object({ "key": Json::string("root"), "value": Json::string("R") }),
      ]),
      "item": Json::array([
        Json::object({
          "id": Json::string("f"),
          "name": Json::string("folder"),
          "variable": Json::array([
            Json::object({
              "key": Json::string("fv"),
              "value": Json::string("F"),
            }),
          ]),
          "item": Json::array([
            Json::object({
              "id": Json::string("i"),
              "name": Json::string("item"),
              "request": Json::object({
                "url": Json::string("https://{{root}}/{{fv}}"),
                "header": Json::array([
                  Json::object({
                    "key": Json::string("X"),
                    "value": Json::string("{{fv}}"),
                  }),
                ]),
              }),
            }),
          ]),
        }),
      ]),
    }),
  )
  let folder = match collection.one_deep("f") {
    Some(@request.GroupEntry::GroupItem(group)) => group
    _ => abort("folder")
  }
  let item = match folder.one_deep("i") {
    Some(@request.GroupEntry::RequestItem(item)) => item
    _ => abort("item")
  }
  assert_true(
    @property.PropertyOwner::owner_variables(folder) is None,
    msg="folder variable is not SDK source",
  )
  let resolved = item.to_object_resolved()
  let request = @property.json_object_get(resolved, "request").unwrap()
  let url = @property.json_object_get(request, "url").unwrap()
  assert_eq(
    @property.json_object_get(url, "host"),
    Some(Json::array([Json::string("R")])),
  )
  assert_eq(
    @property.json_object_get(url, "path"),
    Some(Json::array([Json::string("{{fv}}")])),
    msg="folder variable not resolved by SDK chain",
  )
  match resolved {
    Json::Object(fields) =>
      assert_true(
        !fields.contains("variable"),
        msg="variable definitions are not ordinary resolved fields",
      )
    _ => abort("item resolution must be an object")
  }
  let folder_resolved = folder.to_object_resolved()
  match folder_resolved {
    Json::Object(fields) =>
      assert_true(
        !fields.contains("variable"),
        msg="folder variable definitions are stripped from resolution",
      )
    _ => abort("folder resolution must be an object")
  }
  let scope = @variable.VariableScope::new(
    definition=Json::array([
      Json::object({ "key": Json::string("fv"), "value": Json::string("scope") }),
    ]),
  )
  let scoped = item.to_object_resolved(scope~)
  let scoped_request = @property.json_object_get(scoped, "request").unwrap()
  let scoped_url = @property.json_object_get(scoped_request, "url").unwrap()
  assert_eq(
    @property.json_object_get(scoped_url, "path"),
    Some(Json::array([Json::string("scope")])),
    msg="explicit scope wins",
  )
  assert_eq(
    @property.json_object_get(scoped_url, "host"),
    Some(Json::array([Json::string("{{root}}")])),
    msg="explicit scope does not inherit collection root",
  )
  let ignored = item.to_object_resolved(ignore_own_variables=true, overrides=[
    @property.VariableSnapshot::from_pairs([("fv", Json::string("override"))]),
  ])
  let ignored_request = @property.json_object_get(ignored, "request").unwrap()
  let ignored_url = @property.json_object_get(ignored_request, "url").unwrap()
  assert_eq(
    @property.json_object_get(ignored_url, "host"),
    Some(Json::array([Json::string("{{root}}")])),
  )
  assert_eq(
    @property.json_object_get(ignored_url, "path"),
    Some(Json::array([Json::string("override")])),
  )
  let orphan = @request.Item::new(
    Json::object({
      "id": Json::string("orphan"),
      "request": Json::string("https://{{missing}}"),
    }),
  )
  let mut raised = false
  try {
    let _ = orphan.to_object_resolved()
  } catch {
    _ => raised = true
  }
  assert_true(raised, msg="no variable source raises PropertyError")
}

///|
test "V6 all inherited composite types resolve current full model" {
  let overrides : Array[&@property.VariableSource] = [v6_snapshot()]
  let certificate = @request.Certificate::new(
    Json::object({
      "name": Json::string("{{v}}"),
      "matches": Json::array([Json::string("https://{{v}}/*")]),
    }),
  )
  assert_true(certificate.find_substitutions().contains("v"))
  assert_true(
    certificate
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let proxy = @request.ProxyConfig::new(
    Json::object({
      "match": Json::string("{{v}}"),
      "host": Json::string("{{v}}"),
    }),
  )
  assert_true(proxy.find_substitutions().contains("v"))
  assert_true(
    proxy
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let pattern = @request.UrlMatchPattern::new("https://{{v}}/*")
  assert_true(pattern.find_substitutions().contains("v"))
  assert_true(
    pattern
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let header = @request.Header::new(
    Json::object({ "key": Json::string("X"), "value": Json::string("{{v}}") }),
  )
  assert_true(header.find_substitutions().contains("v"))
  assert_true(
    header
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let query = @request.QueryParam::new(
    Json::object({ "key": Json::string("q"), "value": Json::string("{{v}}") }),
  )
  assert_true(query.find_substitutions().contains("v"))
  assert_true(
    query
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let form = @request.FormParam::new(
    Json::object({ "key": Json::string("f"), "value": Json::string("{{v}}") }),
  )
  assert_true(form.find_substitutions().contains("v"))
  assert_true(
    form
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let event = @request.Event::new(
    Json::object({
      "listen": Json::string("test"),
      "script": Json::string("{{v}}"),
    }),
  )
  assert_true(event.find_substitutions().contains("v"))
  assert_true(
    event
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let script = @request.Script::from_source("{{v}}")
  assert_true(script.find_substitutions().contains("v"))
  assert_true(
    script
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let auth = @request.RequestAuth::new(
    Json::object({
      "type": Json::string("bearer"),
      "bearer": Json::object({ "token": Json::string("{{v}}") }),
    }),
  )
  assert_true(auth.find_substitutions().contains("v"))
  assert_true(
    auth
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let request = @request.Request::new(
    Json::object({
      "url": Json::string("https://{{v}}"),
      "header": Json::array([]),
    }),
  )
  assert_true(request.find_substitutions().contains("v"))
  assert_true(
    request
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let response = @request.Response::new(
    Json::object({ "code": Json::number(200), "body": Json::string("{{v}}") }),
  )
  assert_true(response.find_substitutions().contains("v"))
  assert_true(
    response
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let item = @request.Item::new(
    Json::object({
      "id": Json::string("i"),
      "name": Json::string("{{v}}"),
      "request": Json::string("https://{{v}}"),
    }),
  )
  assert_true(item.find_substitutions().contains("v"))
  assert_true(
    item
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let group = @request.ItemGroup::new(
    Json::object({
      "id": Json::string("g"),
      "name": Json::string("{{v}}"),
      "variable": Json::array([
        Json::object({
          "key": Json::string("inner"),
          "value": Json::string("{{v}}"),
        }),
      ]),
      "item": Json::array([]),
    }),
  )
  assert_true(group.find_substitutions().contains("v"))
  let group_resolved = group.to_object_resolved(
    ignore_own_variables=true,
    overrides~,
  )
  assert_true(group_resolved.stringify().contains("resolved"))
  assert_true(!group_resolved.stringify().contains("\"variable\""))
  let collection = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("c"),
        "name": Json::string("{{v}}"),
      }),
      "variable": Json::array([]),
      "item": Json::array([]),
    }),
  )
  assert_true(collection.find_substitutions().contains("v"))
  assert_true(
    collection
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let variable = @variable.Variable::from_parts("var", Json::string("{{v}}"))
  assert_true(variable.find_substitutions().contains("v"))
  assert_true(
    variable
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
  let scope = @variable.VariableScope::new(
    definition=Json::array([
      Json::object({ "key": Json::string("k"), "value": Json::string("{{v}}") }),
    ]),
  )
  assert_true(scope.find_substitutions().contains("v"))
  assert_true(
    scope
    .to_object_resolved(ignore_own_variables=true, overrides~)
    .stringify()
    .contains("resolved"),
  )
}
