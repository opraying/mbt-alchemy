// expect: ok

///|
fn case_ok() -> @Effect.Layer[
  @Effect.Provided[@Auth.AuthProviders],
  @Auth.AuthError,
  @Effect.NoEnv,
] {
  @Auth.auth_providers_live()
}
