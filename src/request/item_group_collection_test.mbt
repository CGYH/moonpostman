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
