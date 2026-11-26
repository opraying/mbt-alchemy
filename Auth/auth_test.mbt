// Unit tests for opraying/alchemy/Auth.

///|
async test "Auth paths and AuthProvidersLive layer work end-to-end" {
  let root = @Auth.root_dir()
  assert_true(root.length() > 0)
  assert_true(@Auth.profiles_dir_path().has_suffix("profiles"))
  assert_true(@Auth.profile_dir_path("prod").has_suffix("prod"))
  assert_true(
    @Auth.profile_provider_file_path("prod", "AWS").has_suffix("aws.json"),
  )
  assert_true(@Auth.credentials_dir_path().has_suffix("credentials"))
  assert_true(@Auth.profile_credentials_dir_path("prod").has_suffix("prod"))

  let eff : @Effect.Effect[Array[String], @Auth.AuthError, @Effect.NoEnv] = @Auth.auth_providers()
    .map(fn(ap) { ap.provider_names() })
    .provide_layer(@Auth.auth_providers_live())
  let names = @Async.wait(eff)
  assert_eq(names.length(), 0)
}
