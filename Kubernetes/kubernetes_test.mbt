// Unit tests for generated @Kubernetes package layers.

///|
test "Kubernetes adapter layers construct lazily" {
  let _a : @Effect.Layer[_, _, @Alchemy.StackServices] = @Kubernetes.builtin_adapters()
  let _b : @Effect.Layer[_, _, @Alchemy.StackServices] = @Kubernetes.client_cert_adapter()
  let _c : @Effect.Layer[_, _, @Alchemy.StackServices] = @Kubernetes.exec_adapter()
  let _d : @Effect.Layer[_, _, @Alchemy.StackServices] = @Kubernetes.kube_config_adapter()
  let _e : @Effect.Layer[_, _, @Alchemy.StackServices] = @Kubernetes.token_adapter()
}
