/// - **Overlay**: Tag helpers and Alchemy internal tag builders over `alchemy/Tags`.

///|
/// Remove Alchemy internal `"alchemy::*"` metadata tags from `tags`.
///
/// - **Upstream**: `alchemy/Tags.stripInternalTags`
pub fn strip_internal_tags(tags : Map[String, String]) -> Map[String, String] {
  @ffi.ffi_record_to_map(
    ffi_strip_internal_tags(@ffi.ffi_map_to_record(tags, @ffi.js)),
    fn(v) { (v.cast() : String) },
  )
}

///|
/// Return `true` when every entry in `expected` matches `tags`.
///
/// - **Upstream**: `alchemy/Tags.hasTags`
pub fn has_tags(
  expected : Map[String, String],
  tags : Map[String, String],
) -> Bool {
  ffi_has_tags(
    @ffi.ffi_map_to_record(expected, @ffi.js),
    @ffi.ffi_map_to_record(tags, @ffi.js),
  )
}

///|
/// Convert a tag map into an array of `{ "Key": ..., "Value": ... }` JSON objects.
///
/// - **Upstream**: `alchemy/Tags.createTagsList`
pub fn create_tags_list_json(tags : Map[String, String]) -> Json {
  @ffi.ffi_js_to_json(
    ffi_create_tags_list(@ffi.ffi_map_to_record(tags, @ffi.js)),
  )
}

///|
/// Diff two tag maps into `{ added, removed, updated, upsert }` JSON payload.
///
/// - **Upstream**: `alchemy/Tags.diffTags`
pub fn diff_tags_json(
  old_tags : Map[String, String],
  new_tags : Map[String, String],
) -> Json {
  @ffi.ffi_js_to_json(
    ffi_diff_tags(
      @ffi.ffi_map_to_record(old_tags, @ffi.js),
      @ffi.ffi_map_to_record(new_tags, @ffi.js),
    ),
  )
}

///|
/// Build Alchemy's standard internal metadata tags (`alchemy::stack`, `alchemy::stage`, `alchemy::id`).
///
/// - **Upstream**: `alchemy/Tags.createInternalTags`
pub fn[R : HasStack + HasStage] create_internal_tags(
  id : String,
) -> @Effect.Effect[Map[String, String], @Effect.NoError, R] {
  let _ : (R) -> @Effect.Provided[StackSpec] = HasStack::stack_cap
  let _ : (R) -> @Effect.Provided[Stage] = HasStage::stage_cap
  let raw : @Effect.Effect[@ffi.Js, @Effect.NoError, R] = @Effect.unsafe_from_js(
    ffi_create_internal_tags(id),
  )
  raw.map(fn(rec) { @ffi.ffi_record_to_map(rec, fn(v) { (v.cast() : String) }) })
}

///|
/// Check whether `tags` carries Alchemy's standard internal tags for `id` in the active stack and stage.
///
/// - **Upstream**: `alchemy/Tags.hasAlchemyTags`
pub fn[R : HasStack + HasStage] has_alchemy_tags(
  id : String,
  tags : Map[String, String],
) -> @Effect.Effect[Bool, @Effect.NoError, R] {
  let _ : (R) -> @Effect.Provided[StackSpec] = HasStack::stack_cap
  let _ : (R) -> @Effect.Provided[Stage] = HasStage::stage_cap
  @Effect.unsafe_from_js(
    ffi_has_alchemy_tags(id, @ffi.ffi_map_to_record(tags, @ffi.js)),
  )
}
