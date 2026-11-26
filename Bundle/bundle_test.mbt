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
      ),
    )
    Ok(out)
  } catch {
    e => Err(e)
  }
  assert_true(res is Err(_))
}
