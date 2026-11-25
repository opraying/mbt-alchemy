///|
/// @schema
pub(all) struct StackConfig {
  name : String
  /// @schema.key "stageName"
  stage_name : String
  retries : Int?
}

///|
/// @schema
pub(all) enum DeployEvent {
  Planned(count~ : Int)
  Deployed(fqn~ : String)
  Destroyed
}
