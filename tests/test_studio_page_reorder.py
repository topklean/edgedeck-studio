"""Static and geometry regression guards for Studio page drag-and-drop reordering."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class StudioPageReorderTest(unittest.TestCase):
    def test_page_list_drag_handle_indicator_and_animations(self):
        qml = (ROOT / 'studio/StudioPageList.qml').read_text(encoding='utf-8')
        js = (ROOT / 'studio/PageReorder.js').read_text(encoding='utf-8')

        for fn in ('function slotForY(', 'function targetIndexForSlot(', 'function indicatorCenterY('):
            self.assertIn(fn, js)
        self.assertIn('.pragma library', js)

        for token in (
            'import "PageReorder.js" as PageReorder',
            'required property var win',
            'objectName: "pageDragHandle_" + pageRow.pid',
            'objectName: "pageDropIndicator"',
            'objectName: "pageDragGhost"',
            'leftPadding: 28',
            'move: Transition {',
            'moveDisplaced: Transition {',
            'Behavior on y {',
            'Behavior on opacity {',
            'win.store.movePageTo(pid, target)',
            'ListView.delayRemove:',
            'onClicked:listPanel.deletePageRequested()',
            'win.store.addMonitoringPreset()',
        ):
            self.assertIn(token, qml)

        # Preserve editor palette isolation (never read StudioPalette.colors directly).
        self.assertNotIn('StudioPalette.colors', qml)
        self.assertNotIn('store.theme', qml)


if __name__ == '__main__':
    unittest.main()
