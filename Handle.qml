import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "Handles.js" as Handles

// A drag handle for sandbox windows. QEMU's window takes the mouse and keyboard
// into the guest, so the handle lives on the host: a thin strip over the
// window's top edge that opens into a bar on hover. Dragging the bar moves the
// window (floating it first if it is tiled); double-clicking toggles tiling.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // The invisible hover zone starts in the gap above the window, so it's easy to
  // hit; the bar itself stays inside the window, shaped like its top edge.
  readonly property int stripAbove: 8
  readonly property int stripInside: 8
  readonly property int barHeight: 30

  readonly property var clients: Hyprland.toplevels.values.map(t => t.lastIpcObject).filter(o => o && o.address)
  readonly property bool anySandbox: clients.some(c => Handles.isSandbox(c.title))

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Component.onCompleted: Hyprland.refreshToplevels()

  // Hyprland sends no event when a window moves or resizes, so poll while a sandbox is open.
  Timer {
    running: root.anySandbox
    interval: 250
    repeat: true
    onTriggered: Hyprland.refreshToplevels()
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (["openwindow", "closewindow", "windowtitlev2", "changefloatingmode", "movewindowv2", "fullscreen"].includes(event.name))
        Hyprland.refreshToplevels()
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel

      required property var modelData
      readonly property var monitor: Hyprland.monitorFor(panel.modelData)
      readonly property var handles: panel.monitor ? Handles.visibleOn(root.clients, {
        id: panel.monitor.id,
        x: panel.modelData.x,
        y: panel.modelData.y,
        workspaceId: panel.monitor.activeWorkspace ? panel.monitor.activeWorkspace.id : -1
      }) : []

      screen: modelData
      visible: handles.length > 0
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "omarchy-sandbox-handle"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      anchors { top: true; bottom: true; left: true; right: true }

      // Only the handles take input; everything else falls through to the windows below.
      mask: Region {
        regions: {
          var out = []
          for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i)
            if (item) out.push(item.region)
          }
          return out
        }
      }

      Repeater {
        id: repeater
        model: panel.handles

        delegate: Item {
          id: handle

          required property var modelData
          property Region region: Region { item: hit }

          property bool dragging: false
          property bool revealed: false
          property real dragX: 0
          property real dragY: 0
          property point pressAt
          property bool movePending: false

          readonly property bool shown: dragging || revealed

          x: dragging ? dragX : modelData.x
          y: (dragging ? dragY : modelData.y) - root.stripAbove
          width: modelData.width
          height: root.stripAbove + root.barHeight

          Item {
            id: hit
            width: parent.width
            height: root.stripAbove + (handle.shown ? root.barHeight : root.stripInside)
          }

          // A short dwell, so sweeping past the edge into the guest's own bar doesn't flash the handle.
          Timer {
            id: dwell
            interval: 80
            onTriggered: handle.revealed = true
          }

          HoverHandler {
            onHoveredChanged: {
              if (hovered) dwell.restart()
              else { dwell.stop(); handle.revealed = false }
            }
          }

          // The bar covers the window's top edge exactly: same width, top corners
          // rounded like Hyprland's windows, a hairline below, and it fades in
          // place so it never pokes outside the window.
          Rectangle {
            y: root.stripAbove
            width: parent.width
            height: root.barHeight
            topLeftRadius: Style.cornerRadius
            topRightRadius: Style.cornerRadius
            color: Commons.Color.popups.background
            opacity: handle.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.duration(handle.shown ? 180 : 120); easing.type: Easing.OutCubic } }

            Rectangle {
              anchors.bottom: parent.bottom
              width: parent.width
              height: 1
              color: Commons.Color.popups.border
            }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              // A --channel sandbox runs that channel's software on the host's
              // kernel, so the bar says both.
              text: handle.modelData.channel
                ? strings.t("handle.channel").arg(handle.modelData.channel)
                : strings.t("handle.title")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.weight: Font.DemiBold
            }
          }

          // Coalesce pointer motion into at most one move per frame.
          Timer {
            id: frame
            interval: 16
            onTriggered: {
              if (!handle.movePending) return
              handle.movePending = false
              Hyprland.dispatch(Handles.moveTo(handle.modelData.address, handle.dragX + panel.modelData.x, handle.dragY + panel.modelData.y))
            }
          }

          MouseArea {
            anchors.fill: hit
            cursorShape: handle.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            onPressed: mouse => {
              var w = handle.modelData
              if (!w.floating) {
                // Keep the tiled size and place, so the window doesn't jump when it starts floating.
                Hyprland.dispatch(Handles.floatOn(w.address))
                Hyprland.dispatch(Handles.resizeTo(w.address, w.width, w.height))
                Hyprland.dispatch(Handles.moveTo(w.address, w.x + panel.modelData.x, w.y + panel.modelData.y))
              }
              handle.dragX = w.x
              handle.dragY = w.y
              handle.pressAt = mapToItem(null, mouse.x, mouse.y)
              handle.dragging = true
            }

            onPositionChanged: mouse => {
              if (!handle.dragging) return
              var p = mapToItem(null, mouse.x, mouse.y)
              handle.dragX += p.x - handle.pressAt.x
              handle.dragY += p.y - handle.pressAt.y
              handle.pressAt = p
              handle.movePending = true
              if (!frame.running) frame.start()
            }

            onReleased: {
              frame.triggered()
              handle.dragging = false
              Hyprland.refreshToplevels()
            }

            onDoubleClicked: Hyprland.dispatch(Handles.floatToggle(handle.modelData.address))
          }
        }
      }
    }
  }
}
