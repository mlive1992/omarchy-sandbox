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

  // The hover zone starts in the gap above the window, so it's easy to hit
  // without covering much of the guest.
  readonly property int stripAbove: 10
  readonly property int stripInside: 8
  readonly property int barHeight: 40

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
      readonly property var monitor: Hyprland.monitorFor(modelData)
      readonly property var handles: monitor ? Handles.visibleOn(root.clients, {
        id: monitor.id,
        x: modelData.x,
        y: modelData.y,
        workspaceId: monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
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
          for (var i = 0; i < repeater.count; i++) {
            var item = repeater.itemAt(i)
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
          height: root.barHeight

          Item {
            id: hit
            width: parent.width
            height: handle.shown ? root.barHeight : root.stripAbove + root.stripInside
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

          Rectangle {
            anchors.fill: parent
            radius: Style.cornerRadius
            color: Color.popups.background
            border.color: Color.popups.border
            border.width: Style.normalBorderWidth
            opacity: handle.shown ? 0.95 : 0
            scale: handle.shown ? 1 : 0.97
            transformOrigin: Item.Top
            Behavior on opacity { NumberAnimation { duration: Style.duration(handle.shown ? 180 : 120); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(handle.shown ? 180 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: strings.t("handle.title")
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Math.round(Style.font.body * 1.2)
              font.bold: true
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
