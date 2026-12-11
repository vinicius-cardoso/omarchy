import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "vinicius-cardoso.claude"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Usage from which a meter turns to the urgent color.
  readonly property real hotFraction: 0.8

  readonly property color fg: root.bar ? root.bar.foreground : Commons.Color.foreground
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family

  property bool popupOpen: false
  function close() { popupOpen = false }

  property bool loaded: false
  property bool hasLimits: false
  property string plan: ""
  property var windows: []
  property bool stale: false
  property string note: ""
  property double updatedAt: 0
  property int todayPrompts: 0
  property double todayTokens: 0
  property var sessions: []
  property double now: Date.now()

  readonly property var sessionWindow: findWindow(/session|5.?h/i)
  readonly property var weekWindow: findWindow(/week|7.?d/i)
  readonly property bool hot: (sessionWindow && sessionWindow.percent >= hotFraction)
    || (weekWindow && weekWindow.percent >= hotFraction)

  readonly property string statsScript: String(Qt.resolvedUrl("claude.sh")).replace(/^file:\/\//, "")

  function findWindow(pattern) {
    for (var i = 0; i < windows.length; i++)
      if (pattern.test(windows[i].label)) return windows[i]
    return null
  }

  function pct(fraction) { return Commons.I18n.formatNumber(Math.round(fraction * 100)) + "%" }

  function windowTitle(label) {
    if (/session|5.?h/i.test(label)) return strings.t("session")
    if (/week|7.?d/i.test(label)) return strings.t("weekly")
    return label
  }

  // "3d 4h", "2h 05m", "12m"
  function duration(ms) {
    var m = Math.max(0, Math.floor(ms / 60000))
    var d = Math.floor(m / 1440), h = Math.floor((m % 1440) / 60), mm = m % 60
    if (d > 0) return d + "d " + h + "h"
    if (h > 0) return h + "h " + (mm < 10 ? "0" : "") + mm + "m"
    return mm + "m"
  }

  function resetText(iso, fmt) {
    // No reset time means no window is open: the next prompt starts one.
    var t = Date.parse(iso)
    if (!isFinite(t) || t <= now) return strings.t("idle")
    var when = Qt.locale(Commons.I18n.formatLocale).toString(new Date(t), fmt)
    return strings.t("resetsIn").arg(duration(t - now)).arg(when)
  }

  function compact(n) {
    if (n >= 1e9) return Commons.I18n.formatNumber(n / 1e9, 1) + "B"
    if (n >= 1e6) return Commons.I18n.formatNumber(n / 1e6, 1) + "M"
    if (n >= 1e3) return Commons.I18n.formatNumber(n / 1e3, 1) + "k"
    return Commons.I18n.formatNumber(n)
  }

  function update(text) {
    var data
    try { data = JSON.parse(String(text || "").trim()) } catch (e) { return }
    if (!data || typeof data !== "object") return
    root.now = Date.now()

    var l = data.limits
    root.hasLimits = !!l && Array.isArray(l.windows) && l.windows.length > 0
    if (l) {
      root.plan = String(l.plan || "")
      // A window whose reset time has passed is empty until Omarchy fetches
      // fresh limits, the same as its own Agents widget shows it.
      root.windows = (l.windows || []).map(function(w) {
        var resetsAt = String(w.resetsAt || "")
        var expired = Date.parse(resetsAt) <= root.now
        return {
          label: String(w.label || ""),
          percent: expired ? 0 : Math.max(0, Math.min(1, Number(w.percent) || 0)),
          resetsAt: resetsAt
        }
      })
      root.stale = l.stale === true
      root.note = String(l.note || "")
      root.updatedAt = Date.parse(l.updatedAt) || 0
      root.todayPrompts = Number(l.todayPrompts) || 0
      root.todayTokens = Number(l.todayTokens) || 0
    }
    root.sessions = Array.isArray(data.sessions) ? data.sessions.slice(0, 20).map(function(s) {
      return { name: String(s.name || ""), seconds: Number(s.seconds) || 0 }
    }) : []
    root.loaded = true
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: statsProc
    command: ["bash", root.statsScript]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.update(text)
    }
  }

  Process {
    id: refreshProc
    command: ["omarchy-agent-usage-update", "--limits-only", "claude"]
    onExited: if (!statsProc.running) statsProc.running = true
  }

  // Reads local files only; the usage file itself is refreshed by Omarchy's
  // Agents widget. Faster while the card is open so countdowns move.
  Timer {
    interval: root.popupOpen ? 5000 : 20000
    repeat: true
    triggeredOnStart: true
    running: root.visible && !!root.bar && !root.bar.sessionLocked
    onTriggered: if (!statsProc.running) statsProc.running = true
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.hot
    text: {
      var t = "󰙴"
      if (root.sessionWindow) t += " " + root.pct(root.sessionWindow.percent)
      if (root.weekWindow) t += " · " + root.pct(root.weekWindow.percent)
      if (root.sessions.length > 0) t += "  󰆍 " + root.sessions.length
      return t
    }
    tooltipText: root.popupOpen ? "" : strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (!refreshProc.running) refreshProc.running = true
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen && !statsProc.running) statsProc.running = true
      }
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }

  component Dim: Label {
    color: Qt.darker(root.fg, 1.5)
    font.pixelSize: Style.font.caption
    width: parent.width
    elide: Text.ElideRight
  }

  component Section: Label {
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }

  component Meter: Rectangle {
    id: meter
    property real fraction: 0
    property bool hot: false
    width: parent.width
    height: Style.space(4)
    radius: height / 2
    color: Style.normalFillFor(root.fg, Commons.Color.accent)
    Rectangle {
      height: parent.height
      radius: parent.radius
      width: parent.width * Math.max(0, Math.min(1, meter.fraction))
      color: meter.hot ? Commons.Color.urgent : Commons.Color.accent
      Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    }
  }

  component Pair: Item {
    id: pair
    property string label
    property string value
    property bool hot: false
    width: parent.width
    height: valueText.implicitHeight
    Label { text: pair.label; color: Qt.darker(root.fg, 1.3); width: parent.width - valueText.implicitWidth - Style.space(8); elide: Text.ElideRight }
    Label { id: valueText; anchors.right: parent.right; text: pair.value; color: pair.hot ? Commons.Color.urgent : root.fg }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Row {
        spacing: Style.space(8)
        width: parent.width
        Label { text: "󰙴"; font.pixelSize: Style.font.title; anchors.verticalCenter: parent.verticalCenter }
        Column {
          width: parent.width - Style.space(30)
          Section { text: strings.t("title") }
          Dim { text: root.plan !== "" ? strings.t("plan").arg(root.plan) : ""; visible: text !== "" }
        }
      }

      Dim {
        visible: root.loaded && !root.hasLimits
        text: strings.t("noData")
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
      }

      Repeater {
        model: root.windows
        delegate: Column {
          required property var modelData
          readonly property bool isWeek: /week|7.?d/i.test(modelData.label)
          width: column.width
          spacing: Style.space(3)
          Pair {
            label: root.windowTitle(modelData.label)
            value: root.pct(modelData.percent)
            hot: modelData.percent >= root.hotFraction
          }
          Meter { fraction: modelData.percent; hot: modelData.percent >= root.hotFraction }
          Dim { text: root.resetText(modelData.resetsAt, isWeek ? "ddd HH:mm" : "HH:mm") }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(4)
        visible: root.hasLimits
        Item { width: 1; height: Style.space(2) }
        Section { text: strings.t("today") }
        Pair { label: strings.t("prompts"); value: Commons.I18n.formatNumber(root.todayPrompts) }
        Pair { label: strings.t("tokens"); value: root.compact(root.todayTokens) }
      }

      Column {
        width: parent.width
        spacing: Style.space(4)
        Item { width: 1; height: Style.space(2) }
        Section {
          text: root.sessions.length > 0
            ? strings.tn("sessions", root.sessions.length).arg(Commons.I18n.formatNumber(root.sessions.length))
            : strings.t("noSessions")
          font.pixelSize: root.sessions.length > 0 ? Style.font.subtitle : Style.font.body
          font.bold: root.sessions.length > 0
        }
        Repeater {
          model: root.sessions
          delegate: Pair {
            required property var modelData
            label: "󰆍  " + modelData.name
            value: root.duration(modelData.seconds * 1000)
          }
        }
      }

      Dim {
        horizontalAlignment: Text.AlignHCenter
        visible: root.hasLimits
        color: root.stale ? Commons.Color.urgent : Qt.darker(root.fg, 1.6)
        text: root.stale ? strings.t("stale")
          : (root.updatedAt > 0 ? strings.t("updated").arg(root.duration(root.now - root.updatedAt)) : "")
          + "  ·  " + strings.t("hint")
      }
    }
  }
}
