import * as Effect from "effect/Effect"
import { deploy_plan, describe_stack } from "./dist/stack.js"

const desc: string = describe_stack("prod-bucket", 3)
if (desc !== "prod-bucket:3") {
  throw new Error(`unexpected describe_stack output: ${desc}`)
}

const fqn: string = await Effect.runPromise(deploy_plan("uploads", "prod"))
if (fqn !== "uploads") {
  throw new Error(`unexpected deploy_plan output: ${fqn}`)
}
console.log(`module consumer: ok (${desc}, fqn=${fqn})`)
