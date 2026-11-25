///|
/// @resource "Custom.AssetBucket"
pub(all) struct AssetBucketProps {
  name : String
  /// @key "publicRead"
  public_read : Bool?
  tags : Map[String, String]?
}
