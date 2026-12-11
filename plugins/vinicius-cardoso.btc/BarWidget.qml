import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "vinicius-cardoso.btc"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property color fg: root.bar ? root.bar.foreground : Commons.Color.foreground
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
  // Gains in green, losses in red. The theme's own accent and red are used
  // when they really are green and red; some themes make every color a shade
  // of one hue (red included), and then a plain green or red stands in.
  readonly property color upColor: isHue(Commons.Color.accent, 0.20, 0.46) ? Commons.Color.accent : "#5fd38d"
  readonly property color downColor: isHue(Commons.Color.urgent, 0.95, 1.0) || isHue(Commons.Color.urgent, 0.0, 0.04) ? Commons.Color.urgent : "#ff6b6b"

  // Hue in turns (0 = red, 1/3 = green); greys have no hue.
  function isHue(c, from, to) {
    var h = c.hslHue
    return c.hslSaturation > 0.25 && h >= from && h <= to
  }

  property bool popupOpen: false
  function close() { popupOpen = false }

  // Live price, refreshed every minute while the bar is on screen.
  property bool hasPrice: false
  property bool priceError: false
  property real price: 0
  property real change24: 0
  property real high24: 0
  property real low24: 0
  property real volume24: 0
  property double priceTime: 0

  // Reference prices and averages, refreshed every 30 minutes.
  property bool hasHistory: false
  property var ago: ({})
  property real ma50d: 0
  property real ma200d: 0
  property real ma200w: 0
  property real ath: 0
  property double athTime: 0
  property real high52w: 0
  property real low52w: 0
  property double historyTime: 0

  readonly property var periods: ["d1", "w1", "m1", "m3", "ytd", "y1", "y5"]
  readonly property string script: String(Qt.resolvedUrl("btc.sh")).replace(/^file:\/\//, "")

  function num(v) { var n = Number(v); return isFinite(n) && n > 0 ? n : 0 }
  function locale() { return Qt.locale(Commons.I18n.formatLocale) }
  function money(v, decimals) { return "$" + Number(v).toLocaleString(locale(), "f", decimals === undefined ? 0 : decimals) }
  function signed(pct) {
    return (pct > 0 ? "+" : pct < 0 ? "−" : "") + Commons.I18n.formatNumber(Math.abs(pct), Math.abs(pct) >= 100 ? 0 : 1) + "%"
  }
  function changeFrom(ref) { return ref > 0 && price > 0 ? (price / ref - 1) * 100 : NaN }
  function toneOf(pct) { return !isFinite(pct) || pct === 0 ? root.fg : (pct > 0 ? root.upColor : root.downColor) }

  function parse(text) {
    var data
    try { data = JSON.parse(String(text || "").trim()) } catch (e) { return null }
    return data && typeof data === "object" && !Array.isArray(data) ? data : null
  }

  function updatePrice(text) {
    var d = parse(text)
    if (!d || d.error || !num(d.price)) { root.priceError = true; return }
    root.priceError = false
    root.price = num(d.price)
    root.change24 = isFinite(Number(d.change24)) ? Number(d.change24) : 0
    root.high24 = num(d.high24)
    root.low24 = num(d.low24)
    root.volume24 = num(d.volume24)
    root.priceTime = num(d.time) * 1000
    root.hasPrice = true
  }

  function updateHistory(text) {
    var d = parse(text)
    if (!d || d.error || typeof d.ago !== "object") return
    var a = {}
    for (var i = 0; i < periods.length; i++) a[periods[i]] = num(d.ago[periods[i]])
    root.ago = a
    root.ma50d = num(d.ma50d)
    root.ma200d = num(d.ma200d)
    root.ma200w = num(d.ma200w)
    root.ath = num(d.ath)
    root.athTime = num(d.athTime) * 1000
    root.high52w = num(d.high52w)
    root.low52w = num(d.low52w)
    root.historyTime = num(d.time) * 1000
    root.hasHistory = true
  }

  function refreshPrice() { if (!priceProc.running) priceProc.running = true }
  function refreshHistory() { if (!historyProc.running) historyProc.running = true }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: priceProc
    command: ["bash", root.script, "price"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.updatePrice(text) }
  }

  Process {
    id: historyProc
    command: ["bash", root.script, "history"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.updateHistory(text) }
  }

  readonly property bool polling: root.visible && !!root.bar && !root.bar.sessionLocked

  Timer {
    interval: 60000
    repeat: true
    triggeredOnStart: true
    running: root.polling
    onTriggered: root.refreshPrice()
  }

  Timer {
    interval: 30 * 60000
    repeat: true
    triggeredOnStart: true
    running: root.polling
    onTriggered: root.refreshHistory()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: !root.hasPrice ? "󰠓 —"
      : "󰠓 " + root.money(root.price) + "  " + (root.change24 >= 0 ? "▲" : "▼") + root.signed(root.change24).replace(/^[+−]/, "")
    tooltipText: root.popupOpen ? "" : strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.refreshPrice()
        root.refreshHistory()
        return
      }
      root.popupOpen = !root.popupOpen
      if (root.popupOpen) {
        root.refreshPrice()
        if (Date.now() - root.historyTime > 10 * 60000) root.refreshHistory()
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
  }

  component Section: Label {
    topPadding: Style.space(4)
    font.pixelSize: Style.font.subtitle
    font.bold: true
  }

  component Pair: Item {
    id: pair
    property string label
    property string value
    property string note
    property color valueColor: root.fg
    width: parent.width
    height: valueText.implicitHeight
    Label { text: pair.label; color: Qt.darker(root.fg, 1.3) }
    Row {
      anchors.right: parent.right
      spacing: Style.space(8)
      Dim { text: pair.note; visible: text !== ""; anchors.baseline: valueText.baseline }
      Label { id: valueText; text: pair.value; color: pair.valueColor }
    }
  }

  // A low–high range with a marker where the price sits in it.
  component Range: Column {
    id: range
    property string label
    property real low: 0
    property real high: 0
    width: parent.width
    spacing: Style.space(3)
    Pair { label: range.label; value: root.money(range.low) + " – " + root.money(range.high) }
    Rectangle {
      width: parent.width
      height: Style.space(4)
      radius: height / 2
      color: Style.normalFillFor(root.fg, Commons.Color.accent)
      Rectangle {
        readonly property real f: range.high > range.low ? Math.max(0, Math.min(1, (root.price - range.low) / (range.high - range.low))) : 0
        width: Style.space(8)
        height: parent.height + Style.space(4)
        radius: Style.space(2)
        anchors.verticalCenter: parent.verticalCenter
        x: f * (parent.width - width)
        color: Commons.Color.accent
        Behavior on x { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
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
      spacing: Style.space(6)

      Row {
        spacing: Style.space(8)
        width: parent.width
        Label { text: "󰠓"; font.pixelSize: Style.font.title; anchors.verticalCenter: parent.verticalCenter }
        Column {
          Label { text: strings.t("title"); font.pixelSize: Style.font.subtitle; font.bold: true }
          Dim { text: strings.t("source") }
        }
      }

      Row {
        spacing: Style.space(10)
        visible: root.hasPrice
        Label {
          text: root.money(root.price, 2)
          font.pixelSize: Math.round(Style.font.title * 1.6)
          font.bold: true
        }
        Label {
          anchors.baseline: parent.children[0].baseline
          text: root.signed(root.change24) + " 24h"
          color: root.toneOf(root.change24)
        }
      }

      Dim {
        visible: root.priceError
        text: strings.t("error")
        color: Commons.Color.urgent
      }

      Range { visible: root.hasPrice; label: strings.t("range24"); low: root.low24; high: root.high24 }
      Pair {
        visible: root.hasPrice
        label: strings.t("volume24")
        value: Number(root.volume24).toLocaleString(root.locale(), "f", 0) + " BTC"
      }

      Column {
        width: parent.width
        spacing: Style.space(6)
        visible: root.hasHistory && root.hasPrice

        Section { text: strings.t("performance") }
        Repeater {
          model: root.periods
          delegate: Pair {
            required property string modelData
            readonly property real pct: root.changeFrom(root.ago[modelData] || 0)
            visible: isFinite(pct)
            label: strings.t(modelData)
            note: root.money(root.ago[modelData] || 0)
            value: root.signed(pct)
            valueColor: root.toneOf(pct)
          }
        }

        Section { text: strings.t("averages") }
        Repeater {
          model: ["ma50d", "ma200d", "ma200w"]
          delegate: Pair {
            required property string modelData
            readonly property real avg: root[modelData]
            readonly property real pct: root.changeFrom(avg)
            visible: avg > 0
            label: strings.t(modelData)
            note: root.money(avg)
            value: root.signed(pct)
            valueColor: root.toneOf(pct)
          }
        }

        Section { text: strings.t("levels") }
        Pair {
          label: strings.t("ath")
          note: root.athTime > 0 ? root.locale().toString(new Date(root.athTime), "MMM yyyy") : ""
          value: root.money(root.ath)
        }
        Pair {
          label: strings.t("fromAth")
          value: root.signed(root.changeFrom(root.ath))
          valueColor: root.toneOf(root.changeFrom(root.ath))
        }
        Range { label: strings.t("range52w"); low: root.low52w; high: root.high52w }
        Pair {
          label: strings.t("sats")
          value: Number(Math.round(1e8 / root.price)).toLocaleString(root.locale(), "f", 0)
        }
      }

      Dim {
        width: parent.width
        topPadding: Style.space(4)
        horizontalAlignment: Text.AlignHCenter
        visible: root.priceTime > 0
        text: strings.t("updated").arg(root.locale().toString(new Date(root.priceTime), "HH:mm")) + "  ·  " + strings.t("hint")
      }
    }
  }
}
