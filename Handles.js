.pragma library

// QEMU titles a sandbox window "QEMU (omarchy-sandbox)", or with --channel
// "QEMU (omarchy-sandbox-edge)", and appends a grab hint while it holds the keyboard.
var TITLE = /^QEMU \(omarchy-sandbox(?:-(stable|rc|edge|dev))?\)/

function isSandbox(title) {
  return TITLE.test(title || "")
}

// The channel a --channel sandbox was opened for, or "" for a plain one.
function channelOf(title) {
  var m = TITLE.exec(title || "")
  return m && m[1] ? m[1] : ""
}

// The sandbox windows to give a handle on one monitor, in that monitor's
// coordinates. clients are Hyprland's `clients` objects; monitor is
// { id, x, y, workspaceId } with x/y its position in the global layout.
function visibleOn(clients, monitor) {
  var out = []
  for (var i = 0; i < clients.length; i++) {
    var c = clients[i]
    if (!c || !isSandbox(c.title) || !/^0x[0-9a-f]+$/.test(c.address || "")) continue
    if (c.monitor !== monitor.id || !c.workspace || c.workspace.id !== monitor.workspaceId) continue
    if (c.fullscreen || c.hidden || c.mapped === false || !c.at || !c.size) continue
    out.push({
      address: c.address,
      channel: channelOf(c.title),
      floating: !!c.floating,
      x: c.at[0] - monitor.x,
      y: c.at[1] - monitor.y,
      width: c.size[0],
      height: c.size[1]
    })
  }
  return out
}

// Lua for Hyprland's dispatch socket; numbers are rounded and the address was
// checked by visibleOn, so nothing else reaches the string.
function moveTo(address, x, y) {
  return "hl.dsp.window.move({ x = " + Math.round(x) + ", y = " + Math.round(y) + ", window = 'address:" + address + "' })"
}

function floatOn(address) {
  return "hl.dsp.window.float({ action = 'on', window = 'address:" + address + "' })"
}

function floatToggle(address) {
  return "hl.dsp.window.float({ action = 'toggle', window = 'address:" + address + "' })"
}

function resizeTo(address, width, height) {
  return "hl.dsp.window.resize({ x = " + Math.round(width) + ", y = " + Math.round(height) + ", window = 'address:" + address + "' })"
}
