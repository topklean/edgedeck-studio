"""Static and geometry regression guards for Studio page actions, inline rename, drag-and-drop and hidden delay config."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class StudioPageReorderTest(unittest.TestCase):
    def test_page_list_drag_handle_shadows_and_animations(self):
        qml = (ROOT / 'studio/StudioPageList.qml').read_text(encoding='utf-8')
        js = (ROOT / 'studio/PageReorder.js').read_text(encoding='utf-8')
        store = (ROOT / 'core/DashboardStore.qml').read_text(encoding='utf-8')
        prefs = (ROOT / 'studio/StudioPreferences.qml').read_text(encoding='utf-8')
        win = (ROOT / 'studio/StudioWindow.qml').read_text(encoding='utf-8')

        for fn in (
            'function slotForY(',
            'function targetIndexForSlot(',
            'function targetIndexForTopY(',
            'function rowShiftY(',
            'function indicatorCenterY(',
        ):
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
            'objectName: "pageOriginShadow"',
            'objectName: "pageTargetShadow"',
            'objectName: "pageOriginMarker"',
            'objectName: "pageDragHandle_" + pageRow.pid',
            'objectName: "pageHoverTimer_" + pageRow.pid',
            'objectName: "pageHoverActions_" + pageRow.pid',
            'objectName: "pageRowDuplicate_" + pageRow.pid',
            'objectName: "pageRowMoveDown_" + pageRow.pid',
            'objectName: "pageRowMoveUp_" + pageRow.pid',
            'objectName: "pageRowDelete_" + pageRow.pid',
            'objectName: "pageRenameButton_" + pageRow.pid',
            'objectName: "pageInlineRenameField_" + pageRow.pid',
            'objectName: "pageRenameConfirm_" + pageRow.pid',
            'objectName: "pageDragGhost"',
            'objectName: "pageRowVisual_" + pageRow.pid',
            'win.pageHoverActionsDelayMs',
            'PageReorder.targetIndexForTopY(',
            'PageReorder.rowShiftY(',
            'readonly property bool listScrollable: pageList.contentHeight > pageList.height + 1',
            'boundsBehavior: Flickable.StopAtBounds',
            'interactive: !pageListContainer.dragActive && !pageListContainer.settling && pageListContainer.listScrollable',
            'y: pageRow.visualShiftY',
            'HoverHandler { id: rowHover }',
            '!pageListContainer.dragActive',
            'id: dragStartAnim',
            'id: settleAnim',
            'Easing.OutBack',
            'color: "transparent"',
            'border.width: 0',
            'to: 0.58',
            'to: 0.94',
            'leftPadding: 26',
            'rightPadding: 28',
            'move: Transition {',
            'moveDisplaced: Transition {',
            'Behavior on y {',
            'Behavior on opacity {',
            'win.store.movePageTo(pid, target)',
            'win.store.renamePage(value, pid)',
            'win.store.duplicatePage(targetPid)',
            'ListView.delayRemove:',
            'onClicked:listPanel.deletePageRequested()',
            'win.store.addMonitoringPreset()',
        ):
            self.assertIn(token, qml)

        # Hidden config key in studio.ini (no GUI control exposed yet).
        self.assertIn('property alias hoverActionsDelayMs: settings.hoverActionsDelayMs', prefs)
        self.assertIn('property int hoverActionsDelayMs: 2000', prefs)
        self.assertIn('readonly property int pageHoverActionsDelayMs:', win)
        self.assertIn('studioPrefs.hoverActionsDelayMs', win)
        for gui_file in ('studio/GlobalSettings.qml', 'studio/AppearanceSettings.qml', 'studio/StudioThemeSettings.qml'):
            self.assertNotIn('hoverActionsDelayMs', (ROOT / gui_file).read_text(encoding='utf-8'))

        # Old bottom rename field and bottom helper texts must stay removed.
        self.assertNotIn('Nom de la page', qml)
        self.assertNotIn('id:pageTitle', qml)
        self.assertNotIn('Ajoute une page de monitoring sans remplacer les autres.', qml)
        self.assertNotIn('Swipe horizontal sur l’EDGE.', qml)
        self.assertNotIn('StudioSmallText', qml)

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
