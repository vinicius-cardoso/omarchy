import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "vinicius-cardoso.sysmon"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Temperatures from which the reading turns to the urgent color.
  readonly property real cpuHot: 85
  readonly property real gpuHot: 83

  readonly property color fg: root.bar ? root.bar.foreground : Commons.Color.foreground
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family

  property bool popupOpen: false
  function close() { popupOpen = false }

  property bool loaded: false
  property string cpuName: ""
  property real cpuUsage: 0
  property real cpuTemp: 0
  property real cpuFreqAvg: 0
  property real cpuFreqMax: 0
  property real cpuFreqRated: 0
  property int cpuThreads: 0
  property real memTotal: 0
  property real memUsed: 0

  property bool hasGpu: false
  property string gpuName: ""
  property real gpuTemp: 0
  property real gpuUsage: 0
  property real gpuClock: 0
  property real gpuClockMax: 0
  property real gpuMemClock: 0
  property real gpuPower: 0
  property real gpuPowerLimit: 0
  property real vramUsed: 0
  property real vramTotal: 0
  property real gpuFan: -1

  property real prevTotal: 0
  property real prevIdle: 0

  readonly property string statsScript: String(Qt.resolvedUrl("stats.sh")).replace(/^file:\/\//, "")

  function num(value) {
    var n = parseFloat(value)
    return isFinite(n) ? n : 0
  }

  function fmt(value, decimals) { return Commons.I18n.formatNumber(value, decimals || 0) }
  function ghz(khz) { return fmt(khz / 1000000, 2) + " GHz" }
  function gib(kib) { return fmt(kib / 1048576, 1) }

  function update(text) {
    var data
    try { data = JSON.parse(String(text || "").trim()) } catch (e) { return }
    if (!data || typeof data !== "object") return

    var total = num(data.cpuTotal), idle = num(data.cpuIdle)
    if (root.prevTotal > 0 && total > root.prevTotal) {
      var dt = total - root.prevTotal
      root.cpuUsage = Math.max(0, Math.min(100, 100 * (dt - (idle - root.prevIdle)) / dt))
    }
    root.prevTotal = total
    root.prevIdle = idle

    root.cpuName = String(data.cpuName || "").slice(0, 80)
    root.cpuTemp = num(data.cpuTemp) / 1000
    root.cpuFreqAvg = num(data.cpuFreqAvg)
    root.cpuFreqMax = num(data.cpuFreqMax)
    root.cpuFreqRated = num(data.cpuFreqRated)
    root.cpuThreads = num(data.cpuThreads)
    root.memTotal = num(data.memTotal)
    root.memUsed = Math.max(0, root.memTotal - num(data.memAvail))

    var g = String(data.gpu || "").split(",").map(function(s) { return s.trim() })
    root.hasGpu = g.length >= 11 && g[0] !== ""
    if (root.hasGpu) {
      root.gpuName = g[0].slice(0, 80)
      root.gpuTemp = num(g[1])
      root.gpuUsage = num(g[2])
      root.gpuClock = num(g[3])
      root.gpuClockMax = num(g[4])
      root.gpuMemClock = num(g[5])
      root.gpuPower = num(g[6])
      root.gpuPowerLimit = num(g[7])
      root.vramUsed = num(g[8])
      root.vramTotal = num(g[9])
      root.gpuFan = isFinite(parseFloat(g[10])) ? parseFloat(g[10]) : -1
    }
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

  // Polls only while the bar is on screen; faster while the card is open.
  Timer {
    interval: root.popupOpen ? 1000 : 3000
    repeat: true
    triggeredOnStart: true
    running: root.visible && !!root.bar && !root.bar.sessionLocked
    onTriggered: if (!statsProc.running) statsProc.running = true
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.cpuTemp >= root.cpuHot || (root.hasGpu && root.gpuTemp >= root.gpuHot)
    text: !root.loaded ? "󰻠"
      : "󰻠 " + root.fmt(root.cpuTemp) + "°" + (root.hasGpu ? "  󰢮 " + root.fmt(root.gpuTemp) + "°" : "")
    tooltipText: root.popupOpen ? "" : strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) { if (root.bar) root.bar.run("omarchy-launch-or-focus-tui btop") }
      else root.popupOpen = !root.popupOpen
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }

  component Header: Row {
    id: header
    property string icon
    property string title
    property string subtitle
    spacing: Style.space(8)
    width: parent.width

    Label {
      text: header.icon
      font.pixelSize: Style.font.title
      anchors.verticalCenter: parent.verticalCenter
    }
    Column {
      width: parent.width - Style.space(30)
      Label { text: header.title; font.pixelSize: Style.font.subtitle; font.bold: true }
      Label {
        text: header.subtitle
        visible: text !== ""
        width: parent.width
        elide: Text.ElideRight
        color: Qt.darker(root.fg, 1.4)
        font.pixelSize: Style.font.caption
      }
    }
  }

  // One reading: label on the left, value on the right, and an optional
  // meter underneath when it has a fraction of a maximum.
  component Stat: Column {
    id: stat
    property string label
    property string value
    property real fraction: -1
    property bool hot: false
    width: parent.width
    spacing: Style.space(3)

    Item {
      width: parent.width
      height: valueText.implicitHeight
      Label { text: stat.label; color: Qt.darker(root.fg, 1.3) }
      Label {
        id: valueText
        anchors.right: parent.right
        text: stat.value
        color: stat.hot ? Commons.Color.urgent : root.fg
      }
    }

    Rectangle {
      visible: stat.fraction >= 0
      width: parent.width
      height: Style.space(4)
      radius: height / 2
      color: Style.normalFillFor(root.fg, Commons.Color.accent)

      Rectangle {
        height: parent.height
        radius: parent.radius
        width: parent.width * Math.max(0, Math.min(1, stat.fraction))
        color: stat.hot ? Commons.Color.urgent : Commons.Color.accent
        Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      }
    }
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

      Header {
        icon: "󰻠"
        title: strings.t("cpu")
        subtitle: root.cpuName
      }
      Stat {
        label: strings.t("usage")
        value: root.fmt(root.cpuUsage) + "%"
        fraction: root.cpuUsage / 100
      }
      Stat {
        label: strings.t("temperature")
        value: root.fmt(root.cpuTemp, 1) + " °C"
        hot: root.cpuTemp >= root.cpuHot
      }
      Stat {
        label: strings.t("clock")
        value: root.ghz(root.cpuFreqAvg)
      }
      Stat {
        label: strings.t("clockPeak")
        value: root.ghz(root.cpuFreqMax) + (root.cpuFreqRated > 0 ? " / " + root.ghz(root.cpuFreqRated) : "")
        fraction: root.cpuFreqRated > 0 ? root.cpuFreqMax / root.cpuFreqRated : -1
      }
      Stat {
        label: strings.t("ram")
        value: root.gib(root.memUsed) + " / " + root.gib(root.memTotal) + " GiB"
        fraction: root.memTotal > 0 ? root.memUsed / root.memTotal : -1
      }

      Item { width: 1; height: Style.space(4); visible: root.hasGpu }

      Column {
        width: parent.width
        spacing: Style.space(8)
        visible: root.hasGpu

        Header {
          icon: "󰢮"
          title: strings.t("gpu")
          subtitle: root.gpuName
        }
        Stat {
          label: strings.t("usage")
          value: root.fmt(root.gpuUsage) + "%"
          fraction: root.gpuUsage / 100
        }
        Stat {
          label: strings.t("temperature")
          value: root.fmt(root.gpuTemp, 1) + " °C"
          hot: root.gpuTemp >= root.gpuHot
        }
        Stat {
          label: strings.t("clock")
          value: root.fmt(root.gpuClock) + (root.gpuClockMax > 0 ? " / " + root.fmt(root.gpuClockMax) : "") + " MHz"
          fraction: root.gpuClockMax > 0 ? root.gpuClock / root.gpuClockMax : -1
        }
        Stat {
          label: strings.t("memClock")
          value: root.fmt(root.gpuMemClock) + " MHz"
        }
        Stat {
          label: strings.t("power")
          value: root.fmt(root.gpuPower, 1) + (root.gpuPowerLimit > 0 ? " / " + root.fmt(root.gpuPowerLimit) : "") + " W"
          fraction: root.gpuPowerLimit > 0 ? root.gpuPower / root.gpuPowerLimit : -1
        }
        Stat {
          label: strings.t("vram")
          value: root.gib(root.vramUsed * 1024) + " / " + root.gib(root.vramTotal * 1024) + " GiB"
          fraction: root.vramTotal > 0 ? root.vramUsed / root.vramTotal : -1
        }
        Stat {
          visible: root.gpuFan >= 0
          label: strings.t("fan")
          value: root.fmt(root.gpuFan) + "%"
          fraction: root.gpuFan / 100
        }
      }

      Label {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: strings.t("hint")
        color: Qt.darker(root.fg, 1.6)
        font.pixelSize: Style.font.caption
      }
    }
  }
}
