/// - **Overlay**: builder-values — Cloudflare Workers Fetch/Env runtime wrappers and Effect handler adapters for bundled Worker entrypoints.

///|
/// Incoming Web Fetch `Request` passed to a Cloudflare Worker handler.
///
/// - **Upstream**: `@cloudflare/workers-types.Request`
#external
pub type CfWorkerRequest

///|
/// Outgoing Web Fetch `Response` returned from a Cloudflare Worker handler.
///
/// - **Upstream**: `@cloudflare/workers-types.Response`
#external
pub type CfWorkerResponse

///|
/// Cloudflare Worker bindings environment object (`env`) passed to handlers.
///
/// - **Upstream**: `@alchemy.run/cloudflare.WorkerEnvironment`
#external
pub type CfWorkerEnv

///|
/// Cloudflare Workers module export handler (`{ fetch, scheduled?, queue? }`).
///
/// - **Upstream**: `@cloudflare/workers-types.ExportedHandler`
#external
pub type CfWorkerFetchHandler

///|
/// Cloudflare Workers execution context (`ctx.waitUntil`, `ctx.passThroughOnException`).
///
/// - **Extension**: Cloudflare Workers `ExecutionContext` handle.
#external
pub type CfExecutionContext

///|
/// Cloudflare Workers cron trigger event (`controller.cron`, `scheduledTime`, `noRetry`).
///
/// - **Extension**: Cloudflare Workers `ScheduledController` handle.
#external
pub type CfScheduledController

///|
/// Cloudflare Workers queue batch delivered to a `queue(batch, env, ctx)` consumer.
///
/// - **Extension**: Cloudflare Workers `MessageBatch` handle.
#external
pub type CfMessageBatch

///|
/// Single message inside a Cloudflare Workers `CfMessageBatch`.
///
/// - **Extension**: Cloudflare Workers `Message` handle.
#external
pub type CfQueueMessage

///|
extern "js" fn ffi_cf_req_from_url(
  url : String,
  method_ : String,
  header_keys : FixedArray[String],
  header_vals : FixedArray[String],
  body : @ffi.Js,
) -> @ffi.Js =
  #| (url, method, hKeys, hVals, body) => {
  #|   const headers = new Headers();
  #|   for (let i = 0; i < hKeys.length; i++) headers.append(hKeys[i], hVals[i]);
  #|   const init = { method, headers };
  #|   if (body !== undefined && method !== "GET" && method !== "HEAD") init.body = body;
  #|   return new Request(url, init);
  #| }

///|
extern "js" fn ffi_cf_req_method(req : @ffi.Js) -> String =
  #| (req) => String(req?.method ?? "GET")

///|
extern "js" fn ffi_cf_req_url(req : @ffi.Js) -> String =
  #| (req) => String(req?.url ?? "http://localhost/")

///|
extern "js" fn ffi_cf_req_pathname(req : @ffi.Js) -> String =
  #| (req) => new URL(req?.url ?? "http://localhost/").pathname

///|
extern "js" fn ffi_cf_req_search_param(req : @ffi.Js, name : String) -> @ffi.Js =
  #| (req, name) => {
  #|   const v = new URL(req?.url ?? "http://localhost/").searchParams.get(name);
  #|   return v === null ? undefined : v;
  #| }

///|
extern "js" fn ffi_cf_req_header(req : @ffi.Js, name : String) -> @ffi.Js =
  #| (req, name) => {
  #|   const v = req?.headers?.get?.(name);
  #|   return v == null ? undefined : v;
  #| }

///|
#module("effect/Effect")
extern "js" fn ffi_cf_effect_try_promise(options : @ffi.Js) -> @ffi.Js = "tryPromise"

///|
extern "js" fn ffi_cf_try_promise_opts(thunk : () -> @ffi.Js) -> @ffi.Js =
  #| (thunk) => ({ try: thunk, catch: (e) => e })

///|
extern "js" fn ffi_cf_req_text_promise(req : @ffi.Js) -> @ffi.Js =
  #| (req) => req.text()

///|
extern "js" fn ffi_cf_req_json_promise(req : @ffi.Js) -> @ffi.Js =
  #| (req) => req.json()

///|
extern "js" fn ffi_cf_resp_make(
  body : String,
  status : Double,
  default_ct : String,
  header_keys : FixedArray[String],
  header_vals : FixedArray[String],
) -> @ffi.Js =
  #| (body, status, defaultCt, hKeys, hVals) => {
  #|   const headers = new Headers();
  #|   if (defaultCt) headers.set("content-type", defaultCt);
  #|   for (let i = 0; i < hKeys.length; i++) {
  #|     const k = hKeys[i];
  #|     if (String(k).toLowerCase() === "content-type") headers.set(k, hVals[i]);
  #|     else headers.append(k, hVals[i]);
  #|   }
  #|   return new Response(body, { status, headers });
  #| }

///|
extern "js" fn ffi_cf_resp_redirect(url : String, status : Double) -> @ffi.Js =
  #| (url, status) => Response.redirect(url, status)

///|
extern "js" fn ffi_cf_resp_status(resp : @ffi.Js) -> Double =
  #| (resp) => Number(resp?.status ?? 200)

///|
extern "js" fn ffi_cf_resp_header(resp : @ffi.Js, name : String) -> @ffi.Js =
  #| (resp, name) => {
  #|   const v = resp?.headers?.get?.(name);
  #|   return v == null ? undefined : v;
  #| }

///|
extern "js" fn ffi_cf_resp_text_promise(resp : @ffi.Js) -> @ffi.Js =
  #| (resp) => resp.text()

///|
extern "js" fn ffi_cf_env_get_string(env : @ffi.Js, key : String) -> @ffi.Js =
  #| (env, key) => {
  #|   const v = env?.[key];
  #|   return typeof v === "string" ? v : undefined;
  #| }

///|
extern "js" fn ffi_cf_env_has(env : @ffi.Js, key : String) -> Bool =
  #| (env, key) => env != null && env[key] !== undefined && env[key] !== null

///|
extern "js" fn ffi_cf_env_get(env : @ffi.Js, key : String) -> @ffi.Js =
  #| (env, key) => env?.[key]

///|
extern "js" fn ffi_cf_make_worker_module(
  on_fetch : (@ffi.Js, @ffi.Js, @ffi.Js) -> @ffi.Js,
  on_scheduled : @ffi.Js,
  on_queue : @ffi.Js,
) -> @ffi.Js =
  #| (onFetch, onScheduled, onQueue) => {
  #|   const effModP = import("effect/Effect");
  #|   const mod = {
  #|     async fetch(request, env, ctx) {
  #|       const Eff = await effModP;
  #|       try {
  #|         return await Eff.runPromise(onFetch(request, env, ctx));
  #|       } catch (err) {
  #|         console.error("mbt-alchemy worker fetch error:", err);
  #|         return new Response(JSON.stringify({ error: "Internal Server Error" }), {
  #|           status: 500,
  #|           headers: { "content-type": "application/json; charset=utf-8" },
  #|         });
  #|       }
  #|     },
  #|   };
  #|   if (onScheduled !== undefined) {
  #|     mod.scheduled = async (controller, env, ctx) => {
  #|       const Eff = await effModP;
  #|       await Eff.runPromise(onScheduled(controller, env, ctx));
  #|     };
  #|   }
  #|   if (onQueue !== undefined) {
  #|     mod.queue = async (batch, env, ctx) => {
  #|       const Eff = await effModP;
  #|       await Eff.runPromise(onQueue(batch, env, ctx));
  #|     };
  #|   }
  #|   return mod;
  #| }

///|
extern "js" fn ffi_cf_dispatch_fetch(
  handler : @ffi.Js,
  request : @ffi.Js,
  env : @ffi.Js,
  ctx : @ffi.Js,
) -> @ffi.Js =
  #| (h, req, env, ctx) => h.fetch(req, env, ctx)

///|
extern "js" fn ffi_cf_resp_get_set_cookie(resp : @ffi.Js) -> FixedArray[String] =
  #| (resp) => typeof resp?.headers?.getSetCookie === "function" ? resp.headers.getSetCookie() : []

///|
extern "js" fn ffi_cf_ctx_wait_until(ctx : @ffi.Js, eff : @ffi.Js) -> Unit =
  #| (ctx, eff) => {
  #|   const p = import("effect/Effect").then((Eff) => Eff.runPromise(eff));
  #|   if (ctx && typeof ctx.waitUntil === "function") ctx.waitUntil(p);
  #| }

///|
extern "js" fn ffi_cf_ctx_pass_through(ctx : @ffi.Js) -> Unit =
  #| (ctx) => { if (ctx && typeof ctx.passThroughOnException === "function") ctx.passThroughOnException(); }

///|
extern "js" fn ffi_cf_sched_cron(ctrl : @ffi.Js) -> String =
  #| (c) => String(c?.cron ?? "")

///|
extern "js" fn ffi_cf_sched_time(ctrl : @ffi.Js) -> Double =
  #| (c) => Number(c?.scheduledTime ?? 0)

///|
extern "js" fn ffi_cf_sched_no_retry(ctrl : @ffi.Js) -> Unit =
  #| (c) => { if (c && typeof c.noRetry === "function") c.noRetry(); }

///|
extern "js" fn ffi_cf_batch_queue(batch : @ffi.Js) -> String =
  #| (b) => String(b?.queue ?? "")

///|
extern "js" fn ffi_cf_batch_messages(batch : @ffi.Js) -> FixedArray[@ffi.Js] =
  #| (b) => Array.isArray(b?.messages) ? Array.from(b.messages) : []

///|
extern "js" fn ffi_cf_batch_ack_all(batch : @ffi.Js) -> Unit =
  #| (b) => { if (b && typeof b.ackAll === "function") b.ackAll(); }

///|
extern "js" fn ffi_cf_batch_retry_all(batch : @ffi.Js) -> Unit =
  #| (b) => { if (b && typeof b.retryAll === "function") b.retryAll(); }

///|
extern "js" fn ffi_cf_msg_id(msg : @ffi.Js) -> String =
  #| (m) => String(m?.id ?? "")

///|
extern "js" fn ffi_cf_msg_timestamp(msg : @ffi.Js) -> Double =
  #| (m) => Number(m?.timestamp instanceof Date ? m.timestamp.getTime() : (m?.timestamp ?? 0))

///|
extern "js" fn ffi_cf_msg_body(msg : @ffi.Js) -> @ffi.Js =
  #| (m) => m?.body ?? null

///|
extern "js" fn ffi_cf_msg_attempts(msg : @ffi.Js) -> Double =
  #| (m) => Number(m?.attempts ?? 0)

///|
extern "js" fn ffi_cf_msg_ack(msg : @ffi.Js) -> Unit =
  #| (m) => { if (m && typeof m.ack === "function") m.ack(); }

///|
extern "js" fn ffi_cf_msg_retry(msg : @ffi.Js) -> Unit =
  #| (m) => { if (m && typeof m.retry === "function") m.retry(); }

///|
extern "js" fn ffi_cf_install_global(
  global_key : String,
  handler : @ffi.Js,
) -> Unit =
  #| (key, handler) => { globalThis[key] = handler; }

///|
fn split_header_pairs(
  headers : ArrayView[(String, String)]?,
) -> (FixedArray[String], FixedArray[String]) {
  match headers {
    None => ([], [])
    Some(hs) => {
      let keys = FixedArray::makei(hs.length(), fn(i) { hs[i].0 })
      let vals = FixedArray::makei(hs.length(), fn(i) { hs[i].1 })
      (keys, vals)
    }
  }
}

///|
/// Construct a Web Fetch `CfWorkerRequest` (useful for unit tests and in-process Worker calls).
///
/// - **Extension**: Web Fetch `Request` builder over `@cloudflare/workers-types.Request`.
pub fn CfWorkerRequest::from_url(
  url : String,
  method_~ : String = "GET",
  headers? : ArrayView[(String, String)],
  body? : String,
) -> CfWorkerRequest {
  let (hk, hv) = split_header_pairs(headers)
  let raw_body = match body {
    Some(b) => @ffi.js(b)
    None => @ffi.ffi_undefined()
  }
  ffi_cf_req_from_url(url, method_, hk, hv, raw_body).cast()
}

///|
/// Return the HTTP method of the Worker request (e.g. `"GET"`, `"POST"`).
///
/// - **Extension**: typed getter for `request.method`.
pub fn CfWorkerRequest::method_(self : CfWorkerRequest) -> String {
  ffi_cf_req_method(@ffi.js(self))
}

///|
/// Return the full URL string of the Worker request.
///
/// - **Extension**: typed getter for `request.url`.
pub fn CfWorkerRequest::url(self : CfWorkerRequest) -> String {
  ffi_cf_req_url(@ffi.js(self))
}

///|
/// Return the URL pathname of the Worker request (e.g. `"/api/health"`).
///
/// - **Extension**: pathname parser for `request.url`.
pub fn CfWorkerRequest::pathname(self : CfWorkerRequest) -> String {
  ffi_cf_req_pathname(@ffi.js(self))
}

///|
/// Read a query parameter from the request URL (`None` if absent).
///
/// - **Extension**: query parameter helper for `request.url`.
pub fn CfWorkerRequest::search_param(
  self : CfWorkerRequest,
  name : String,
) -> String? {
  @ffi.ffi_to_opt_string(ffi_cf_req_search_param(@ffi.js(self), name))
}

///|
/// Read a request header value by name (`None` if absent).
///
/// - **Extension**: typed helper for `request.headers.get(name)`.
pub fn CfWorkerRequest::header(
  self : CfWorkerRequest,
  name : String,
) -> String? {
  @ffi.ffi_to_opt_string(ffi_cf_req_header(@ffi.js(self), name))
}

///|
/// Read the request body as UTF-8 text inside an `Effect`.
///
/// - **Extension**: Effectful `request.text()` decoder.
pub fn[R] CfWorkerRequest::text(
  self : CfWorkerRequest,
) -> @Effect.Effect[String, @Alchemy.AlchemyError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_cf_effect_try_promise(
      ffi_cf_try_promise_opts(fn() { ffi_cf_req_text_promise(@ffi.js(self)) }),
    ),
  )
  @Alchemy.decode_alchemy_error(raw).map(@ffi.ffi_to_string)
}

///|
/// Parse the request body as MoonBit `Json` inside an `Effect`.
///
/// - **Extension**: Effectful `request.json()` decoder.
pub fn[R] CfWorkerRequest::json(
  self : CfWorkerRequest,
) -> @Effect.Effect[Json, @Alchemy.AlchemyError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_cf_effect_try_promise(
      ffi_cf_try_promise_opts(fn() { ffi_cf_req_json_promise(@ffi.js(self)) }),
    ),
  )
  @Alchemy.decode_alchemy_error(raw).map(@ffi.ffi_js_to_json)
}

///|
/// Construct a `text/plain` `CfWorkerResponse`.
///
/// - **Extension**: plain-text Web Fetch `Response` constructor.
pub fn CfWorkerResponse::text(
  body : String,
  status~ : Int32 = 200,
  headers? : ArrayView[(String, String)],
) -> CfWorkerResponse {
  let (hk, hv) = split_header_pairs(headers)
  ffi_cf_resp_make(
    body,
    status.to_double(),
    "text/plain; charset=utf-8",
    hk,
    hv,
  ).cast()
}

///|
/// Construct an `text/html` `CfWorkerResponse`.
///
/// - **Extension**: HTML Web Fetch `Response` constructor.
pub fn CfWorkerResponse::html(
  body : String,
  status~ : Int32 = 200,
  headers? : ArrayView[(String, String)],
) -> CfWorkerResponse {
  let (hk, hv) = split_header_pairs(headers)
  ffi_cf_resp_make(body, status.to_double(), "text/html; charset=utf-8", hk, hv).cast()
}

///|
/// Construct an `application/json` `CfWorkerResponse`.
///
/// - **Extension**: JSON Web Fetch `Response` constructor.
pub fn CfWorkerResponse::json(
  body : Json,
  status~ : Int32 = 200,
  headers? : ArrayView[(String, String)],
) -> CfWorkerResponse {
  let (hk, hv) = split_header_pairs(headers)
  ffi_cf_resp_make(
    body.stringify(),
    status.to_double(),
    "application/json; charset=utf-8",
    hk,
    hv,
  ).cast()
}

///|
/// Construct an HTTP redirect `CfWorkerResponse`.
///
/// - **Extension**: Web Fetch `Response.redirect` constructor.
pub fn CfWorkerResponse::redirect(
  url : String,
  status~ : Int32 = 302,
) -> CfWorkerResponse {
  ffi_cf_resp_redirect(url, status.to_double()).cast()
}

///|
/// Return the HTTP status code of the `CfWorkerResponse`.
///
/// - **Extension**: typed getter for `response.status`.
pub fn CfWorkerResponse::status(self : CfWorkerResponse) -> Int32 {
  ffi_cf_resp_status(@ffi.js(self)).to_int()
}

///|
/// Read a header value from the `CfWorkerResponse` (`None` if absent).
///
/// - **Extension**: typed helper for `response.headers.get(name)`.
pub fn CfWorkerResponse::header(
  self : CfWorkerResponse,
  name : String,
) -> String? {
  @ffi.ffi_to_opt_string(ffi_cf_resp_header(@ffi.js(self), name))
}

///|
/// Return all `Set-Cookie` header values preserved on this `CfWorkerResponse`.
///
/// - **Extension**: multi-header accessor for `response.headers.getSetCookie()`.
pub fn CfWorkerResponse::set_cookies(self : CfWorkerResponse) -> Array[String] {
  Array::from_fixed_array(ffi_cf_resp_get_set_cookie(@ffi.js(self)))
}

///|
/// Read the `CfWorkerResponse` body as UTF-8 text inside an `Effect`.
///
/// - **Extension**: Effectful `response.text()` helper for Worker testing.
pub fn[R] CfWorkerResponse::body_text(
  self : CfWorkerResponse,
) -> @Effect.Effect[String, @Alchemy.AlchemyError, R] {
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_cf_effect_try_promise(
      ffi_cf_try_promise_opts(fn() { ffi_cf_resp_text_promise(@ffi.js(self)) }),
    ),
  )
  @Alchemy.decode_alchemy_error(raw).map(@ffi.ffi_to_string)
}

///|
/// Wrap a MoonBit `Json` object as a synthetic `CfWorkerEnv` for local unit testing.
///
/// - **Extension**: synthetic Cloudflare Worker `env` constructor.
pub fn CfWorkerEnv::from_json(env : Json) -> CfWorkerEnv {
  @ffi.ffi_json_to_js(env).cast()
}

///|
/// Read a string environment variable from `CfWorkerEnv` (`None` if absent or non-string).
///
/// - **Extension**: string variable getter on Cloudflare Worker `env`.
pub fn CfWorkerEnv::get_string(self : CfWorkerEnv, key : String) -> String? {
  @ffi.ffi_to_opt_string(ffi_cf_env_get_string(@ffi.js(self), key))
}

///|
/// Return `true` when `key` is defined and non-null on `CfWorkerEnv`.
///
/// - **Extension**: binding presence predicate on Cloudflare Worker `env`.
pub fn CfWorkerEnv::has_binding(self : CfWorkerEnv, key : String) -> Bool {
  ffi_cf_env_has(@ffi.js(self), key)
}

///|
/// Read a JSON-compatible binding value from `CfWorkerEnv` (`None` if absent).
///
/// - **Extension**: JSON binding decoder on Cloudflare Worker `env`.
pub fn CfWorkerEnv::binding_json(self : CfWorkerEnv, key : String) -> Json? {
  let raw = ffi_cf_env_get(@ffi.js(self), key)
  if @ffi.ffi_is_nullish(raw) {
    None
  } else {
    Some(@ffi.ffi_js_to_json(raw))
  }
}

///|
/// Access an unchecked typed binding handle (e.g. a Durable Object namespace or D1 database) from
/// `CfWorkerEnv` by binding name (`None` if absent). Callers are responsible for matching `B`.
///
/// - **Extension**: unchecked generic binding accessor on Cloudflare Worker `env`.
pub fn[B] CfWorkerEnv::unsafe_raw_binding(
  self : CfWorkerEnv,
  key : String,
) -> B? {
  let raw = ffi_cf_env_get(@ffi.js(self), key)
  if @ffi.ffi_is_nullish(raw) {
    None
  } else {
    Some(raw.cast())
  }
}

///|
/// Schedule background work via `ctx.waitUntil(Effect.runPromise(eff))`.
///
/// - **Extension**: `ExecutionContext.waitUntil` Effect adapter.
pub fn CfExecutionContext::wait_until(
  self : CfExecutionContext,
  eff : @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv],
) -> Unit {
  ffi_cf_ctx_wait_until(@ffi.js(self), @ffi.js(eff))
}

///|
/// Enable `ctx.passThroughOnException()` so Worker exceptions fall through to origin.
///
/// - **Extension**: `ExecutionContext.passThroughOnException` binding.
pub fn CfExecutionContext::pass_through_on_exception(
  self : CfExecutionContext,
) -> Unit {
  ffi_cf_ctx_pass_through(@ffi.js(self))
}

///|
/// Return the cron expression string that triggered this scheduled execution.
///
/// - **Extension**: `ScheduledController.cron` accessor.
pub fn CfScheduledController::cron(self : CfScheduledController) -> String {
  ffi_cf_sched_cron(@ffi.js(self))
}

///|
/// Return the scheduled Unix epoch timestamp in milliseconds.
///
/// - **Extension**: `ScheduledController.scheduledTime` accessor.
pub fn CfScheduledController::scheduled_time(
  self : CfScheduledController,
) -> Double {
  ffi_cf_sched_time(@ffi.js(self))
}

///|
/// Mark this cron execution not to be retried automatically on failure.
///
/// - **Extension**: `ScheduledController.noRetry()` binding.
pub fn CfScheduledController::no_retry(self : CfScheduledController) -> Unit {
  ffi_cf_sched_no_retry(@ffi.js(self))
}

///|
/// Return the source queue name for this `CfMessageBatch`.
///
/// - **Extension**: `MessageBatch.queue` accessor.
pub fn CfMessageBatch::queue(self : CfMessageBatch) -> String {
  ffi_cf_batch_queue(@ffi.js(self))
}

///|
/// Return all `CfQueueMessage` items in this batch.
///
/// - **Extension**: `MessageBatch.messages` accessor.
pub fn CfMessageBatch::messages(self : CfMessageBatch) -> Array[CfQueueMessage] {
  Array::from_fixed_array(ffi_cf_batch_messages(@ffi.js(self))).map(fn(m) {
    m.cast()
  })
}

///|
/// Acknowledge all messages in the batch.
///
/// - **Extension**: `MessageBatch.ackAll()` binding.
pub fn CfMessageBatch::ack_all(self : CfMessageBatch) -> Unit {
  ffi_cf_batch_ack_all(@ffi.js(self))
}

///|
/// Retry all unacknowledged messages in the batch.
///
/// - **Extension**: `MessageBatch.retryAll()` binding.
pub fn CfMessageBatch::retry_all(self : CfMessageBatch) -> Unit {
  ffi_cf_batch_retry_all(@ffi.js(self))
}

///|
/// Return the queue message identifier.
///
/// - **Extension**: `Message.id` accessor.
pub fn CfQueueMessage::id(self : CfQueueMessage) -> String {
  ffi_cf_msg_id(@ffi.js(self))
}

///|
/// Return the message enqueued timestamp in epoch milliseconds.
///
/// - **Extension**: `Message.timestamp` accessor.
pub fn CfQueueMessage::timestamp(self : CfQueueMessage) -> Double {
  ffi_cf_msg_timestamp(@ffi.js(self))
}

///|
/// Decode the queue message body as MoonBit `Json`.
///
/// - **Extension**: `Message.body` accessor.
pub fn CfQueueMessage::body(self : CfQueueMessage) -> Json {
  @ffi.ffi_js_to_json(ffi_cf_msg_body(@ffi.js(self)))
}

///|
/// Return the delivery attempt count for this queue message.
///
/// - **Extension**: `Message.attempts` accessor.
pub fn CfQueueMessage::attempts(self : CfQueueMessage) -> Int32 {
  ffi_cf_msg_attempts(@ffi.js(self)).to_int()
}

///|
/// Acknowledge this single queue message.
///
/// - **Extension**: `Message.ack()` binding.
pub fn CfQueueMessage::ack(self : CfQueueMessage) -> Unit {
  ffi_cf_msg_ack(@ffi.js(self))
}

///|
/// Request retry for this single queue message.
///
/// - **Extension**: `Message.retry()` binding.
pub fn CfQueueMessage::retry(self : CfQueueMessage) -> Unit {
  ffi_cf_msg_retry(@ffi.js(self))
}

///|
/// Build an ES module default-export Cloudflare Worker (`{ fetch, scheduled?, queue? }`)
/// receiving `(request, env, ctx)` / `CfScheduledController` / `CfMessageBatch`.
///
/// - **Extension**: Cloudflare Workers full `ExportedHandler` builder over MoonBit `Effect`s.
pub fn make_cf_worker_module(
  on_fetch~ : (CfWorkerRequest, CfWorkerEnv, CfExecutionContext) -> @Effect.Effect[
    CfWorkerResponse,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  on_scheduled? : (CfScheduledController, CfWorkerEnv, CfExecutionContext) -> @Effect.Effect[
    Unit,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
  on_queue? : (CfMessageBatch, CfWorkerEnv, CfExecutionContext) -> @Effect.Effect[
    Unit,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
) -> CfWorkerFetchHandler {
  let sched_js = match on_scheduled {
    Some(f) =>
      @ffi.js(fn(ctrl : @ffi.Js, env : @ffi.Js, ctx : @ffi.Js) {
        @ffi.js(f(ctrl.cast(), env.cast(), ctx.cast()))
      })
    None => @ffi.ffi_undefined()
  }
  let queue_js = match on_queue {
    Some(f) =>
      @ffi.js(fn(batch : @ffi.Js, env : @ffi.Js, ctx : @ffi.Js) {
        @ffi.js(f(batch.cast(), env.cast(), ctx.cast()))
      })
    None => @ffi.ffi_undefined()
  }
  ffi_cf_make_worker_module(
    fn(req, env, ctx) { @ffi.js(on_fetch(req.cast(), env.cast(), ctx.cast())) },
    sched_js,
    queue_js,
  ).cast()
}

///|
/// Build an ES module default-export Cloudflare Worker `{ async fetch(request, env, _ctx) }`
/// that runs a MoonBit `Effect` handler for each incoming request.
///
/// - **Extension**: Cloudflare Workers `ExportedHandler` builder executing MoonBit `Effect`s.
pub fn make_cf_fetch_handler(
  on_fetch : (CfWorkerRequest, CfWorkerEnv) -> @Effect.Effect[
    CfWorkerResponse,
    @Effect.NoError,
    @Effect.NoEnv,
  ],
) -> CfWorkerFetchHandler {
  make_cf_worker_module(on_fetch=fn(req, env, _ctx) { on_fetch(req, env) })
}

///|
/// Register a `CfWorkerFetchHandler` on `globalThis[global_key]` so a tiny ESM Worker entry
/// (`import "./worker.js"; export default globalThis.__mbt_cf_worker;`) can re-export it.
///
/// - **Extension**: global ESM export bridge for MoonBit Cloudflare Workers.
pub fn install_cf_worker_export(
  handler : CfWorkerFetchHandler,
  global_key~ : String = "__mbt_cf_worker",
) -> Unit {
  ffi_cf_install_global(global_key, @ffi.js(handler))
}

///|
/// Dispatch a request directly through a `CfWorkerFetchHandler` inside an `Effect` (useful
/// for in-process testing without spawning HTTP sockets).
///
/// - **Extension**: in-process dispatcher for `CfWorkerFetchHandler`.
pub fn[R] CfWorkerFetchHandler::dispatch(
  self : CfWorkerFetchHandler,
  request : CfWorkerRequest,
  env? : CfWorkerEnv,
  ctx? : CfExecutionContext,
) -> @Effect.Effect[CfWorkerResponse, @Alchemy.AlchemyError, R] {
  let e = match env {
    Some(v) => v
    None => CfWorkerEnv::from_json(Json::object({}))
  }
  let c = match ctx {
    Some(v) => @ffi.js(v)
    None => @ffi.ffi_obj_new()
  }
  let raw : @Effect.Effect[@ffi.Js, @Effect.RawError, R] = @Effect.unsafe_from_js(
    ffi_cf_effect_try_promise(
      ffi_cf_try_promise_opts(fn() {
        ffi_cf_dispatch_fetch(@ffi.js(self), @ffi.js(request), @ffi.js(e), c)
      }),
    ),
  )
  @Alchemy.decode_alchemy_error(raw).map(fn(v) { v.cast() })
}
