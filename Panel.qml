pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Harada.js" as Harada

Panel {
  id: root
  moduleName: "omarada"
  ipcTarget: "omarada"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  readonly property color contentForeground: bar ? bar.foreground : "#cacccc"
  readonly property color contentAccent: "#6EC8FF"
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string storeDir: Quickshell.env("HOME") + "/.local/state/omarchy/omarada"
  readonly property string storePath: storeDir + "/chart.json"
  readonly property string markdownPath: storeDir + "/chart.md"

  property var chart: Harada.emptyChart()
  property string day: Harada.todayKey()
  property int focusRow: 4
  property int focusCol: 4
  property bool storeReady: false
  property bool jsonMissing: false
  property bool markdownChecked: false
  property bool markdownExists: false
  property bool jsonSaveInFlight: false
  property bool markdownSaveInFlight: false
  property bool jsonLastWriteFailed: false
  property bool markdownStateKnown: false
  property bool markdownLastWriteFailed: false
  property bool hasActiveMarkdown: false
  property string activeMarkdown: ""
  property bool queuedSave: false
  property string queuedJson: ""
  property string queuedMarkdown: ""
  property string storeError: ""
  property bool applyingOwnWrite: false
  property bool editing: false
  property string editDraft: ""

  readonly property bool canEdit: root.storeReady && (root.storeError === "" || root.storeError === "save")

  readonly property int todayCount: Harada.checkedCount(chart, day)
  readonly property var cells: Harada.gridModel(chart, day)
  readonly property var focusInfo: Harada.cellInfo(focusRow, focusCol)
  readonly property bool formFocused: editing && editField.activeFocus
  readonly property color focusTint: {
    var info = root.focusInfo
    if (!info) return root.contentAccent
    return Harada.tintFor(info)
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function clearSaveQueue() {
    root.queuedSave = false
    root.queuedJson = ""
    root.queuedMarkdown = ""
  }

  function startMarkdownSave(mdText) {
    // Quickshell's FileView.setText() returns without emitting saved/saveFailed
    // when the text matches its cached state. Treat an unchanged recovery copy
    // as already complete (unless the last write of that exact content failed)
    // so markdownSaveInFlight never gets stuck.
    if (root.markdownStateKnown && markdownFile.text() === mdText) {
      if (root.markdownLastWriteFailed) root.storeError = "save"
      return false
    }
    root.markdownSaveInFlight = true
    markdownFile.setText(mdText)
    return root.markdownSaveInFlight
  }

  function flushSaveQueue() {
    // Serialize saves so each Markdown recovery write strictly follows
    // the exact primary JSON write it belongs to, never a newer edit.
    while (!root.jsonSaveInFlight && !root.markdownSaveInFlight && root.queuedSave) {
      if (!root.canEdit) {
        root.clearSaveQueue()
        return
      }
      var jsonText = root.queuedJson
      var mdText = root.queuedMarkdown
      root.clearSaveQueue()
      if (jsonFile.text() === jsonText) {
        // Quickshell's FileView.setText() returns without emitting saved/saveFailed
        // when the text matches its cached state. Treat unchanged JSON as already
        // saved unless the previous write of that exact content failed.
        if (root.jsonLastWriteFailed) {
          root.storeError = "save"
          continue
        }
        root.storeError = ""
        root.jsonMissing = false
        if (root.startMarkdownSave(mdText)) return
        continue
      }
      root.storeError = ""
      root.activeMarkdown = mdText
      root.hasActiveMarkdown = true
      root.jsonSaveInFlight = true
      root.applyingOwnWrite = true
      jsonFile.setText(jsonText)
      return
    }
  }

  function persist() {
    if (!root.canEdit) return
    var normalized = Harada.normalizeChart(root.chart)
    root.chart = normalized
    root.queuedJson = Harada.serialize(normalized)
    root.queuedMarkdown = Harada.markdown(normalized, root.day)
    root.queuedSave = true
    root.flushSaveQueue()
  }

  function moveFocus(dx, dy) {
    var row = Math.max(0, Math.min(8, root.focusRow + dy))
    var col = Math.max(0, Math.min(8, root.focusCol + dx))
    root.focusRow = row
    root.focusCol = col
  }

  function focusCell(row, col) {
    root.focusRow = row
    root.focusCol = col
  }

  function emptyHintFor(info) {
    if (!info) return strings.t("empty")
    if (info.kind === "main") return strings.t("placeholder.main")
    if (info.kind === "pillar" || info.kind === "echo") {
      return strings.t(Harada.defaultPillarKey(info.pillarId))
    }
    if (info.kind === "action") return strings.t("placeholder.action")
    return strings.t("empty")
  }

  function currentText() {
    return Harada.cellLabel(root.chart, root.focusInfo, root.day)
  }

  function beginEdit() {
    if (!root.canEdit) return
    var info = root.focusInfo
    if (!info || info.kind === "empty") return
    root.editDraft = root.currentText()
    root.editing = true
    Qt.callLater(function() {
      editField.forceActiveFocus()
      editField.selectAll()
    })
  }

  function cancelEdit() {
    root.editing = false
    root.editDraft = ""
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function commitEdit() {
    if (!root.canEdit) {
      root.cancelEdit()
      return
    }
    var info = root.focusInfo
    if (!info) {
      root.cancelEdit()
      return
    }
    if (info.kind === "main") {
      root.chart = Harada.setMainGoal(root.chart, root.editDraft)
    } else if (info.kind === "pillar" || info.kind === "echo") {
      root.chart = Harada.setPillarTitle(root.chart, info.pillarId, root.editDraft)
    } else if (info.kind === "action") {
      root.chart = Harada.setActionText(root.chart, info.pillarId, info.actionIndex, root.editDraft)
    }
    root.persist()
    root.cancelEdit()
  }

  function toggleFocusedCheck() {
    if (!root.canEdit) return
    var info = root.focusInfo
    if (!info || info.kind !== "action") return
    root.chart = Harada.toggleCheck(root.chart, root.day, info.pillarId, info.actionIndex)
    root.persist()
  }

  function activateFocused() {
    var info = root.focusInfo
    if (!info) return
    if (info.kind === "action") root.toggleFocusedCheck()
    else root.beginEdit()
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  function refreshDay() {
    root.day = Harada.todayKey()
  }

  function roleLabel(info) {
    if (!info) return ""
    if (info.kind === "main") return strings.t("edit.main")
    if (info.kind === "pillar" || info.kind === "echo") return strings.t("edit.pillar")
    if (info.kind === "action") return strings.t("edit.action")
    return ""
  }

  Timer {
    id: dayTimer
    interval: 60000
    running: root.opened
    repeat: true
    onTriggered: root.refreshDay()
  }

  onOpenedChanged: if (opened) {
    root.refreshDay()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  FileView {
    id: jsonFile
    path: root.storePath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      if (root.applyingOwnWrite) {
        root.applyingOwnWrite = false
        return
      }
      root.jsonMissing = false
      root.jsonLastWriteFailed = false
      root.markdownChecked = true
      var parsed = Harada.parseStoreResult(text())
      if (parsed.ok) {
        root.chart = parsed.chart
        root.storeError = ""
        root.storeReady = true
      } else {
        // Keep saving paused so a malformed chart.json never overwrites
        // saved goals, history, or the chart.md recovery copy.
        root.clearSaveQueue()
        root.storeError = "parse"
        root.storeReady = false
      }
    }
    onLoadFailed: function(error) {
      if (root.jsonSaveInFlight || root.markdownSaveInFlight) return
      root.applyingOwnWrite = false
      root.jsonLastWriteFailed = false
      root.clearSaveQueue()
      if (error === FileViewError.FileNotFound) {
        // Before allowing edits on a missing chart.json, check whether the
        // Markdown recovery copy exists so we never silently overwrite it.
        root.jsonMissing = true
        root.markdownChecked = false
        root.markdownExists = false
        root.storeReady = false
        root.storeError = ""
        markdownFile.reload()
      } else {
        root.jsonMissing = false
        root.storeError = "read"
        root.storeReady = false
      }
    }
    onSaved: {
      root.jsonMissing = false
      root.jsonSaveInFlight = false
      root.applyingOwnWrite = false
      root.jsonLastWriteFailed = false
      var shouldWriteMd = root.hasActiveMarkdown
      var mdText = root.activeMarkdown
      root.activeMarkdown = ""
      root.hasActiveMarkdown = false
      if (shouldWriteMd) {
        if (root.startMarkdownSave(mdText)) return
      }
      root.flushSaveQueue()
    }
    onSaveFailed: {
      root.jsonSaveInFlight = false
      root.applyingOwnWrite = false
      root.jsonLastWriteFailed = true
      root.activeMarkdown = ""
      root.hasActiveMarkdown = false
      root.storeError = "save"
      root.flushSaveQueue()
    }
    onFileChanged: if (!root.applyingOwnWrite) reload()
  }

  FileView {
    id: markdownFile
    path: root.markdownPath
    watchChanges: false
    atomicWrites: true
    printErrors: false
    onLoaded: {
      root.markdownStateKnown = true
      root.markdownLastWriteFailed = false
      if (root.jsonMissing && !root.markdownChecked) {
        root.clearSaveQueue()
        root.markdownChecked = true
        root.markdownExists = true
        root.storeError = "recovery"
        root.storeReady = false
      }
    }
    onLoadFailed: function(error) {
      if (error === FileViewError.FileNotFound) {
        root.markdownStateKnown = true
        root.markdownLastWriteFailed = false
      }
      if (root.jsonMissing && !root.markdownChecked) {
        root.markdownChecked = true
        if (error === FileViewError.FileNotFound) {
          root.markdownExists = false
          root.chart = Harada.emptyChart()
          root.storeError = ""
          root.storeReady = true
        } else {
          // Cannot verify chart.md is absent; stay read-only to protect it.
          root.clearSaveQueue()
          root.markdownExists = true
          root.storeError = "recovery"
          root.storeReady = false
        }
      }
    }
    onSaved: {
      root.markdownStateKnown = true
      root.markdownLastWriteFailed = false
      root.markdownSaveInFlight = false
      root.flushSaveQueue()
    }
    onSaveFailed: {
      root.markdownStateKnown = true
      root.markdownLastWriteFailed = true
      root.markdownSaveInFlight = false
      root.storeError = "save"
      root.flushSaveQueue()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(980))
    readonly property real usableCardHeight: {
      var screenH = panel.screenH
      var barH = panel.barH
      var strip = (root.bar && Number(root.bar.barSize) > 0) ? Number(root.bar.barSize) : 0
      if (screenH <= 0) return Style.space(900)
      if ((barH >= screenH || panel.availableCardHeight < Style.space(280)) && strip > 0)
        return Math.max(Style.space(700), screenH - (strip + panel.gap + panel.margin))
      return Math.max(panel.availableCardHeight, Style.space(700))
    }
    contentHeight: Math.round(Math.min(
      panel.usableCardHeight,
      Math.max(Style.space(760), Math.round(panel.usableCardHeight * 0.94))
    ))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: root.formFocused
      onCloseRequested: {
        if (root.editing) root.cancelEdit()
        else root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onMoveRequested: function(dx, dy) {
        if (root.editing) return
        root.moveFocus(dx, dy)
      }
      onActivateRequested: function(modifiers) {
        if (root.editing) return
        root.activateFocused()
      }
      onDeleteRequested: {
        if (root.editing) return
        root.toggleFocusedCheck()
      }

      Column {
        id: content
        width: parent.width
        spacing: Style.space(8)

        Item {
          id: header
          width: parent.width
          height: Math.max(headerTitle.implicitHeight + headerSub.implicitHeight + Style.space(4),
                           headerHints.implicitHeight)

          Column {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Row {
              spacing: Style.space(8)

              Rectangle {
                width: Style.space(8)
                height: Style.space(8)
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                color: root.contentAccent
              }

              Text {
                id: headerTitle
                textFormat: Text.PlainText
                text: strings.t("title")
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.title
                font.bold: true
              }
            }

            Text {
              id: headerSub
              textFormat: Text.PlainText
              text: strings.t("subtitle").arg(I18n.formatNumber(root.todayCount))
              color: Util.alpha(root.contentForeground, 0.68)
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }
          }

          Text {
            id: headerHints
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: strings.t("hints")
            color: Util.alpha(root.contentForeground, 0.50)
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.caption
            horizontalAlignment: Text.AlignRight
          }
        }

        Rectangle {
          id: errorBanner
          visible: root.storeError !== ""
          width: parent.width
          implicitHeight: errorText.implicitHeight + Style.space(12)
          radius: Style.cornerRadius * 0.7
          color: Util.alpha("#FF6B6B", 0.14)
          border.width: 1
          border.color: Util.alpha("#FF6B6B", 0.45)

          Text {
            id: errorText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.space(10)
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            text: root.storeError === "parse"
              ? strings.t("error.parse")
              : (root.storeError === "recovery"
                ? strings.t("error.recovery")
                : (root.storeError === "save" ? strings.t("error.save") : strings.t("error.read")))
            color: "#FF8A8A"
            font.family: root.contentFontFamily
            font.pixelSize: Style.font.caption
          }
        }

        Item {
          id: gridHost
          width: parent.width
          readonly property real chrome: header.height + detailBar.implicitHeight + content.spacing * 2 + (errorBanner.visible ? errorBanner.implicitHeight + content.spacing : 0)
          height: Math.max(Style.space(520),
                           Math.round(panel.contentHeight - panel.verticalContentInset - chrome))
          readonly property real gap: Style.space(3)
          readonly property real cellSize: Math.floor((Math.min(width, height) - gap * 8) / 9)

          // Soft block separators — nine 3x3 windows, like the classic OW64 sheet.
          Item {
            id: blockGuide
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: grid.width
            height: grid.height
            readonly property real block: gridHost.cellSize * 3 + gridHost.gap * 2
            readonly property real stride: gridHost.cellSize * 3 + gridHost.gap * 3

            Repeater {
              model: 9
              Rectangle {
                required property int index
                readonly property int br: Math.floor(index / 3)
                readonly property int bc: index % 3
                x: bc * blockGuide.stride
                y: br * blockGuide.stride
                width: blockGuide.block
                height: blockGuide.block
                radius: Style.cornerRadius * 0.7
                color: "transparent"
                border.width: 1
                border.color: Util.alpha(root.contentForeground, index === 4 ? 0.22 : 0.10)
              }
            }
          }

          Grid {
            id: grid
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            columns: 9
            rows: 9
            spacing: gridHost.gap
            width: gridHost.cellSize * 9 + gridHost.gap * 8
            height: width
            z: 1

            Repeater {
              model: root.cells

              Cell {
                required property var modelData
                width: gridHost.cellSize
                height: gridHost.cellSize
                cell: modelData
                focused: modelData.row === root.focusRow && modelData.col === root.focusCol
                foreground: root.contentForeground
                accent: root.contentAccent
                fontFamily: root.contentFontFamily
                emptyLabel: {
                  if (modelData.kind === "main") return strings.t("placeholder.main")
                  if (modelData.kind === "pillar" || modelData.kind === "echo")
                    return strings.t(Harada.defaultPillarKey(modelData.pillarId))
                  if (modelData.kind === "action") return strings.t("placeholder.action")
                  return strings.t("empty")
                }
                onHovered: {
                  if (root.editing) return
                  root.focusCell(modelData.row, modelData.col)
                }
                onClicked: {
                  root.focusCell(modelData.row, modelData.col)
                  if (modelData.kind === "action") {
                    root.toggleFocusedCheck()
                  } else if (modelData.kind !== "empty") {
                    root.beginEdit()
                  }
                }
                onDoubleClicked: {
                  root.focusCell(modelData.row, modelData.col)
                  root.beginEdit()
                }
              }
            }
          }
        }

        Rectangle {
          id: detailBar
          width: parent.width
          implicitHeight: editorColumn.implicitHeight + Style.space(16)
          radius: Style.cornerRadius
          color: Util.alpha(root.focusTint, root.editing ? 0.14 : 0.08)
          border.width: 1
          border.color: Util.alpha(root.focusTint, root.editing ? 0.45 : 0.28)

          Behavior on color {
            ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
          }
          Behavior on border.color {
            ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
          }

          Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 3
            radius: 1
            color: root.focusTint
          }

          Column {
            id: editorColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(14)
            anchors.rightMargin: Style.space(12)
            spacing: Style.space(8)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.roleLabel(root.focusInfo)
              color: Util.alpha(root.contentForeground, 0.62)
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
            }

            // Always show the full focused cell text — hover updates focus,
            // so long goals like "Become a Kaiju" stay readable here.
            Text {
              id: previewText
              visible: !root.editing
              width: parent.width
              textFormat: Text.PlainText
              wrapMode: Text.WordWrap
              maximumLineCount: 3
              elide: Text.ElideRight
              text: {
                var t = root.currentText()
                return t !== "" ? t : root.emptyHintFor(root.focusInfo)
              }
              color: root.currentText() !== ""
                ? root.contentForeground
                : Util.alpha(root.contentForeground, 0.42)
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.body
              font.bold: root.focusInfo && (root.focusInfo.kind === "main" || root.focusInfo.kind === "pillar" || root.focusInfo.kind === "echo")
              font.italic: root.currentText() === ""

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: root.beginEdit()
              }
            }

            TextField {
              id: editField
              visible: root.editing
              width: parent.width
              enabled: root.editing
              text: root.editing ? root.editDraft : root.currentText()
              placeholderText: root.emptyHintFor(root.focusInfo)
              foreground: root.contentForeground
              font.family: root.contentFontFamily
              onTextChanged: if (root.editing && text !== root.editDraft) root.editDraft = text
              onAccepted: root.commitEdit()
              Keys.onEscapePressed: root.cancelEdit()
            }

            Item {
              visible: root.editing
              width: parent.width
              height: visible ? Math.max(saveButton.implicitHeight, cancelButton.implicitHeight) : 0

              Row {
                anchors.right: parent.right
                spacing: Style.space(8)

                Button {
                  id: cancelButton
                  text: strings.t("cancel")
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  bordered: true
                  onClicked: root.cancelEdit()
                }

                Button {
                  id: saveButton
                  text: strings.t("save")
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  bordered: true
                  onClicked: root.commitEdit()
                }
              }
            }
          }
        }
      }
    }
  }
}
