// Tests for Cloudflare Worker runtime overlay (`CfWorkerRequest`, `CfWorkerResponse`, `CfWorkerEnv`, `make_cf_fetch_handler`) and Worker resource props.

///|
async test "CfWorkerFetchHandler handles GET/POST requests and Worker resource accepts typed props" {
  let cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Cloudflare.Worker",
  )
  let seen_props : Array[Json] = []
  let provider = @Cloudflare.Providers::unsafe_from_layer(
    @Alchemy.ProviderTag::succeed_json(
      cls,
      reconcile=fn(input) {
        seen_props.push(input.news_json())
        @Effect.succeed(
          Json::object({
            "workerId": Json::string("w-123"),
            "workerName": Json::string("api-worker"),
            "accountId": Json::string("acct-1"),
            "url": Json::string("https://api-worker.example.workers.dev"),
            "urls": Json::array([
              Json::string("https://api-worker.example.workers.dev"),
            ]),
            "tags": Json::array([]),
            "crons": Json::array([]),
            "durableObjectNamespaces": Json::object({}),
          }),
        )
      },
      delete=fn(_) { @Effect.succeed(()) },
    ),
  )
  let prog : @Effect.Effect[
    String,
    @Effect.NoError,
    @Alchemy.StackEnv[@Cloudflare.Providers],
  ] = @Cloudflare.workers_worker(
    "api",
    name="api-worker",
    main_="./worker.mjs",
    compatibility=Json::object({ "date": Json::string("2025-01-01") }),
    workers_dev=Json::object({ "enabled": Json::boolean(true) }),
  ).map(fn(w) { w.fqn() })
  let stack = @Alchemy.ConfiguredStack::create(
    "cf-worker-runtime-test",
    providers=provider,
    state=@State.in_memory(),
    prog,
  )
  let fqn = @Async.wait(@Engine.deploy(stack, stage="test"))
  assert_eq(fqn, "api")
  assert_eq(seen_props.length(), 1)

  let handler = @Cloudflare.make_cf_fetch_handler(fn(req, env) {
    let app_name = env.get_string("APP_NAME").unwrap_or("default-app")
    if req.pathname() == "/api/echo" && req.method_() == "POST" {
      req
      .json()
      .map(fn(payload) {
        @Cloudflare.CfWorkerResponse::json(
          Json::object({
            "app": Json::string(app_name),
            "q": match req.search_param("q") {
              Some(v) => Json::string(v)
              None => Json::null()
            },
            "payload": payload,
          }),
          status=201,
        )
      })
      .catch_(fn(err) {
        @Effect.succeed(
          @Cloudflare.CfWorkerResponse::json(
            Json::object({ "error": Json::string(err.to_string()) }),
            status=400,
          ),
        )
      })
    } else {
      @Effect.succeed(
        @Cloudflare.CfWorkerResponse::text("hello from " + app_name),
      )
    }
  })
  let env = @Cloudflare.CfWorkerEnv::from_json(
    Json::object({ "APP_NAME": Json::string("mbt-cf-app") }),
  )
  assert_true(env.has_binding("APP_NAME"))
  let get_resp = @Async.wait(
    handler.dispatch(
      @Cloudflare.CfWorkerRequest::from_url("https://example.test/"),
      env~,
    ),
  )
  assert_eq(get_resp.status(), 200)
  let get_body = @Async.wait(get_resp.body_text())
  assert_eq(get_body, "hello from mbt-cf-app")

  let post_req = @Cloudflare.CfWorkerRequest::from_url(
    "https://example.test/api/echo?q=hi",
    method_="POST",
    headers=[("content-type", "application/json")],
    body="{\"ok\":true}",
  )
  let post_resp = @Async.wait(handler.dispatch(post_req, env~))
  assert_eq(post_resp.status(), 201)
  let post_body = @Async.wait(post_resp.body_text())
  assert_true(post_body.contains("\"app\":\"mbt-cf-app\""))
  assert_true(post_body.contains("\"q\":\"hi\""))
  assert_true(post_body.contains("\"ok\":true"))
}

///|
extern "js" fn ffi_test_invoke_scheduled(
  mod_ : @ffi.Js,
  cron : String,
  ts : Double,
  on_wait_until : () -> Unit,
) -> @ffi.Js =
  #| (mod, cron, ts, onWait) => {
  #|   const ctrl = { cron, scheduledTime: ts, noRetry() {} };
  #|   const ctx = {
  #|     waitUntil(p) { onWait(); return p; },
  #|     passThroughOnException() {},
  #|   };
  #|   return mod.scheduled(ctrl, {}, ctx);
  #| }

///|
extern "js" fn ffi_test_invoke_queue(
  mod_ : @ffi.Js,
  queue_name : String,
  msg_body : @ffi.Js,
  on_ack : () -> Unit,
) -> @ffi.Js =
  #| (mod, qname, body, onAck) => {
  #|   const m = { id: "m-1", timestamp: 1700, body, attempts: 1, ack: onAck, retry() {} };
  #|   const batch = { queue: qname, messages: [m], ackAll() {}, retryAll() {} };
  #|   const ctx = { waitUntil() {}, passThroughOnException() {} };
  #|   return mod.queue(batch, {}, ctx);
  #| }

///|
async test "CfWorkerResponse preserves Set-Cookie headers, sanitizes 500 errors, and supports scheduled/queue workers" {
  let multi_resp = @Cloudflare.CfWorkerResponse::text("ok", headers=[
    ("Set-Cookie", "a=1; Path=/"),
    ("Set-Cookie", "b=2; HttpOnly"),
    ("Content-Type", "text/html"),
  ])
  assert_eq(multi_resp.header("content-type"), Some("text/html"))
  assert_eq(multi_resp.set_cookies(), ["a=1; Path=/", "b=2; HttpOnly"])

  let boom_mod = @Cloudflare.make_cf_worker_module(on_fetch=fn(
    _req,
    _env,
    _ctx,
  ) {
    @Effect.die("secret internal token leaked")
  })
  let err_resp = @Async.wait(
    boom_mod.dispatch(
      @Cloudflare.CfWorkerRequest::from_url("https://example.test/fail"),
    ),
  )
  assert_eq(err_resp.status(), 500)
  let err_body = @Async.wait(err_resp.body_text())
  assert_eq(err_body, "{\"error\":\"Internal Server Error\"}")
  assert_false(err_body.contains("secret internal token leaked"))

  let mut saw_cron = ""
  let mut saw_wait = false
  let mut saw_queue = ""
  let mut saw_ack = false
  let full_mod = @Cloudflare.make_cf_worker_module(
    on_fetch=fn(_req, _env, ctx) {
      ctx.pass_through_on_exception()
      ctx.wait_until(@Effect.sync(fn() { saw_wait = true }))
      @Effect.succeed(@Cloudflare.CfWorkerResponse::text("ready"))
    },
    on_scheduled=fn(ctrl, _env, ctx) {
      saw_cron = ctrl.cron() + "@" + ctrl.scheduled_time().to_int().to_string()
      ctrl.no_retry()
      ctx.wait_until(@Effect.sync(fn() { saw_wait = true }))
      @Effect.succeed(())
    },
    on_queue=fn(batch, _env, _ctx) {
      let msgs = batch.messages()
      saw_queue = batch.queue() +
        ":" +
        msgs[0].id() +
        "#" +
        msgs[0].attempts().to_string()
      msgs[0].ack()
      @Effect.succeed(())
    },
  )
  let eff_sched : @Effect.Effect[
    @Effect.EffectPromiseResult,
    @Alchemy.AlchemyError,
    @Effect.NoEnv,
  ] = @Effect.promise(fn(_sig) {
    ffi_test_invoke_scheduled(@ffi.js(full_mod), "*/5 * * * *", 42.0, fn() {
      saw_wait = true
    }).cast()
  })
  let _ = @Async.wait(eff_sched)
  assert_eq(saw_cron, "*/5 * * * *@42")
  assert_true(saw_wait)
  let eff_queue : @Effect.Effect[
    @Effect.EffectPromiseResult,
    @Alchemy.AlchemyError,
    @Effect.NoEnv,
  ] = @Effect.promise(fn(_sig) {
    ffi_test_invoke_queue(
      @ffi.js(full_mod),
      "jobs",
      @ffi.ffi_json_to_js(Json::object({ "ok": Json::boolean(true) })),
      fn() { saw_ack = true },
    ).cast()
  })
  let _ = @Async.wait(eff_queue)
  assert_eq(saw_queue, "jobs:m-1#1")
  assert_true(saw_ack)
}

///|
extern "js" fn ffi_test_mock_assets_and_do_env() -> @Cloudflare.CfWorkerEnv =
  #| () => ({
  #|   ASSETS: {
  #|     async fetch(_req) {
  #|       return new Response("console.log(1);", {
  #|         status: 200,
  #|         headers: { "content-type": "application/octet-stream" },
  #|       });
  #|     },
  #|   },
  #|   WORKBENCH_OBJECT: {
  #|     idFromName(name) { return "id:" + name; },
  #|     get(id) {
  #|       return {
  #|         async fetch(req) {
  #|           const u = new URL(req.url);
  #|           return new Response(id + ":" + u.pathname, { status: 200 });
  #|         },
  #|       };
  #|     },
  #|   },
  #| })

///|
async test "Cloudflare WorkerEnv builder, fetch_assets MIME normalization, and fetch_durable_object_by_name" {
  let wenv = @Cloudflare.WorkerEnv::make()
    .durable_object_sqlite("WORKBENCH_OBJECT", "WorkbenchStateObject")
    .var_("APP_STAGE", "test")
    .secret("API_TOKEN", "s3cr3t")
  let _as_input : @Alchemy.Input[Json] = @Alchemy.JsonInput::json_input(wenv)

  let env = ffi_test_mock_assets_and_do_env()
  let asset_resp = @Async.wait(
    env.fetch_assets(
      @Cloudflare.CfWorkerRequest::from_url("https://example.test/app.js"),
    ),
  )
  assert_eq(asset_resp.status(), 200)
  assert_eq(
    asset_resp.header("content-type"),
    Some("application/javascript; charset=utf-8"),
  )

  let do_resp = @Async.wait(
    env.fetch_durable_object_by_name(
      "WORKBENCH_OBJECT",
      "default",
      @Cloudflare.CfWorkerRequest::from_url(
        "https://example.test/rpc/",
        method_="POST",
      ),
      rewrite_pathname="/rpc",
    ),
  )
  assert_eq(do_resp.status(), 200)
  assert_eq(@Async.wait(do_resp.body_text()), "id:default:/rpc")

  let missing_resp = @Async.wait(
    env.fetch_durable_object_by_name(
      "NO_SUCH_DO",
      "default",
      @Cloudflare.CfWorkerRequest::from_url("https://example.test/x"),
    ),
  )
  assert_eq(missing_resp.status(), 500)
}
