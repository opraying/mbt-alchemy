// expect: error 4018 does not implement trait @opraying/alchemy/Auth.HasAuthProviders

///|
fn case_err() -> @Effect.Effect[
  @Auth.AuthProviders,
  @Effect.NoError,
  @Effect.NoEnv,
] {
  @Auth.auth_providers()
}
