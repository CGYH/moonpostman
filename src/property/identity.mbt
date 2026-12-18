///|
/// Source of stable object identifiers. Comparing ownership across a trait
/// object and its concrete value is not reliable on every backend, so owners
/// carry an explicit identity number instead of being compared by reference.
let uid_counter : Ref[Int32] = { val: 0, }

///|
/// Returns the next unused identity number.
pub fn next_uid() -> Int32 {
  uid_counter.val = uid_counter.val + 1
  uid_counter.val
}
