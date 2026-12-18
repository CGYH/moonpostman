///|
struct Sink {
  values : Map[String, Json]
}

///|
fn Sink::new() -> Sink {
  { values: Map([]), }
}

///|
impl @property.MutationTarget for Sink with fn apply_mutation(
  self,
  instruction,
  mutation,
) {
  let key = mutation.key_string()
  if instruction == "set" {
    match mutation.value {
      Some(value) => self.values.set(key, value)
      None => ()
    }
  } else {
    self.values.remove(key)
  }
}

///|
test "MutationTracker constructs empty and counts zero" {
  let tracker = @property.MutationTracker::new(None)
  assert_eq(tracker.count(), 0)
  assert_eq(tracker.auto_compact(), false)
}

///|
test "MutationTracker accepts autoCompact from the definition" {
  let tracker = @property.MutationTracker::new(
    Some(Json::object({ "autoCompact": Json::boolean(true) })),
  )
  assert_eq(tracker.auto_compact(), true)
}

///|
test "MutationTracker restores a stream of changes" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "stream": Json::array([
          Json::array([Json::string("foo"), Json::string("foo")]),
          Json::array([Json::string("bar")]),
        ]),
      }),
    ),
  )
  assert_eq(tracker.count(), 2)
  assert_eq(tracker.stream().length(), 2)
}

///|
test "MutationTracker restores compacted changes" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "compacted": Json::object({
          "foo": Json::array([Json::string("foo"), Json::string("foo")]),
          "bar": Json::array([Json::string("bar")]),
        }),
      }),
    ),
  )
  assert_eq(tracker.count(), 2)
  assert_eq(tracker.compacted().length(), 2)
}

///|
test "MutationTracker restores stream and compacted together" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "stream": Json::array([
          Json::array([Json::string("foo"), Json::string("foo")]),
        ]),
        "compacted": Json::object({ "bar": Json::array([Json::string("bar")]) }),
      }),
    ),
  )
  assert_eq(tracker.count(), 2)
}

///|
test "MutationTracker drops invalid definition fields" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "autoCompact": Json::string("yay"),
        "stream": Json::object({}),
        "compacted": Json::array([]),
      }),
    ),
  )
  assert_eq(tracker.auto_compact(), true)
  assert_eq(tracker.stream().length(), 0)
  assert_eq(tracker.compacted().length(), 0)
  assert_eq(tracker.count(), 0)
}

///|
test "MutationTracker compact moves the stream into compacted" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "stream": Json::array([
          Json::array([Json::string("foo"), Json::string("foo")]),
          Json::array([Json::string("bar")]),
        ]),
      }),
    ),
  )
  tracker.compact()
  assert_eq(tracker.count(), 2)
  assert_eq(tracker.stream().length(), 0)
  assert_eq(tracker.compacted().contains("foo"), true)
  assert_eq(tracker.compacted().contains("bar"), true)
}

///|
test "MutationTracker compact preserves existing compacted entries" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "stream": Json::array([
          Json::array([Json::string("foo"), Json::string("foo")]),
          Json::array([Json::string("bar")]),
        ]),
        "compacted": Json::object({
          "baz": Json::array([Json::string("baz"), Json::string("baz")]),
        }),
      }),
    ),
  )
  tracker.compact()
  assert_eq(tracker.count(), 3)
  assert_eq(tracker.compacted().contains("baz"), true)
}

///|
test "MutationTracker compact joins nested key paths" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "stream": Json::array([
          Json::array([
            Json::array([Json::string("foo"), Json::string("bar")]),
            Json::string("1"),
          ]),
          Json::array([
            Json::array([Json::string("foo"), Json::string("bar")]),
            Json::string("2"),
          ]),
        ]),
      }),
    ),
  )
  tracker.compact()
  assert_eq(tracker.count(), 1)
  assert_eq(tracker.compacted().contains("foo.bar"), true)
}

///|
test "MutationTracker auto compaction keeps new changes in compacted" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "autoCompact": Json::boolean(true),
        "compacted": Json::object({ "baz": Json::array([Json::string("baz")]) }),
      }),
    ),
  )
  tracker.track("set", [Json::string("foo"), Json::string("foo")])
  tracker.track("unset", [Json::string("bar")])
  assert_eq(tracker.count(), 3)
  assert_eq(tracker.stream().length(), 0)
  assert_eq(tracker.compacted().contains("foo"), true)
  assert_eq(tracker.compacted().contains("bar"), true)
}

///|
test "MutationTracker tracks set mutations" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("set", [Json::string("foo"), Json::string("foo")])
  assert_eq(tracker.stream().length(), 1)
  assert_eq(
    tracker.stream()[0].to_json(),
    Json::array([Json::string("foo"), Json::string("foo")]),
  )
}

///|
test "MutationTracker tracks unset mutations" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("unset", [Json::string("foo")])
  assert_eq(tracker.stream()[0].to_json(), Json::array([Json::string("foo")]))
}

///|
test "MutationTracker ignores unknown instructions" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("someFancyMutation", [Json::string("foo")])
  assert_eq(tracker.count(), 0)
}

///|
test "MutationTracker ignores over-long mutations" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("set", [
    Json::string("foo"),
    Json::string("bar"),
    Json::string("baz"),
    Json::string("qux"),
  ])
  assert_eq(tracker.count(), 0)
}

///|
test "MutationTracker tracks metadata as the third element" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("set", [
    Json::string("foo"),
    Json::string("bar"),
    Json::object({ "secret": Json::boolean(true) }),
  ])
  assert_eq(tracker.count(), 1)
  assert_eq(
    tracker.stream()[0].to_json(),
    Json::array([
      Json::string("foo"),
      Json::string("bar"),
      Json::object({ "secret": Json::boolean(true) }),
    ]),
  )
}

///|
test "MutationTracker add_json rejects invalid mutations" {
  let tracker = @property.MutationTracker::new(None)
  tracker.add_json(Json::array([]))
  tracker.add_json(Json::string("not a mutation"))
  tracker.add_json(Json::array([Json::number(1), Json::string("x")]))
  tracker.add_json(
    Json::array([
      Json::string("a"),
      Json::string("b"),
      Json::string("c"),
      Json::string("d"),
    ]),
  )
  assert_eq(tracker.count(), 0)
}

///|
test "MutationTracker applies mutations in tracked order" {
  let tracker = @property.MutationTracker::new(None)
  let sink = Sink::new()
  sink.values.set("bar", Json::string("bar"))
  tracker.track("set", [Json::string("foo"), Json::string("foo")])
  tracker.track("unset", [Json::string("bar")])
  tracker.apply_on(target=sink)
  assert_eq(sink.values.get("foo"), Some(Json::string("foo")))
  assert_eq(sink.values.contains("bar"), false)
}

///|
test "MutationTracker applies compacted mutations before the stream" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("set", [Json::string("foo"), Json::string("foo")])
  tracker.compact()
  tracker.track("set", [Json::string("foo"), Json::string("foo1")])
  tracker.track("unset", [Json::string("bar")])
  let sink = Sink::new()
  sink.values.set("bar", Json::string("bar"))
  tracker.apply_on(target=sink)
  assert_eq(sink.values.get("foo"), Some(Json::string("foo1")))
  assert_eq(sink.values.contains("bar"), false)
}

///|
test "MutationTracker apply_on does nothing without a target" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("set", [Json::string("foo"), Json::string("foo")])
  tracker.apply_on()
  assert_eq(tracker.count(), 1)
}

///|
test "MutationTracker detects itself" {
  let tracker = @property.MutationTracker::new(None)
  assert_true(tracker.is_mutation_tracker())
}

///|
test "MutationTracker serialises and parses back to the same count" {
  let tracker = @property.MutationTracker::new(
    Some(
      Json::object({
        "autoCompact": Json::boolean(false),
        "stream": Json::array([
          Json::array([Json::string("foo"), Json::string("foo")]),
          Json::array([Json::string("bar")]),
        ]),
        "compacted": Json::object({
          "baz": Json::array([Json::string("baz"), Json::string("baz")]),
        }),
      }),
    ),
  )
  let serialised = tracker.to_json()
  assert_eq(
    @property.json_object_get(serialised, "autoCompact"),
    Some(Json::boolean(false)),
  )
  assert_eq(
    match @property.json_object_get(serialised, "stream") {
      Some(Json::Array(items)) => items.length()
      _ => -1
    },
    2,
  )
  assert_eq(
    match @property.json_object_get(serialised, "compacted") {
      Some(Json::Object(entries)) => entries.length()
      _ => -1
    },
    1,
  )
  let restored = @property.MutationTracker::new(Some(serialised))
  assert_eq(restored.count(), tracker.count())
  assert_eq(restored.to_json(), serialised)
}

///|
test "MutationTracker serialises secret metadata" {
  let tracker = @property.MutationTracker::new(None)
  tracker.track("set", [
    Json::string("password"),
    Json::string("secret123"),
    Json::object({ "secret": Json::boolean(true) }),
  ])
  let serialised = tracker.to_json()
  assert_true(serialised.stringify().contains("\"secret\":true"))
}
