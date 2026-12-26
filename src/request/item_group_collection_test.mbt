///|
fn nested_test_collection() -> @request.Collection {
  @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("C1"),
        "name": Json::string("root"),
        "version": Json::string("2.1.0"),
        "x-info-extension": Json::string("kept"),
      }),
      "variable": Json::array([
        Json::object({
          "key": Json::string("var1"),
          "value": Json::number(1),
          "type": Json::string("number"),
        }),
      ]),
      "auth": Json::object({
        "type": Json::string("basic"),
        "basic": Json::object({ "username": Json::string("collection") }),
      }),
      "event": Json::array([
        Json::object({
          "listen": Json::string("test"),
          "script": Json::string("root"),
        }),
      ]),
      "protocolProfileBehavior": Json::object({
        "root": Json::boolean(true),
        "override": Json::string("collection"),
      }),
      "item": Json::array([
        Json::object({
          "id": Json::string("R1"),
          "name": Json::string("R1-name"),
          "request": Json::string("https://postman-echo.com/get"),
        }),
        Json::object({
          "id": Json::string("F1"),
          "name": Json::string("F1-name"),
          "event": Json::array([
            Json::object({
              "listen": Json::string("test"),
              "script": Json::string("folder"),
            }),
            Json::object({
              "listen": Json::string("test"),
              "disabled": Json::boolean(true),
              "script": Json::string("disabled"),
            }),
          ]),
          "auth": Json::object({
            "type": Json::string("hawk"),
            "hawk": Json::object({ "user": Json::string("nobody") }),
          }),
          "protocolProfileBehavior": Json::object({
            "folder": Json::boolean(true),
            "override": Json::string("folder"),
          }),
          "item": Json::array([
            Json::object({
              "id": Json::string("R2"),
              "name": Json::string("R2-name"),
              "request": Json::object({
                "url": Json::string("https://postman-echo.com/post"),
                "auth": Json::object({
                  "type": Json::string("bearer"),
                  "bearer": Json::object({ "token": Json::string("local") }),
                }),
              }),
              "event": Json::array([
                Json::object({
                  "listen": Json::string("test"),
                  "script": Json::string("item"),
                }),
              ]),
              "protocolProfileBehavior": Json::object({
                "item": Json::boolean(true),
                "override": Json::string("item"),
              }),
              "response": Json::array([
                Json::object({
                  "id": Json::string("response"),
                  "code": Json::number(200),
                }),
              ]),
            }),
            Json::object({
              "id": Json::string("F2"),
              "name": Json::string("F2-name"),
              "item": Json::array([
                Json::object({
                  "id": Json::string("R3"),
                  "name": Json::string("R3-name"),
                  "request": Json::string("https://postman-echo.com/put"),
                }),
              ]),
            }),
          ]),
        }),
      ]),
    }),
  )
}

///|
fn test_item(entry : @request.GroupEntry) -> @request.Item {
  match entry {
    @request.RequestItem(item) => item
    _ => abort("expected request item")
  }
}

///|
fn test_group(entry : @request.GroupEntry) -> @request.ItemGroup {
  match entry {
    @request.GroupItem(group) => group
    _ => abort("expected item group")
  }
}

///|
test "collection mixed entries traversal deep lookup and parents" {
  let collection = nested_test_collection()
  assert_eq(collection.id(), Some("C1"))
  assert_eq(collection.name(), Some("root"))
  assert_eq(collection.items().count(), 2)
  assert_eq(collection.version().unwrap().string(), Some("2.1.0"))
  let items : Array[String?] = []
  collection.for_each_item(fn(item) { items.push(item.name()) })
  assert_eq(items, [Some("R1-name"), Some("R2-name"), Some("R3-name")])
  let groups : Array[String?] = []
  collection.for_each_item_group(fn(group) { groups.push(group.name()) })
  assert_eq(groups, [Some("F2-name"), Some("F1-name")])
  assert_eq(collection.one_deep("R3").unwrap().id(), Some("R3"))
  assert_eq(collection.one_deep("R2-name").unwrap().id(), Some("R2"))
  assert_eq(collection.one_deep("F2").unwrap().name(), Some("F2-name"))
  assert_true(collection.one_deep("missing") is None)
  let r3 = test_item(collection.one_deep("R3").unwrap())
  assert_eq(r3.get_path(), [
    Some("root"),
    Some("F1-name"),
    Some("F2-name"),
    Some("R3-name"),
  ])
  let parent = @property.owner_parent(r3).unwrap()
  assert_eq(parent.owner_lookup("name"), Some(Json::string("F2-name")))
  let root_parent = @property.owner_parent(
    test_group(collection.one_deep("F1").unwrap()),
  ).unwrap()
  assert_eq(
    root_parent.owner_uid(),
    @property.PropertyOwner::owner_uid(collection),
  )
}

///|
test "item traversal parent groups and nested false stop" {
  let collection = nested_test_collection()
  collection.add_entry(
    @request.RequestItem(
      @request.Item::new(
        Json::object({ "id": Json::string("E"), "name": Json::string("E-name") }),
      ),
    ),
  )
  let visited : Array[String?] = []
  let parents : Array[String?] = []
  collection.for_each_item_with_parent(fn(item, parent) {
    visited.push(item.name())
    parents.push(parent.name())
    item.name() != Some("R2-name")
  })
  assert_eq(
    visited,
    [Some("R1-name"), Some("R2-name"), Some("E-name")],
    msg="nested false stops nested layer only",
  )
  assert_eq(
    parents,
    [Some("root"), Some("F1-name"), Some("root")],
    msg="immediate parent group",
  )
  let root_visited : Array[String?] = []
  collection.for_each_item_with_parent(fn(item, _parent) {
    root_visited.push(item.name())
    false
  })
  assert_eq(
    root_visited,
    [Some("R1-name")],
    msg="root-level false stops current layer",
  )
  let groups : Array[(String?, String?)] = []
  collection.for_each_item_group_with_parent(fn(group, parent) {
    groups.push((group.name(), parent.name()))
  })
  assert_eq(
    groups,
    [(Some("F2-name"), Some("F1-name")), (Some("F1-name"), Some("root"))],
    msg="child group first with immediate parent",
  )
}

///|
test "two trees move item auth events variables and folder document views" {
  let a = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("A"),
        "name": Json::string("TreeA"),
      }),
      "auth": Json::object({
        "type": Json::string("basic"),
        "basic": Json::object({ "username": Json::string("a") }),
      }),
      "variable": Json::array([
        Json::object({
          "key": Json::string("rootVar"),
          "value": Json::string("A"),
        }),
      ]),
      "event": Json::array([
        Json::object({
          "listen": Json::string("test"),
          "script": Json::string("A-root"),
        }),
      ]),
      "protocolProfileBehavior": Json::object({
        "tree": Json::string("A"),
        "onlyA": Json::boolean(true),
      }),
      "item": Json::array([
        Json::object({
          "id": Json::string("fa"),
          "name": Json::string("FolderA"),
          "variable": Json::array([
            Json::object({
              "key": Json::string("fv"),
              "value": Json::string("A"),
            }),
          ]),
          "item": Json::array([
            Json::object({
              "id": Json::string("same"),
              "name": Json::string("Same"),
              "request": Json::object({
                "url": Json::string("https://example.com/same"),
                "method": Json::string("GET"),
              }),
            }),
          ]),
        }),
      ]),
    }),
  )
  let b = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "id": Json::string("B"),
        "name": Json::string("TreeB"),
      }),
      "auth": Json::object({
        "type": Json::string("bearer"),
        "bearer": Json::object({ "token": Json::string("b") }),
      }),
      "variable": Json::array([
        Json::object({
          "key": Json::string("rootVar"),
          "value": Json::string("B"),
        }),
      ]),
      "event": Json::array([
        Json::object({
          "listen": Json::string("test"),
          "script": Json::string("B-root"),
        }),
      ]),
      "protocolProfileBehavior": Json::object({
        "tree": Json::string("B"),
        "onlyB": Json::boolean(true),
      }),
      "item": Json::array([
        Json::object({
          "id": Json::string("fb"),
          "name": Json::string("FolderB"),
          "variable": Json::array([
            Json::object({
              "key": Json::string("fv"),
              "value": Json::string("B"),
            }),
          ]),
          "event": Json::array([
            Json::object({
              "listen": Json::string("test"),
              "script": Json::string("B-folder"),
            }),
          ]),
          "protocolProfileBehavior": Json::object({
            "folder": Json::string("B"),
          }),
          "item": Json::array([]),
        }),
      ]),
    }),
  )
  let fa = test_group(a.one_deep("fa").unwrap())
  let fb = test_group(b.one_deep("fb").unwrap())
  let item = test_item(fa.one_deep("same").unwrap())
  let request = item.request().unwrap()
  let request_uid = @property.PropertyOwner::owner_uid(request)
  let response = @request.Response::from_node(
    @request.NodeResponse::new(
      status_code=200,
      status_message="OK",
      headers=Json::object({ "content-type": Json::string("application/json") }),
      body=[0x7b, 0x7d],
    ),
  )
  item.responses().add(response)
  fb.add_entry(@request.RequestItem(item))
  assert_true(fa.one_deep("same") is None, msg="old parent detached")
  assert_eq(
    @property.owner_parent(item).unwrap().owner_uid(),
    @property.PropertyOwner::owner_uid(fb),
    msg="new parent adopted",
  )
  assert_eq(
    @property.PropertyOwner::owner_uid(item.request().unwrap()),
    request_uid,
    msg="same request reference survives move",
  )
  assert_eq(item.get_path(), [Some("TreeB"), Some("FolderB"), Some("Same")])
  assert_eq(item.get_auth().unwrap().selected_type(), Some("bearer"))
  assert_eq(item.responses().count(), 1)
  assert_eq(item.responses().all()[0].text(), Some("{}"))
  let scripts : Array[String] = []
  for event in item.events().listeners("test") {
    scripts.push(event.script().unwrap().to_source().unwrap())
  }
  assert_eq(scripts, ["B-root", "B-folder"], msg="B listeners after move")
  let resolved = item.get_protocol_profile_behavior_resolved()
  assert_eq(resolved.get("tree"), Some(Json::string("B")))
  assert_eq(resolved.get("folder"), Some(Json::string("B")))
  assert_eq(resolved.get("onlyA"), None)
  item.authorize_request_using(None)
  assert_eq(
    item.get_auth().unwrap().selected_type(),
    Some("bearer"),
    msg="cleared local auth inherits B root",
  )
  assert_true(
    @property.PropertyOwner::owner_variables(fb) is None,
    msg="folder variable is not an SDK resolution source",
  )
  let folder_source = fb.variables().unwrap()
  assert_eq(
    @property.VariableSource::variable_lookup(folder_source, "fv"),
    Some(Json::string("B")),
    msg="folder variable model/document reachability",
  )
  let document = b.to_document_json()
  assert_true(
    document.stringify().contains("\"variable\""),
    msg="folder variable preserved in document view",
  )
  assert_true(
    document.stringify().contains("FolderB") &&
    document.stringify().contains("B-folder"),
    msg="folder content preserved",
  )
  let sdk = b.to_json()
  assert_true(sdk.stringify().contains("FolderB"), msg="sdk folder view")
  let rebuilt = @request.Collection::new(document)
  let rebuilt_folder = test_group(rebuilt.one_deep("fb").unwrap())
  assert_true(
    @property.PropertyOwner::owner_variables(rebuilt_folder) is None,
    msg="rebuilt folder variable not an SDK source",
  )
  assert_eq(
    @property.VariableSource::variable_lookup(
      rebuilt_folder.variables().unwrap(),
      "fv",
    ),
    Some(Json::string("B")),
    msg="folder variable survives document rebuild",
  )
}

///|
test "item auth inheritance request priority and empty auth fallback" {
  let collection = nested_test_collection()
  let r2 = test_item(collection.one_deep("R2").unwrap())
  assert_eq(r2.get_auth().unwrap().selected_type(), Some("bearer"))
  let r1 = test_item(collection.one_deep("R1").unwrap())
  assert_eq(r1.get_auth().unwrap().selected_type(), Some("basic"))
  let f2 = test_group(collection.one_deep("F2").unwrap())
  let r3 = test_item(f2.one_deep("R3").unwrap())
  assert_eq(r3.get_auth().unwrap().selected_type(), Some("hawk"))
  let empty = @request.Item::new(
    Json::object({
      "request": Json::object({
        "url": Json::string("https://postman-echo.com/get"),
        "auth": Json::object({ "type": Json::null() }),
      }),
    }),
  )
  f2.add_entry(@request.RequestItem(empty))
  assert_eq(empty.get_auth().unwrap().selected_type(), Some("hawk"))
  let standalone = @request.Item::new(Json::object({}))
  assert_true(standalone.request() is Some(_))
  assert_true(standalone.get_auth() is None)
  standalone.authorize_request_using(
    Some("basic"),
    definition=Json::object({ "username": Json::string("new") }),
  )
  assert_eq(
    standalone.ensure_request().auth().unwrap().selected_type(),
    Some("basic"),
  )
}

///|
test "item protocol behavior resolved without parent mutation" {
  let collection = nested_test_collection()
  let r2 = test_item(collection.one_deep("R2").unwrap())
  let folder = test_group(collection.one_deep("F1").unwrap())
  assert_eq(r2.get_protocol_profile_behavior().get("folder"), None)
  let resolved = r2.get_protocol_profile_behavior_resolved()
  assert_eq(resolved.get("root"), Some(Json::boolean(true)))
  assert_eq(resolved.get("folder"), Some(Json::boolean(true)))
  assert_eq(resolved.get("item"), Some(Json::boolean(true)))
  assert_eq(resolved.get("override"), Some(Json::string("item")))
  assert_eq(folder.get_protocol_profile_behavior().get("item"), None)
  assert_eq(collection.get_protocol_profile_behavior().get("folder"), None)
  let _ = r2.set_protocol_profile_behavior("new", Json::number(3))
  let _ = r2.unset_protocol_profile_behavior("item")
  assert_eq(
    r2.get_protocol_profile_behavior().get("new"),
    Some(Json::number(3)),
  )
  assert_eq(r2.get_protocol_profile_behavior().get("item"), None)
  let _ = folder.set_protocol_profile_behavior("changed", Json::boolean(true))
  let _ = folder.unset_protocol_profile_behavior("changed")
  assert_eq(folder.get_protocol_profile_behavior().get("changed"), None)
}

///|
test "item group defaults unnamed paths and invalid protocol behavior" {
  let item = @request.Item::new(
    Json::object({ "protocolProfileBehavior": Json::boolean(true) }),
  )
  assert_eq(item.request().unwrap().http_method(), "GET")
  assert_eq(item.get_protocol_profile_behavior().length(), 0)
  match item.to_json() {
    Json::Object(fields) =>
      assert_false(fields.contains("protocolProfileBehavior"))
    _ => abort("item must serialize")
  }
  let group = @request.ItemGroup::new(
    Json::object({
      "auth": Json::null(),
      "protocolProfileBehavior": Json::number(1),
    }),
  )
  assert_true(group.auth() is None)
  match group.to_json() {
    Json::Object(fields) => {
      assert_false(fields.contains("auth"))
      assert_false(fields.contains("protocolProfileBehavior"))
    }
    _ => abort("group must serialize")
  }
  let unnamed = @request.Collection::new(
    Json::object({
      "item": Json::array([
        Json::object({
          "id": Json::string("folder"),
          "item": Json::array([Json::object({ "id": Json::string("leaf") })]),
        }),
      ]),
    }),
  )
  assert_eq(test_item(unnamed.one_deep("leaf").unwrap()).get_path(), [
    None,
    None,
    None,
  ])
}

///|
test "collection events variables editing and serialization" {
  let collection = nested_test_collection()
  let r2 = test_item(collection.one_deep("R2").unwrap())
  assert_eq(r2.get_events().length(), 1)
  assert_eq(r2.get_events(name="test").length(), 1)
  assert_eq(r2.get_events(name="missing").length(), 0)
  let listeners = r2.events().listeners("test")
  let scripts : Array[String] = []
  for event in listeners {
    scripts.push(event.script().unwrap().to_source().unwrap())
  }
  assert_eq(scripts, ["root", "folder", "item"])
  assert_eq(r2.responses().count(), 1)
  assert_eq(r2.responses().one("response").unwrap().code(), Some(200))
  assert_eq(collection.variables().count(), 1)
  let target = Map([])
  target.set("extra", Json::boolean(true))
  let synced = collection.sync_variables_to(target~)
  assert_eq(synced.get("var1"), Some(Json::number(1)))
  assert_eq(synced.get("extra"), None)
  let values = Map([])
  values.set("var2", Json::string("two"))
  let operations = collection.sync_variables_from(values, track=true).unwrap()
  assert_eq(operations.created, ["var2"])
  assert_eq(operations.deleted, ["var1"])
  assert_eq(collection.variables().count(), 1)
  collection.add_definition(
    Json::object({
      "id": Json::string("R4"),
      "request": Json::string("example.com"),
    }),
  )
  assert_eq(collection.items().count(), 3)
  let moved = @request.Item::new(Json::object({ "id": Json::string("moved") }))
  collection.add_entry(@request.RequestItem(moved))
  assert_eq(
    @property.owner_parent(moved).unwrap().owner_uid(),
    @property.PropertyOwner::owner_uid(collection),
  )
  collection
  .events()
  .add_json(
    Json::object({
      "listen": Json::string("prerequest"),
      "script": Json::array([Json::string("data only")]),
    }),
  )
  assert_eq(collection.events().count(), 2)
  let described = @request.Collection::new(
    Json::object({
      "info": Json::object({ "description": Json::string("inside info") }),
    }),
  )
  assert_eq(
    @property.PropertyOwner::owner_lookup(described, "description"),
    Some(
      Json::object({
        "content": Json::string("inside info"),
        "type": Json::string("text/plain"),
      }),
    ),
  )
  let no_auth = @request.Collection::new(Json::object({ "auth": Json::null() }))
  assert_true(no_auth.auth() is None)
  let json = collection.to_json()
  match json {
    Json::Object(fields) => {
      assert_true(
        !fields.contains("id") &&
        !fields.contains("name") &&
        !fields.contains("description"),
      )
      match fields.get("info") {
        Some(Json::Object(info)) => {
          assert_eq(info.get("_postman_id"), Some(Json::string("C1")))
          assert_eq(info.get("name"), Some(Json::string("root")))
          assert_eq(info.get("x-info-extension"), Some(Json::string("kept")))
          assert_true(info.get("version") is Some(Json::Object(_)))
          assert_eq(
            info.get("schema"),
            Some(
              Json::string(
                "https://schema.getpostman.com/json/collection/v2.1.0/collection.json",
              ),
            ),
          )
        }
        _ => abort("collection info must serialize")
      }
      assert_true(fields.get("item") is Some(Json::Array(_)))
      assert_true(fields.get("variable") is Some(Json::Array(_)))
    }
    _ => abort("collection must serialize to object")
  }
}

///|
test "request id-required objects use distinct default identifiers" {
  let item_a = @request.Item::new(Json::object({ "name": Json::string("a") }))
  let item_b = @request.Item::new(Json::object({ "name": Json::string("b") }))
  let item_a_id = item_a.id().unwrap()
  let item_b_id = item_b.id().unwrap()
  assert_eq(item_a_id.length(), 36)
  assert_true(item_a_id != item_b_id)
  let group_a = @request.ItemGroup::new(
    Json::object({ "name": Json::string("g") }),
  )
  let group_b = @request.ItemGroup::new(
    Json::object({ "name": Json::string("h") }),
  )
  assert_true(group_a.id().unwrap() != group_b.id().unwrap())
  let response_a = @request.Response::new(Json::object({}))
  let response_b = @request.Response::new(Json::object({}))
  let response_a_id = match response_a.to_sdk_json() {
    Json::Object(fields) =>
      match fields.get("id") {
        Some(Json::String(value)) => value
        _ => abort("response id must be present")
      }
    _ => abort("response sdk json")
  }
  let response_b_id = match response_b.to_sdk_json() {
    Json::Object(fields) =>
      match fields.get("id") {
        Some(Json::String(value)) => value
        _ => abort("response id must be present")
      }
    _ => abort("response sdk json")
  }
  assert_true(response_a_id != response_b_id)
  let certificate_a = @request.Certificate::new(Json::object({}))
  let certificate_b = @request.Certificate::new(Json::object({}))
  let certificate_a_id = match
    @property.json_object_get(certificate_a.to_json(), "id") {
    Some(Json::String(value)) => value
    _ => abort("certificate id must be present")
  }
  let certificate_b_id = match
    @property.json_object_get(certificate_b.to_json(), "id") {
    Some(Json::String(value)) => value
    _ => abort("certificate id must be present")
  }
  assert_true(certificate_a_id != certificate_b_id)
  let proxy_a = @request.ProxyConfig::new(Json::object({}))
  let proxy_b = @request.ProxyConfig::new(Json::object({}))
  let proxy_a_id = match @property.json_object_get(proxy_a.to_json(), "id") {
    Some(Json::String(value)) => value
    _ => abort("proxy id must be present")
  }
  let proxy_b_id = match @property.json_object_get(proxy_b.to_json(), "id") {
    Some(Json::String(value)) => value
    _ => abort("proxy id must be present")
  }
  assert_true(proxy_a_id != proxy_b_id)
  let script_a = @request.Script::from_source("one")
  let script_b = @request.Script::from_source("two")
  assert_true(script_a.id().unwrap() != script_b.id().unwrap())
}

///|
test "document view preserves explicit and generated ids without regeneration" {
  let item = @request.Item::new(
    Json::object({ "name": Json::string("auto-id") }),
  )
  let generated = item.id().unwrap()
  let document = item.to_document_json()
  assert_eq(
    @property.json_object_get(document, "id"),
    Some(Json::string(generated)),
  )
  let reread = @request.Item::new(document)
  assert_eq(reread.id(), Some(generated))
  item.property.set_id(None)
  let without_id = item.to_document_json()
  assert_false(@property.json_object_has(without_id, "id"))
  assert_eq(item.id(), None)
  let explicit = @request.Item::new(
    Json::object({
      "id": Json::string("explicit-id"),
      "name": Json::string("explicit"),
    }),
  )
  assert_eq(
    @property.json_object_get(explicit.to_document_json(), "id"),
    Some(Json::string("explicit-id")),
  )
}

///|
test "id source injection controls seeded item ids without global state" {
  let definition = Json::object({ "name": Json::string("seeded") })
  let source_a = @property.IdSource::from_seed(4)
  let source_b = @property.IdSource::from_seed(4)
  let item_a = @request.Item::new(definition, id_source=source_a)
  let item_b = @request.Item::new(definition, id_source=source_b)
  assert_eq(item_a.id(), Some("00000000-0000-4000-8000-000000000005"))
  assert_eq(item_a.id(), item_b.id())
  let next_a = @request.Item::new(definition, id_source=source_a)
  let next_b = @request.Item::new(definition, id_source=source_b)
  assert_eq(next_a.id(), Some("00000000-0000-4000-8000-000000000006"))
  assert_eq(next_a.id(), next_b.id())
  let collection_a = @request.Collection::new(
    Json::object({
      "info": Json::object({ "name": Json::string("A") }),
      "item": Json::array([
        Json::object({ "name": Json::string("one") }),
        Json::object({ "name": Json::string("two") }),
      ]),
    }),
    id_source=@property.IdSource::from_seed(10),
  )
  let collection_b = @request.Collection::new(
    Json::object({
      "info": Json::object({ "name": Json::string("A") }),
      "item": Json::array([
        Json::object({ "name": Json::string("one") }),
        Json::object({ "name": Json::string("two") }),
      ]),
    }),
    id_source=@property.IdSource::from_seed(10),
  )
  assert_eq(collection_a.id(), collection_b.id())
  assert_eq(collection_a.id(), Some("00000000-0000-4000-8000-00000000000b"))
  assert_true(collection_a.id().unwrap() != item_a.id().unwrap())
  let seeded_children : Array[String] = []
  for entry in collection_a.items().all() {
    match entry {
      @request.RequestItem(child) =>
        match child.id() {
          Some(value) => seeded_children.push(value)
          None => abort("seeded child id missing")
        }
      @request.GroupItem(child) =>
        match child.id() {
          Some(value) => seeded_children.push(value)
          None => abort("seeded group id missing")
        }
    }
  }
  assert_eq(seeded_children, [
    "00000000-0000-4000-8000-00000000000c", "00000000-0000-4000-8000-00000000000d",
  ])
}

///|
test "independent collections generate distinct auto ids for root and nodes" {
  let definition = Json::object({
    "info": Json::object({ "name": Json::string("A") }),
    "item": Json::array([
      Json::object({ "name": Json::string("one") }),
      Json::object({ "name": Json::string("two") }),
    ]),
  })
  let first = @request.Collection::new(definition)
  let second = @request.Collection::new(definition)
  assert_true(first.id().unwrap() != second.id().unwrap())
  let first_entries = first.items().all()
  let second_entries = second.items().all()
  assert_eq(first_entries.length(), 2)
  assert_eq(second_entries.length(), 2)
  let first_ids : Array[String] = []
  for entry in first_entries {
    match entry {
      @request.RequestItem(item) =>
        match item.id() {
          Some(value) => first_ids.push(value)
          None => abort("item id missing")
        }
      @request.GroupItem(group) =>
        match group.id() {
          Some(value) => first_ids.push(value)
          None => abort("group id missing")
        }
    }
  }
  let second_first_id = match second_entries[0] {
    @request.RequestItem(item) => item.id()
    @request.GroupItem(group) => group.id()
  }
  assert_eq(first_ids.length(), 2)
  assert_true(first_ids[0] != first_ids[1])
  assert_true(first_ids[0] != second_first_id.unwrap())
}
