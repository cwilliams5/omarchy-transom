import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The card behind a menu, styled like Omarchy's popups. Its children stack
// in a column (MenuItemRow, or any Item that fills the width). Taller than
// the room its popup has (maxHeight), the rows scroll.
BorderSurface {
  id: card

  property real contentWidth: Style.space(210)
  default property alias rows: column.data
  // From the popup it's in (AnchoredPopup.availableHeight); 0 means no limit.
  property real maxHeight: {
    var window = card.QsWindow.window
    return window && window.availableHeight > 0 ? window.availableHeight : 0
  }
  readonly property real fullHeight: column.implicitHeight + contentTopInset + contentBottomInset
  readonly property bool scrolls: maxHeight > 0 && fullHeight > maxHeight

  width: contentWidth + contentLeftInset + contentRightInset
  height: scrolls ? maxHeight : fullHeight
  radius: Style.cornerRadius
  color: Commons.Color.popups.background
  borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
  padding: Style.spacing.sm

  // Back to the top: when the menu opens (its popup shows), and when a menu
  // with pages turns one (BarMenu), so a row never opens scrolled away.
  function toTop() { scroller.contentY = 0 }
  property alias contentY: scroller.contentY
  Connections {
    target: card.QsWindow.window
    ignoreUnknownSignals: true
    function onVisibleChanged() {
      var window = card.QsWindow.window
      if (window && window.visible) card.toTop()
    }
  }

  Flickable {
    id: scroller
    x: card.contentLeftInset
    y: card.contentTopInset
    width: card.contentWidth
    height: card.height - card.contentTopInset - card.contentBottomInset
    contentHeight: column.implicitHeight
    clip: card.scrolls
    interactive: card.scrolls
    boundsBehavior: Flickable.StopAtBounds
    // Rows hidden while scrolled down (another page): stay within the end.
    onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))

    Column {
      id: column
      width: card.contentWidth
    }
  }
}
