///|
suberror E1 {
  A1
}

///|
suberror E2 {
  A2
}

///|
struct Db {
  n : Int32
}

///|
struct Log {
  lines : Array[String]
}

///|
impl @Effect.ServiceTag for Db with fn service_id() {
  "inference/Db"
}

///|
impl @Effect.ServiceTag for Log with fn service_id() {
  "inference/Log"
}

///|
trait HasDb {
  fn db_cap(Self) -> @Effect.Provided[Db]
}

///|
trait HasLog {
  fn log_cap(Self) -> @Effect.Provided[Log]
}

///|
fn[R : HasDb, E] db() -> @Effect.Effect[Db, E, R] {
  @Effect.service(HasDb::db_cap)
}

///|
fn[R : HasLog, E] log(s : String) -> @Effect.Effect[Unit, E, R] {
  @Effect.service(HasLog::log_cap).map(fn(l) { l.lines.push(s) })
}

///|
struct AppDeps {
  db : @Effect.Provided[Db]
  log : @Effect.Provided[Log]
}

///|
impl HasDb for AppDeps with fn db_cap(self) {
  self.db
}

///|
impl HasLog for AppDeps with fn log_cap(self) {
  self.log
}

///|
fn[R] f1(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  if x > 0 {
    @Effect.succeed(x)
  } else {
    @Effect.fail(A1)
  }
}

///|
fn[R] f2(x : Int32) -> @Effect.Effect[String, E2, R] {
  if x > 0 {
    @Effect.succeed("s")
  } else {
    @Effect.fail(A2)
  }
}

///|
fn[R : HasDb + HasLog] both(x : Int32) -> @Effect.Effect[Int32, E1, R] {
  @Effect.gen(g => {
    log("call").bind(g)
    let _d = db().bind(g)
    f1(x).bind(g)
  })
}

///|
fn[R : @Alchemy.HasStack] stack_only() -> @Effect.Effect[
  String,
  @Effect.NoError,
  R,
] {
  @Alchemy.stack_name()
}
