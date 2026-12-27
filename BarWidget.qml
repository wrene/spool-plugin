import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "wrene.spool"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property string printerName: ""
  property string printerState: "ready" // ready, printing, paused, offline, error, alert, none
  property int jobCount: 0
  property string paperSize: ""
  property string alertText: ""
  property string transport: "usb"
  property bool supportsColor: true
  property var supplies: []
  property bool popupOpen: false

  readonly property bool isUrgent: printerState === "error" || printerState === "alert"
  readonly property string scriptPath: Qt.resolvedUrl("bin/spool-bar-status").toString().replace(/^file:\/\//, "")

  function close() {
    popupOpen = false
  }

  // Neutralize any markup characters and underscores before displaying dynamic
  // printer names in shared tooltip sinks or popup text.
  function plain(raw) {
    return String(raw || "").replace(/[<>&]/g, "").slice(0, 80)
  }

  function cleanDisplayName(raw) {
    return plain(raw).replace(/_/g, " ").replace(/\s+/g, " ").trim()
  }

  function statusGlyph() {
    if (printerState === "error" || printerState === "alert")
      return "󰐬"
    if (printerState === "paused")
      return "󱞆"
    if (printerState === "offline" || printerState === "none")
      return "󰹝"
    return "󰐪"
  }

  function statusLabel() {
    if (printerState === "printing")
      return strings.t("state.printing")
    if (printerState === "paused")
      return strings.t("state.paused")
    if (printerState === "offline")
      return strings.t("state.offline")
    if (printerState === "error")
      return strings.t("state.error")
    if (printerState === "alert")
      return strings.t("state.lowToner")
    if (printerState === "none")
      return strings.t("state.none")
    return strings.t("state.ready")
  }

  function applyStatusLine(line) {
    const trimmed = String(line || "").trim()
    if (!trimmed.startsWith("{"))
      return
    try {
      const data = JSON.parse(trimmed)
      root.printerName = cleanDisplayName(data.printerName)
      root.printerState = plain(data.printerState || "ready")
      root.jobCount = Math.max(0, Math.min(999, Number(data.jobCount) || 0))
      root.paperSize = plain(data.paper)
      root.alertText = plain(data.alert)
      root.transport = plain(data.transport || "usb")
      root.supportsColor = data.supportsColor !== false
      root.supplies = Array.isArray(data.supplies) ? data.supplies.slice(0, 6) : []
    } catch (e) {
    }
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Process {
    id: statusProcess
    command: [root.scriptPath]
    running: true
    stdout: SplitParser {
      onRead: function(line) {
        root.applyStatusLine(line)
      }
    }
  }

  Process {
    id: refreshOnce
    command: [root.scriptPath, "--once"]
    running: false
    stdout: SplitParser {
      onRead: function(line) {
        root.applyStatusLine(line)
      }
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.statusGlyph()
    active: root.isUrgent
    tooltipText: root.printerName !== ""
                 ? (root.alertText !== ""
                    ? root.cleanDisplayName(root.printerName) + " — " + root.plain(root.alertText)
                    : root.cleanDisplayName(root.printerName) + " — " + root.plain(root.statusLabel()))
                 : root.plain(strings.t("tooltip.empty"))
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.popupOpen = false
        if (root.bar)
          root.bar.run("spool")
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen && !refreshOnce.running)
          refreshOnce.running = true
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(296))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Row {
        width: parent.width
        spacing: Style.space(8)

        Text {
          width: parent.width - (paperBadge.visible ? paperBadge.width + Style.space(8) : 0)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.printerName !== "" ? root.cleanDisplayName(root.printerName) : strings.t("title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          elide: Text.ElideRight
        }

        Rectangle {
          id: paperBadge
          visible: root.paperSize !== ""
          anchors.verticalCenter: parent.verticalCenter
          width: paperTag.implicitWidth + Style.space(10)
          height: paperTag.implicitHeight + Style.space(4)
          radius: Style.cornerRadius
          color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.08)

          Text {
            id: paperTag
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: root.paperSize
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: root.alertText !== "" ? root.alertText : root.statusLabel()
        color: root.isUrgent || root.printerState === "offline"
               ? Commons.Color.urgent
               : Commons.Color.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        wrapMode: Text.WordWrap
      }

      // Live CMYK toner bars when IPP or SNMP telemetry is available
      Repeater {
        model: root.supplies
        delegate: Column {
          required property var modelData
          width: column.width
          spacing: Style.space(3)

          Row {
            width: parent.width
            Text {
              width: parent.width - pctText.implicitWidth - Style.space(6)
              textFormat: Text.PlainText
              text: root.plain(modelData.name)
              color: modelData.isLow ? Commons.Color.urgent : Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }
            Text {
              id: pctText
              textFormat: Text.PlainText
              text: Commons.I18n.formatNumber(Number(modelData.level) || 0, 0) + "%"
              color: modelData.isLow ? Commons.Color.urgent : Commons.Color.muted
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
          }

          Rectangle {
            width: parent.width
            height: 5
            radius: 2
            color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.14)

            Rectangle {
              width: Math.max(4, parent.width * Math.min(100, Math.max(0, Number(modelData.level) || 0)) / 100)
              height: parent.height
              radius: 2
              color: modelData.isLow ? Commons.Color.urgent : (modelData.color || Commons.Color.accent)
            }
          }
        }
      }

      // Honest hint when USB driver doesn't report live toner levels
      Text {
        visible: root.printerName !== "" && root.supplies.length === 0
        width: parent.width
        textFormat: Text.PlainText
        text: root.transport === "usb" ? strings.t("toner.usbHint") : strings.t("toner.none")
        color: Commons.Color.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        wrapMode: Text.WordWrap
      }

      Text {
        visible: root.jobCount > 0
        width: parent.width
        textFormat: Text.PlainText
        text: strings.tn("jobs", root.jobCount).arg(Commons.I18n.formatNumber(root.jobCount, 0))
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      Rectangle {
        width: parent.width
        height: Style.space(30)
        radius: Style.cornerRadius
        color: openMouse.containsMouse
               ? Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.14)
               : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.08)

        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: strings.t("openSpool")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        MouseArea {
          id: openMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.popupOpen = false
            if (root.bar)
              root.bar.run("spool")
          }
        }
      }
    }
  }
}
