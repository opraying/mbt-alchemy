// Unit tests for generated @Kubernetes package layers.

///|
test "Kubernetes adapter layers construct lazily" {
  let _a = @Kubernetes.builtin_adapters()
  let _b = @Kubernetes.client_cert_adapter()
  let _c = @Kubernetes.exec_adapter()
  let _d = @Kubernetes.kube_config_adapter()
  let _e = @Kubernetes.token_adapter()
}
