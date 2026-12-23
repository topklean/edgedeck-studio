"""Static and geometry regression guards for Studio page actions, inline rename and drag-and-drop."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class StudioPageReorderTest(unittest.TestCase):
    def test_page_list_drag_handle_indicator_and_animations(self):
        qml = (ROOT / 'studio/StudioPageList.qml').read_text(encoding='utf-8')
        js = (ROOT / 'studio/PageReorder.js').read_text(encoding='utf-8')
        store = (ROOT / 'core/DashboardStore.qml').read_text(encoding='utf-8')

        for fn in ('function slotForY(', 'function targetIndexForSlot(', 'function indicatorCenterY('):
            self.assertIn(fn, js)
        self.assertIn('.pragma library', js)

        for token in (
            'import "PageReorder.js" as PageReorder',
            'required property var win',
            'objectName: "pageActionBar"',
            'objectName: "newPageButton"',
            'objectName: "duplicatePageButton"',
            'objectName: "movePageUpButton"',
            'objectName: "movePageDownButton"',
            'objectName: "deletePageButton"',
            'objectName: "pageDragHandle_" + pageRow.pid',
            'objectName: "pageRenameButton_" + pageRow.pid',
            'objectName: "pageInlineRenameField_" + pageRow.pid',
            'objectName: "pageRenameConfirm_" + pageRow.pid',
            'objectName: "pageDropIndicator"',
            'objectName: "pageDragGhost"',
            'leftPadding: 28',
            'rightPadding: 28',
            'move: Transition {',
            'moveDisplaced: Transition {',
            'Behavior on y {',
            'Behavior on opacity {',
            'win.store.movePageTo(pid, target)',
            'win.store.renamePage(value, pid)',
            'win.store.duplicatePage(win.store.currentPage)',
            'ListView.delayRemove:',
            'onClicked:listPanel.deletePageRequested()',
            'win.store.addMonitoringPreset()',
        ):
            self.assertIn(token, qml)

        # Old bottom rename field and monitoring helper text must stay removed.
        self.assertNotIn('Nom de la page', qml)
        self.assertNotIn('id:pageTitle', qml)
        self.assertNotIn('Ajoute une page de monitoring sans remplacer les autres.', qml)

        # Verify action toolbar sits above the page list container.
        self.assertLess(qml.index('id: pageActionBar'), qml.index('id: pageListContainer'))

        # Verify all 7 action SVG icons exist and are valid SVG markup.
        for icon in ('page-add', 'page-duplicate', 'arrow-up', 'arrow-down', 'trash', 'edit', 'check'):
            svg = ROOT / 'studio/icons/actions' / f'{icon}.svg'
            self.assertTrue(svg.is_file(), svg)
            self.assertIn('<svg', svg.read_text(encoding='utf-8'))

        # Verify DashboardStore supports targeted rename and M04-aware page duplication.
        self.assertIn('function renamePage(value, id)', store)
        self.assertIn('function duplicatePage(id)', store)
        self.assertIn('if (s.single) { skippedSingle++; continue }', store)
        self.assertIn('pages.insert(srcIdx + 1, {pid: newPid, name: copyName})', store)

        # Preserve editor palette isolation (never read StudioPalette.colors directly).
        self.assertNotIn('StudioPalette.colors', qml)
        self.assertNotIn('store.theme', qml)


if __name__ == '__main__':
    unittest.main()
