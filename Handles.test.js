// node Handles.test.js
const assert = require("assert")
const fs = require("fs")
const H = new Function(fs.readFileSync(__dirname + "/Handles.js", "utf8").replace(".pragma library", "") +
  "; return { isSandbox, channelOf, visibleOn, moveTo }")()

assert.ok(H.isSandbox("QEMU (omarchy-sandbox)"))
assert.ok(H.isSandbox("QEMU (omarchy-sandbox) - Press Ctrl+Alt+G to release grab"))
assert.ok(H.isSandbox("QEMU (omarchy-sandbox-edge)"))
assert.ok(!H.isSandbox("QEMU (omarchy-sandbox-evil)"), "only real channel names")
assert.ok(!H.isSandbox("QEMU (other-vm)"))
assert.ok(!H.isSandbox(undefined))
assert.strictEqual(H.channelOf("QEMU (omarchy-sandbox-dev) - Press Ctrl+Alt+G to release grab"), "dev")
assert.strictEqual(H.channelOf("QEMU (omarchy-sandbox)"), "")

const win = (over) => Object.assign({
  title: "QEMU (omarchy-sandbox)", address: "0x55aa", monitor: 1, workspace: { id: 3 },
  at: [2000, 100], size: [800, 600], floating: false, fullscreen: 0, hidden: false, mapped: true
}, over)
const mon = { id: 1, x: 1920, y: 0, workspaceId: 3 }

assert.deepStrictEqual(H.visibleOn([win()], mon),
  [{ address: "0x55aa", channel: "", floating: false, x: 80, y: 100, width: 800, height: 600 }])
assert.strictEqual(H.visibleOn([win({ title: "QEMU (omarchy-sandbox-rc)" })], mon)[0].channel, "rc")
assert.deepStrictEqual(H.visibleOn([win({ monitor: 0 })], mon), [], "other monitor")
assert.deepStrictEqual(H.visibleOn([win({ workspace: { id: 4 } })], mon), [], "hidden workspace")
assert.deepStrictEqual(H.visibleOn([win({ fullscreen: 2 })], mon), [], "fullscreen")
assert.deepStrictEqual(H.visibleOn([win({ title: "foot" })], mon), [], "not a sandbox")
assert.deepStrictEqual(H.visibleOn([win({ address: "0x1') hl.exec('x" })], mon), [], "address must be hex")

assert.strictEqual(H.moveTo("0x55aa", 10.6, 20.2), "hl.dsp.window.move({ x = 11, y = 20, window = 'address:0x55aa' })")
console.log("ok")
