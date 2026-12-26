///|
/// Resolves the fixed SDK view instead of the legacy extension-retaining
/// collection view. The shared resolver still drops only the receiver's own
/// top-level variable list and uses the live variable hierarchy.
pub fn Collection::to_sdk_object_resolved(
  self : Collection,
  scope? : &@property.PropertyOwner,
  overrides~ : Array[&@property.VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : @property.DynamicVariables,
) -> Json raise @property.PropertyError {
  @property.to_object_resolved_json(
    self.to_sdk_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}

///|
pub fn ItemGroup::to_sdk_object_resolved(
  self : ItemGroup,
  scope? : &@property.PropertyOwner,
  overrides~ : Array[&@property.VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : @property.DynamicVariables,
) -> Json raise @property.PropertyError {
  @property.to_object_resolved_json(
    self.to_sdk_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}

///|
pub fn Item::to_sdk_object_resolved(
  self : Item,
  scope? : &@property.PropertyOwner,
  overrides~ : Array[&@property.VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : @property.DynamicVariables,
) -> Json raise @property.PropertyError {
  @property.to_object_resolved_json(
    self.to_sdk_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}

///|
pub fn Response::to_sdk_object_resolved(
  self : Response,
  scope? : &@property.PropertyOwner,
  overrides~ : Array[&@property.VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : @property.DynamicVariables,
) -> Json raise @property.PropertyError {
  @property.to_object_resolved_json(
    self.to_sdk_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}

///|
/// Upstream Item constructs its Request but never sets its parent. MoonPostman
/// maintains an attachment for its legacy model APIs, so strict resolution
/// distinguishes that attachment from an explicit Request.set_parent call.
pub fn Request::to_sdk_object_resolved(
  self : Request,
  scope? : &@property.PropertyOwner,
  overrides~ : Array[&@property.VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : @property.DynamicVariables,
) -> Json raise @property.PropertyError {
  if !self.sdk_parent_explicit && scope is None && !ignore_own_variables {
    return @property.to_object_resolved_json(
      self.to_sdk_json(),
      @property.Property::empty(),
      overrides~,
      dynamics?,
    )
  }
  @property.to_object_resolved_json(
    self.to_sdk_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}
