import QtQuick
import qs.Commons
import qs.Ui

Rectangle {
  id: root

  required property var cell
  property bool focused: false
  property color foreground: "#cacccc"
  property color accent: "#6EC8FF"
  property string fontFamily: Style.font.family
  property string emptyLabel: ""

  readonly property bool isMain: cell && cell.kind === "main"
  readonly property bool isPillar: cell && (cell.kind === "pillar" || cell.kind === "echo")
  readonly property bool isAction: cell && cell.kind === "action"
  readonly property bool checked: cell && cell.checked === true
  readonly property string label: cell && cell.text ? String(cell.text) : ""
  readonly property color tint: cell && cell.tint ? String(cell.tint) : accent
  readonly property bool hot: hover.hovered || focused

  signal clicked()
  signal doubleClicked()
  signal hovered()

  radius: Style.cornerRadius * 0.55
  color: {
    if (isMain) return Util.alpha(tint, hot ? 0.30 : 0.18)
    if (isPillar) return Util.alpha(tint, hot ? 0.24 : 0.14)
    if (checked) return Util.alpha(tint, hot ? 0.28 : 0.18)
    return Util.alpha(tint, hot ? 0.12 : 0.05)
  }
  border.width: hot ? 2 : 1
  border.color: hot
    ? tint
    : Util.alpha(tint, isMain || isPillar ? 0.45 : 0.22)

  Behavior on color {
    ColorAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic }
  }
  Behavior on border.color {
    ColorAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic }
  }

  // Thin top accent rail — keeps the grid readable without filling every cell.
  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    height: 2
    radius: 1
    visible: root.isMain || root.isPillar || root.checked
    color: Util.alpha(root.tint, root.isMain ? 0.95 : 0.75)
  }

  // Checked marker — corner pip, not a full checkbox row that steals text space.
  Rectangle {
    visible: root.isAction && root.checked
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: Style.space(4)
    width: Style.space(8)
    height: Style.space(8)
    radius: width / 2
    color: root.tint
  }

  Text {
    id: labelText
    anchors.fill: parent
    anchors.margins: Style.space(5)
    anchors.topMargin: (root.isMain || root.isPillar || root.checked) ? Style.space(7) : Style.space(5)
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    elide: Text.ElideRight
    maximumLineCount: {
      if (root.isMain) return 5
      if (root.isPillar) return 4
      return 4
    }
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: root.isMain || root.isPillar ? Text.AlignHCenter : Text.AlignLeft
    text: root.label !== "" ? root.label : root.emptyLabel
    color: root.label !== ""
      ? root.foreground
      : Util.alpha(root.foreground, 0.38)
    font.family: root.fontFamily
    font.pixelSize: {
      var len = (root.label !== "" ? root.label : root.emptyLabel).length
      if (root.isMain) {
        if (len > 28) return Math.max(10, Style.font.caption - 1)
        if (len > 16) return Style.font.caption
        return Style.font.body
      }
      if (root.isPillar) {
        if (len > 18) return Math.max(10, Style.font.caption - 1)
        return Style.font.caption
      }
      if (len > 22) return Math.max(9, Style.font.caption - 2)
      if (len > 12) return Math.max(10, Style.font.caption - 1)
      return Style.font.caption
    }
    font.bold: root.isMain || root.isPillar
    font.italic: root.label === ""
  }

  HoverHandler {
    id: hover
    onHoveredChanged: if (hovered) root.hovered()
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton
    hoverEnabled: false
    onClicked: root.clicked()
    onDoubleClicked: root.doubleClicked()
  }
}
