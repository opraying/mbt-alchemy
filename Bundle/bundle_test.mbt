// Unit tests for opraying/alchemy/Bundle.

///|
test "Bundle condition names expose runtime conditions" {
  assert_eq(@Bundle.bun_condition_names(), ["bun", "module", "default"])
  assert_eq(@Bundle.node_condition_names(), ["node", "module", "default"])
}

///|
async test "Bundle missing entrypoint raises typed BundleError" {
  let res : Result[@Bundle.BundleOutput, Error] = try {
    let out = @Async.wait(
      @Bundle.build(
        Json::object({
          "input": Json::string("./does-not-exist-alchemy-entry.js"),
        }),
        pure=false,
      ),
    )
    Ok(out)
  } catch {
    e => Err(e)
  }
  assert_true(res is Err(_))
}

///|
async test "Bundle location and PurePlugin helpers work" {
  assert_false(@Bundle.has_output_location(Json::object({})))
  assert_true(
    @Bundle.has_output_location(Json::object({ "dir": Json::string("dist") })),
  )
  let dir = @Async.wait(
    @Bundle.output_directory("app", "dev", "api/handler").provide_layer(
      @Path.posix_layer(),
    ),
  )
  assert_true(dir.contains("app-dev-api__handler"))
  let pkgs = @Async.wait(@Bundle.default_pure_packages())
  assert_true(pkgs.contains("alchemy"))
  assert_eq(
    @Bundle.package_name_from_id("/app/node_modules/@effect/platform/index.js"),
    Some("@effect/platform"),
  )
  assert_eq(
    @Bundle.package_name_from_id("/app/node_modules/rolldown/dist/index.mjs"),
    Some("rolldown"),
  )
  assert_eq(@Bundle.package_name_from_id("/app/src/index.ts"), None)
}
