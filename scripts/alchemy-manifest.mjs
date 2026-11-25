// Single source of truth mapping upstream `alchemy` and all 37 `@alchemy.run/*`
// npm packages into MoonBit packages for `opraying/alchemy`.
import { existsSync, readdirSync, readFileSync } from "node:fs"
import { join } from "node:path"

export const HANDWRITTEN_PACKAGES = [
  "internal/ffi",
  "Alchemy",
  "Async",
  "Auth",
  "Bundle",
  "Command",
  "Dns",
  "Engine",
  "Interop",
  "Secrets",
  "State",
  "Util",
]

// Canonical partition of `@alchemy.run/cloudflare` service directories (excluding Bootstrap, internal).
const CF_FLAGSHIP = new Set([
  ".", "Workers", "KV", "R2", "D1", "Queues", "Website", "Containers",
  "StateStore", "Hyperdrive", "Workflows", "Vectorize", "Pages",
])
const CF_SECURITY = new Set([
  "Access", "ApiShield", "ApiToken", "Auth", "BotManagement", "CertificateAuthorities",
  "ClientCertificate", "ContentScanning", "CustomCertificate", "DdosProtection",
  "Devices", "Dlp", "Firewall", "Iam", "KeylessCertificate", "LeakedCredentialCheck",
  "MtlsCertificate", "OriginCaCertificate", "OriginPostQuantumEncryption",
  "OriginTlsClientAuth", "PageShield", "RiskScoring", "Ruleset", "SecretsStore",
  "SecurityTxt", "Ssl", "TokenValidation", "Turnstile", "VulnerabilityScanner",
  "WaitingRoom",
])
const CF_NETWORK = new Set([
  "Addressing", "Argo", "CloudConnector", "Connectivity", "CustomHostname",
  "CustomNameserver", "DNS", "Email", "Gateway", "HostnameTlsSetting",
  "LoadBalancer", "MagicCloudNetworking", "MagicNetworkMonitoring", "MagicTransit",
  "NetworkInterconnects", "PageRule", "RegionalHostname", "Registrar", "Rules",
  "Spectrum", "Speed", "Tunnel", "UrlNormalization", "VpcService", "Zone",
])
const CF_MEDIA = new Set([
  "AI", "AnalyticsEngine", "Calls", "Images", "Intel", "Logpush",
  "LogsControl", "Pipelines", "RealtimeKit", "Rum", "Stream",
])

// Canonical partition of `@alchemy.run/aws` service directories (excluding Bootstrap, internal).
const AWS_FLAGSHIP = new Set([
  ".", "S3", "Lambda", "DynamoDB", "SQS", "SNS", "EventBridge", "IAM",
  "ApiGateway", "ApiGatewayV2", "Website", "EC2", "ECS", "EKS", "ECR",
  "RDS", "CloudFront", "Route53", "SecretsManager", "SSM", "KMS", "Logs",
  "CloudWatch", "StateStore",
])
const AWS_COMPUTE = new Set([
  "AMP", "Amplify", "AppRunner", "ApplicationAutoScaling", "AutoScaling",
  "Batch", "ECRPublic", "EFS", "ELBv2", "ImageBuilder", "Scheduler", "Server",
])
const AWS_STORAGE = new Set([
  "Backup", "BackupSearch", "DLM", "DataSync", "FSx", "Glacier",
  "S3Control", "S3Files", "S3Tables", "S3Vectors",
])
const AWS_DATABASE = new Set([
  "DAX", "DMS", "DSQL", "DocDB", "DocDBElastic", "ElastiCache",
  "Keyspaces", "MemoryDB", "Neptune", "NeptuneGraph", "RDSData",
  "Redshift", "RedshiftData", "RedshiftServerless", "SimpleDB", "Timestream",
])
const AWS_NETWORK = new Set([
  "CloudMap", "GlobalAccelerator", "NetworkFirewall", "Route53Domains",
  "Route53Profiles", "Route53Resolver", "VpcLattice",
])
const AWS_SECURITY = new Set([
  "ACM", "ACMPCA", "AccessAnalyzer", "AuditManager", "Cognito", "Detective",
  "FMS", "GuardDuty", "IdentityCenter", "Inspector2", "Macie2",
  "PaymentCryptography", "RAM", "RolesAnywhere", "SecurityHub", "SecurityLake",
  "Shield", "Signer", "VerifiedPermissions", "WAFv2",
])
const AWS_MESSAGING = new Set([
  "AppFlow", "AppSync", "Chatbot", "Kafka", "Kinesis", "KinesisAnalyticsV2",
  "KinesisVideo", "MQ", "MailManager", "Notifications", "NotificationsContacts",
  "PinpointSMSVoiceV2", "Pipes", "SES", "SocialMessaging", "StepFunctions", "Transfer",
])
const AWS_AI = new Set([
  "Bedrock", "BedrockAgentCore", "BedrockDataAutomation", "Comprehend",
  "ComprehendMedical", "Forecast", "FraudDetector", "LexV2", "Personalize",
  "Polly", "QApps", "QBusiness", "Rekognition", "SageMaker", "SageMakerRuntime",
  "Textract", "Transcribe", "Translate",
])
const AWS_ANALYTICS = new Set([
  "Athena", "BCMDataExports", "CloudTrail", "CostAndUsageReport", "CostExplorer",
  "DataBrew", "DataExchange", "DataZone", "EMR", "EMRContainers", "EMRServerless",
  "EntityResolution", "Firehose", "Glue", "LakeFormation", "OAM", "OSIS",
  "OpenSearch", "OpenSearchServerless", "QuickSight",
])

// Canonical partition of `@alchemy.run/gcp` service directories (excluding Bootstrap, internal).
const GCP_FLAGSHIP = new Set([
  ".", "Run", "CloudFunctions", "Storage", "SQL", "Firestore", "PubSub",
  "Compute", "IAM", "DNS", "SecretManager", "KMS", "ArtifactRegistry",
  "StateStore", "Website",
])
const GCP_COMPUTE = new Set([
  "AppEngine", "CloudBuild", "CloudDeploy", "CloudScheduler", "CloudTasks",
  "Composer", "Container", "ContainerAnalysis", "VMwareEngine", "Workstations",
])
const GCP_STORAGE = new Set([
  "AlloyDB", "BackupDR", "Bigtable", "Datastore", "Filestore", "Memcache",
  "NetApp", "OracleDatabase", "Redis", "Spanner", "StorageInsights", "StorageTransfer",
])
const GCP_NETWORK = new Set([
  "AccessContextManager", "ApiGateway", "Apigee", "CertificateManager",
  "NetworkConnectivity", "NetworkManagement", "NetworkSecurity", "NetworkServices",
  "PrivateCA", "ServiceDirectory", "ServiceNetworking", "VpcAccess",
])
const GCP_SECURITY = new Set([
  "AssuredWorkloads", "BinaryAuthorization", "CloudIdentity", "DLP", "IAP",
  "ManagedIdentities", "OrgPolicy", "RecaptchaEnterprise", "SecurityCenter",
  "SecurityPosture", "Vault",
])
const GCP_AI = new Set([
  "AIPlatform", "AgentIdentity", "AgentRegistry", "CES", "ContactCenterAIPlatform",
  "ContactCenterInsights", "Dialogflow", "DiscoveryEngine", "DocumentAI", "ML",
  "RecommendationEngine", "Speech", "TPU", "Translate", "Vision",
])

export const GENERATED_PACKAGE_SPECS = [
  // Cloudflare sharded family
  { mbtPkg: "Cloudflare", npmPkg: "@alchemy.run/cloudflare", shard: "cloudflare-flagship", prefix: true, matchSubpath: (s) => CF_FLAGSHIP.has(s) },
  { mbtPkg: "CloudflareSecurity", npmPkg: "@alchemy.run/cloudflare", shard: "cloudflare-security", prefix: true, matchSubpath: (s) => CF_SECURITY.has(s) },
  { mbtPkg: "CloudflareNetwork", npmPkg: "@alchemy.run/cloudflare", shard: "cloudflare-network", prefix: true, matchSubpath: (s) => CF_NETWORK.has(s) },
  { mbtPkg: "CloudflareMedia", npmPkg: "@alchemy.run/cloudflare", shard: "cloudflare-media", prefix: true, matchSubpath: (s) => CF_MEDIA.has(s) },
  {
    mbtPkg: "CloudflarePlatform",
    npmPkg: "@alchemy.run/cloudflare",
    shard: "cloudflare-platform",
    prefix: true,
    matchSubpath: (s) => !CF_FLAGSHIP.has(s) && !CF_SECURITY.has(s) && !CF_NETWORK.has(s) && !CF_MEDIA.has(s),
  },

  // AWS sharded family
  { mbtPkg: "Aws", npmPkg: "@alchemy.run/aws", shard: "aws-flagship", prefix: true, matchSubpath: (s) => AWS_FLAGSHIP.has(s) },
  { mbtPkg: "AwsCompute", npmPkg: "@alchemy.run/aws", shard: "aws-compute", prefix: true, matchSubpath: (s) => AWS_COMPUTE.has(s) },
  { mbtPkg: "AwsStorage", npmPkg: "@alchemy.run/aws", shard: "aws-storage", prefix: true, matchSubpath: (s) => AWS_STORAGE.has(s) },
  { mbtPkg: "AwsDatabase", npmPkg: "@alchemy.run/aws", shard: "aws-database", prefix: true, matchSubpath: (s) => AWS_DATABASE.has(s) },
  { mbtPkg: "AwsNetwork", npmPkg: "@alchemy.run/aws", shard: "aws-network", prefix: true, matchSubpath: (s) => AWS_NETWORK.has(s) },
  { mbtPkg: "AwsSecurity", npmPkg: "@alchemy.run/aws", shard: "aws-security", prefix: true, matchSubpath: (s) => AWS_SECURITY.has(s) },
  { mbtPkg: "AwsMessaging", npmPkg: "@alchemy.run/aws", shard: "aws-messaging", prefix: true, matchSubpath: (s) => AWS_MESSAGING.has(s) },
  { mbtPkg: "AwsAi", npmPkg: "@alchemy.run/aws", shard: "aws-ai", prefix: true, matchSubpath: (s) => AWS_AI.has(s) },
  { mbtPkg: "AwsAnalytics", npmPkg: "@alchemy.run/aws", shard: "aws-analytics", prefix: true, matchSubpath: (s) => AWS_ANALYTICS.has(s) },
  {
    mbtPkg: "AwsDevops",
    npmPkg: "@alchemy.run/aws",
    shard: "aws-devops",
    prefix: true,
    matchSubpath: (s) =>
      !AWS_FLAGSHIP.has(s) && !AWS_COMPUTE.has(s) && !AWS_STORAGE.has(s) &&
      !AWS_DATABASE.has(s) && !AWS_NETWORK.has(s) && !AWS_SECURITY.has(s) &&
      !AWS_MESSAGING.has(s) && !AWS_AI.has(s) && !AWS_ANALYTICS.has(s),
  },

  // GCP sharded family
  { mbtPkg: "Gcp", npmPkg: "@alchemy.run/gcp", shard: "gcp-flagship", prefix: true, matchSubpath: (s) => GCP_FLAGSHIP.has(s) },
  { mbtPkg: "GcpCompute", npmPkg: "@alchemy.run/gcp", shard: "gcp-compute", prefix: true, matchSubpath: (s) => GCP_COMPUTE.has(s) },
  { mbtPkg: "GcpStorage", npmPkg: "@alchemy.run/gcp", shard: "gcp-storage", prefix: true, matchSubpath: (s) => GCP_STORAGE.has(s) },
  { mbtPkg: "GcpNetwork", npmPkg: "@alchemy.run/gcp", shard: "gcp-network", prefix: true, matchSubpath: (s) => GCP_NETWORK.has(s) },
  { mbtPkg: "GcpSecurity", npmPkg: "@alchemy.run/gcp", shard: "gcp-security", prefix: true, matchSubpath: (s) => GCP_SECURITY.has(s) },
  { mbtPkg: "GcpAi", npmPkg: "@alchemy.run/gcp", shard: "gcp-ai", prefix: true, matchSubpath: (s) => GCP_AI.has(s) },
  {
    mbtPkg: "GcpPlatform",
    npmPkg: "@alchemy.run/gcp",
    shard: "gcp-platform",
    prefix: true,
    matchSubpath: (s) =>
      !GCP_FLAGSHIP.has(s) && !GCP_COMPUTE.has(s) && !GCP_STORAGE.has(s) &&
      !GCP_NETWORK.has(s) && !GCP_SECURITY.has(s) && !GCP_AI.has(s),
  },

  // 34 Standalone `@alchemy.run/*` packages
  { mbtPkg: "Acme", npmPkg: "@alchemy.run/acme", shard: "standalone-acme", prefix: false },
  { mbtPkg: "Archil", npmPkg: "@alchemy.run/archil", shard: "standalone-archil", prefix: true },
  { mbtPkg: "Axiom", npmPkg: "@alchemy.run/axiom", shard: "standalone-axiom", prefix: false },
  { mbtPkg: "BetterAuth", npmPkg: "@alchemy.run/better-auth", shard: "standalone-better-auth", prefix: false },
  { mbtPkg: "Boat", npmPkg: "@alchemy.run/boat", shard: "standalone-boat", prefix: false },
  { mbtPkg: "CloudflareRuntime", npmPkg: "@alchemy.run/cloudflare-runtime", shard: "standalone-cf-runtime", prefix: true },
  { mbtPkg: "Daytona", npmPkg: "@alchemy.run/daytona", shard: "standalone-daytona", prefix: false },
  { mbtPkg: "Docker", npmPkg: "@alchemy.run/docker", shard: "standalone-docker", prefix: false },
  { mbtPkg: "Domain", npmPkg: "@alchemy.run/domain", shard: "standalone-domain", prefix: true },
  { mbtPkg: "Doppler", npmPkg: "@alchemy.run/doppler", shard: "standalone-doppler", prefix: false },
  { mbtPkg: "Drizzle", npmPkg: "@alchemy.run/drizzle", shard: "standalone-drizzle", prefix: false },
  { mbtPkg: "E2b", npmPkg: "@alchemy.run/e2b", shard: "standalone-e2b", prefix: false },
  { mbtPkg: "EffectCluster", npmPkg: "@alchemy.run/effect-cluster", shard: "standalone-effect-cluster", prefix: true },
  { mbtPkg: "Floci", npmPkg: "@alchemy.run/floci", shard: "standalone-floci", prefix: false },
  { mbtPkg: "Fly", npmPkg: "@alchemy.run/fly", shard: "standalone-fly", prefix: true },
  { mbtPkg: "FrontendFrameworks", npmPkg: "@alchemy.run/frontend-frameworks", shard: "standalone-frameworks", prefix: true },
  { mbtPkg: "Git", npmPkg: "@alchemy.run/git", shard: "standalone-git", prefix: true },
  { mbtPkg: "GitHub", npmPkg: "@alchemy.run/github", shard: "standalone-github", prefix: false },
  { mbtPkg: "Hetzner", npmPkg: "@alchemy.run/hetzner", shard: "standalone-hetzner", prefix: true },
  { mbtPkg: "Infisical", npmPkg: "@alchemy.run/infisical", shard: "standalone-infisical", prefix: false },
  { mbtPkg: "Kubernetes", npmPkg: "@alchemy.run/kubernetes", shard: "standalone-k8s", prefix: false },
  { mbtPkg: "Modal", npmPkg: "@alchemy.run/modal", shard: "standalone-modal", prefix: false },
  { mbtPkg: "Neon", npmPkg: "@alchemy.run/neon", shard: "standalone-neon", prefix: true },
  { mbtPkg: "NodeUtils", npmPkg: "@alchemy.run/node-utils", shard: "standalone-node-utils", prefix: true },
  { mbtPkg: "Pkg", npmPkg: "@alchemy.run/pkg", shard: "standalone-pkg", prefix: true },
  { mbtPkg: "Planetscale", npmPkg: "@alchemy.run/planetscale", shard: "standalone-planetscale", prefix: true },
  { mbtPkg: "Prisma", npmPkg: "@alchemy.run/prisma", shard: "standalone-prisma", prefix: true },
  { mbtPkg: "Railway", npmPkg: "@alchemy.run/railway", shard: "standalone-railway", prefix: true },
  { mbtPkg: "Redis", npmPkg: "@alchemy.run/redis", shard: "standalone-redis", prefix: false },
  { mbtPkg: "Rivet", npmPkg: "@alchemy.run/rivet", shard: "standalone-rivet", prefix: true },
  { mbtPkg: "Sql", npmPkg: "@alchemy.run/sql", shard: "standalone-sql", prefix: true },
  { mbtPkg: "Stripe", npmPkg: "@alchemy.run/stripe", shard: "standalone-stripe", prefix: false },
  { mbtPkg: "Test", npmPkg: "@alchemy.run/test", shard: "standalone-test", prefix: false },
  { mbtPkg: "Turso", npmPkg: "@alchemy.run/turso", shard: "standalone-turso", prefix: false },
]

export const ALL_MBT_PACKAGES = [
  ...HANDWRITTEN_PACKAGES.filter((p) => p !== "internal/ffi"),
  ...GENERATED_PACKAGE_SPECS.map((s) => s.mbtPkg),
]

const SKIP_SUBPATHS = new Set(["internal", "Bootstrap"])

export function discoverNpmEntrypoints(npmPkg, repoRoot = process.cwd()) {
  const pkgDir = join(repoRoot, "node_modules", npmPkg)
  const pjPath = join(pkgDir, "package.json")
  if (!existsSync(pjPath)) return []
  const pj = JSON.parse(readFileSync(pjPath, "utf8"))
  const exps = pj.exports ?? {}
  const found = []
  const seenSpec = new Set()

  const addEntry = (subKey, dtsRel) => {
    const cleanSub = subKey === "." ? "." : subKey.replace(/^\.\//, "")
    const topSeg = cleanSub.split("/")[0]
    if (SKIP_SUBPATHS.has(topSeg) || cleanSub.endsWith(".d.ts")) return
    const dtsPath = join(pkgDir, dtsRel)
    if (!existsSync(dtsPath)) return
    const importSpec = cleanSub === "." ? npmPkg : `${npmPkg}/${cleanSub}`
    if (seenSpec.has(importSpec)) return
    seenSpec.add(importSpec)
    found.push({ subpath: cleanSub, importSpec, dtsPath })
  }

  for (const [k, v] of Object.entries(exps)) {
    if (k.includes("*") || k === "./package.json") continue
    const typesRel = typeof v === "string" ? v : v?.types
    if (typeof typesRel === "string" && (typesRel.endsWith(".d.ts") || typesRel.endsWith(".d.mts"))) {
      addEntry(k, typesRel)
    }
  }

  // Fallback for `@alchemy.run/sql` wildcard exports (`./*`: `./lib/*.d.ts`)
  if (exps["./*"]) {
    const libDir = join(pkgDir, "lib")
    if (existsSync(libDir)) {
      for (const ent of readdirSync(libDir, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name))) {
        if (ent.isFile() && ent.name.endsWith(".d.ts") && !ent.name.endsWith(".d.mts")) {
          const base = ent.name.replace(/\.d\.ts$/, "")
          if (!SKIP_SUBPATHS.has(base)) addEntry(`./${base}`, `./lib/${ent.name}`)
        }
      }
    }
  }

  // Fallback for root package index if exports omitted `.`
  if (found.length === 0 && existsSync(join(pkgDir, "lib/index.d.ts"))) {
    addEntry(".", "./lib/index.d.ts")
  }
  return found
}

export function resolveSpecModules(spec, repoRoot = process.cwd()) {
  const all = discoverNpmEntrypoints(spec.npmPkg, repoRoot)
  if (!spec.matchSubpath) return all
  return all.filter((m) => spec.matchSubpath(m.subpath))
}
