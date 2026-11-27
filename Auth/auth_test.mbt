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

///|
async test "Auth paths, hints, env, and profile validation helpers work" {
  assert_true(@Auth.config_file_path().has_suffix("profiles.json"))
  assert_true(
    @Auth.profile_state_stores_dir_path("dev").has_suffix("state-stores"),
  )
  assert_true(@Auth.credentials_file_path("dev", "aws").has_suffix("aws.json"))
  assert_true(@Auth.refresh_hint("aws", "dev").contains("refresh"))
  assert_true(@Auth.reconfigure_hint("aws", "dev").contains("reconfigure"))
  let ok_name = @Async.wait(@Auth.validate_profile_name("prod-01"))
  assert_eq(ok_name, "prod-01")
  let bad = try {
    let _ = @Async.wait(@Auth.validate_profile_name("-bad"))
    false
  } catch {
    _ => true
  }
  assert_true(bad)
  let missing = @Async.wait(@Auth.get_env("MBT_ALCHEMY_UNSET_ENV_VAR_XYZ"))
  assert_eq(missing, None)
  let failed_req = try {
    let _ = @Async.wait(@Auth.get_env_required("MBT_ALCHEMY_UNSET_ENV_VAR_XYZ"))
    false
  } catch {
    _ => true
  }
  assert_true(failed_req)
}
