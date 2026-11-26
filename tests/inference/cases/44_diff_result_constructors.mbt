// expect: ok

///|
fn case_ok() -> @Alchemy.DiffAction {
  if @Alchemy.deep_equal_json(Json::null(), Json::null()) {
    @Alchemy.DiffAction::Noop(stables=[])
  } else {
    @Alchemy.DiffAction::Replace(delete_first=true)
  }
}
