///|
/// The providers of this stack span three provider families. MoonBit has no union types, so a
/// stack that combines bundles names its provider environment: one struct, one impl per family.
struct MultiCloud {}

///|
impl @GitHub.HasProviders for MultiCloud with fn github_providers_cap(self) {
  @Alchemy.capability(self)
}

///|
impl @Cloudflare.HasProviders for MultiCloud with fn cloudflare_providers_cap(
  self,
) {
  @Alchemy.capability(self)
}

///|
impl @Aws.HasProviders for MultiCloud with fn aws_providers_cap(self) {
  @Alchemy.capability(self)
}

///|
fn main {
  let gh_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "GitHub.Repository",
  )
  let r2_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "Cloudflare.R2.Bucket",
  )
  let s3_cls : @Alchemy.ResourceClass[Json] = @Alchemy.ResourceClass::make(
    "AWS.S3.Bucket",
  )
  let p_gh = @Alchemy.ProviderTag::succeed_json(
    gh_cls,
    reconcile=fn(input) {
      @Effect.succeed(
        Json::object({
          "fullName": Json::string("acme/" + input.id()),
          "htmlUrl": Json::string("https://github.com/acme/" + input.id()),
        }),
      )
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let p_r2 = @Alchemy.ProviderTag::succeed_json(
    r2_cls,
    reconcile=fn(input) {
      @Effect.succeed(Json::object({ "bucketName": Json::string(input.id()) }))
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let p_s3 = @Alchemy.ProviderTag::succeed_json(
    s3_cls,
    reconcile=fn(input) {
      @Effect.succeed(
        Json::object({ "arn": Json::string("arn:aws:s3:::" + input.id()) }),
      )
    },
    delete=fn(_) { @Effect.succeed(()) },
  )
  let providers = @Effect.Layer::merge3(p_gh, p_r2, p_s3, fn(_gh, _r2, _s3) {
    MultiCloud::{ }
  })

  let bind_svc : @Alchemy.BindingService[Json] = @Alchemy.BindingService::make(
    "Cloud.Notify",
  )
  let prog : @Alchemy.StackProgram[(String, String, String), MultiCloud] = @Effect.gen(g => {
      let repo = @GitHub.repository("web-repo", owner="acme", name="web-repo").bind(
        g,
      )
      let r2 = @Cloudflare.r2_bucket("assets-r2", name="acme-assets").bind(g)
      // Typed Output wiring: the R2 bucket's resolved name feeds the S3 bucket's `bucket_name`.
      let s3 = @Aws.s3_bucket(
        "backup-s3",
        bucket_name=r2.bucket_name() + @Alchemy.Output::literal("-backup"),
      ).bind(g)
      let _out_expr : @Alchemy.Output[String, @Effect.NoEnv] = repo.html_url()
      let _lit : @Alchemy.Output[Json, @Effect.NoEnv] = @Alchemy.Output::literal(
        Json::string("ready"),
      )
      r2
      .as_resource()
      .bind_json(
        "Cloud.Notify",
        Json::object({ "target": Json::string(s3.fqn()) }),
      )
      .bind(g)
      ignore(bind_svc)
      (repo.fqn(), r2.fqn(), s3.fqn())
    },
  )

  let state = @State.in_memory()
  let stack = @Alchemy.ConfiguredStack::create(
    "multi-cloud-stack",
    providers~,
    state~,
    prog,
  )
  let run_eff : @Effect.Effect[Unit, @Engine.EngineError, @Effect.NoEnv] = @Effect.gen(g => {
      let (a, b, c) = @Engine.deploy(stack, stage="prod").bind(g)
      @Engine.destroy(stack, stage="prod").bind(g)
      println("cloud-stack: deployed=[\{a},\{b},\{c}] destroyed=true")
    },
  )
  let quiet : @Effect.Effect[Unit, @Engine.EngineError, @Effect.NoEnv] = @Effect.MinimumLogLevel::provide(
    run_eff,
    @Effect.MinimumLogLevel(@Effect.LogLevel::None_),
  )
  let done : @Effect.Effect[Unit, @Effect.NoError, @Effect.NoEnv] = quiet
    .exit()
    .map(fn(exit) {
      match exit {
        Success(_) => ()
        Failure(Fail(e)) => abort("cloud-stack error: " + e.to_string())
        Failure(_) => abort("cloud-stack defect")
      }
    })
  ignore(done.run_fork())
}
