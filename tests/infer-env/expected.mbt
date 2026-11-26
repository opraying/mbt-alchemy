///|
/// Needs Db and Log, declares nothing.
fn[R : HasLog + HasDb] level1(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  @Effect.gen(g => {
    log("hi").bind(g)
    f1(x).bind(g) + db().bind(g).n
  })
}

///|
/// Declares one of the two.
fn[R : HasLog + HasDb] level2(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  level1(x).map(fn(n) { n + 1 })
}

///|
/// A multi-line parameter list, two calls deep.
pub fn[A, R : HasDb + HasLog] level3(
  a : A,
  x : Int32,
) -> @Effect.Effect[A, E1, R] {
  level2(x).flat_map(fn(n) { level1(n) }).map(fn(_) { a })
}

///|
/// Uses `@Alchemy.stack_name()` without declaring `HasStack`.
fn[R : @Alchemy.HasStack] needs_alchemy_stack() -> @Effect.Effect[
  String,
  @Effect.NoError,
  R,
] {
  @Alchemy.stack_name()
}

///|
/// A capability of another package (`@Effect.HasScope`).
fn[R : @Effect.HasScope] resource() -> @Effect.Effect[Int32, E1, R] {
  @Effect.acquire_release(f1(1), fn(_) { @Effect.succeed(()) })
}

///|
/// Declares what it does not use (`--prune`).
fn[R] pure_(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  f1(x)
}

///|
/// An environment struct missing `log` (`--structs`).
struct Small {
  db : @Effect.Provided[Db]
  log : @Effect.Provided[Log]
}

///|
impl HasLog for Small with fn log_cap(self) {
  self.log
}

///|
impl HasDb for Small with fn db_cap(self) {
  self.db
}

///|
fn concrete() -> @Effect.Effect[Int32, E1, Small] {
  both(1)
}

///|
/// Struct missing `stack : @Effect.Provided[@Alchemy.StackSpec]`.
struct MinimalEnv {
  state : @Effect.Provided[@State.State]
  stack : @Effect.Provided[@Alchemy.StackSpec]
}

///|
impl @Alchemy.HasStack for MinimalEnv with fn stack_cap(self) {
  self.stack
}

///|
impl @State.HasState for MinimalEnv with fn state_cap(self) {
  self.state
}

///|
fn concrete_stack_read() -> @Effect.Effect[String, @Effect.NoError, MinimalEnv] {
  stack_only()
}
