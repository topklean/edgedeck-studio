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
            'function targetVisualSlot(',
            'function targetIndexForTopY(',
            'function rowShiftY(',
            'function indicatorCenterY(',
        ):
            self.assertIn(fn, js)
        self.assertIn('.pragma library', js)
        self.assertIn('if (index === fromIndex - 1) return 2 * stride', js)
        self.assertNotIn('return -stride', js)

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
            'PageReorder.targetVisualSlot(',
            'PageReorder.targetIndexForTopY(ghostTopContentY, count, listPanel.rowStride, dragFromIndex)',
            'PageReorder.rowShiftY(',
            'readonly property int dragTargetVisualSlot:',
            'footer: Item {',
            'enabled: !pageListContainer.suppressShiftAnim',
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

        # Old bottom rename field, origin cursor marker and bottom helper texts must stay removed.
        self.assertNotIn('pageOriginMarker', qml)
        self.assertNotIn('Nom de la page', qml)
        self.assertNotIn('id:pageTitle', qml)
        self.assertNotIn('Ajoute une page de monitoring sans remplacer les autres.', qml)
        self.assertNotIn('Swipe horizontal sur l’EDGE.', qml)
        self.assertNotIn('StudioSmallText', qml)

        # Verify action toolbar sits above the page list container.
        self.assertLess(qml.index('id: pageActionBar'), qml.index('id: pageListContainer'))

        # Verify all 15 action SVG icons exist and are valid SVG markup.
        for icon in (
            'page-add', 'page-duplicate', 'arrow-up', 'arrow-down', 'trash', 'edit', 'check',
            'panel-collapse-left', 'panel-expand-right', 'dock-left', 'dock-right', 'magnet', 'grid',
            'undo', 'redo',
        ):
            svg = ROOT / 'studio/icons/actions' / f'{icon}.svg'
            self.assertTrue(svg.is_file(), svg)
            self.assertIn('<svg', svg.read_text(encoding='utf-8'))

        # Verify collapsible page column, animated inspector docking and canvas page title inline editing.
        pages_qml = (ROOT / 'studio/StudioPages.qml').read_text(encoding='utf-8')
        props_qml = (ROOT / 'studio/StudioWidgetProperties.qml').read_text(encoding='utf-8')
        canvas_qml = (ROOT / 'studio/StudioCanvasCatalog.qml').read_text(encoding='utf-8')

        for token in (
            'function togglePagesCollapsed()',
            'function toggleInspectorSide()',
            'pagesSplit.moveItem(2, 1)',
            'pagesSplit.moveItem(1, 2)',
            'id: pagesWidthAnim',
            'id: inspectorFlipAnim',
            'SplitView.preferredWidth: editorPage.animatedPagesWidth',
            'collapsed: editorPage.pagesCollapsed',
            'inspectorOnLeft: editorPage.inspectorOnLeft',
            'onToggleSideRequested: editorPage.toggleInspectorSide()',
            'objectName: "pagesHoverFlyout"',
            'objectName: "pagesFlyoutList"',
            'flyoutPageList.interactionBusy',
            'pagesPane.railHovered',
            'readonly property bool isPagesHandle:',
            'readonly property bool lockHandle:',
            'implicitWidth: 6',
            'enabled: !lockHandle',
        ):
            self.assertIn(token, pages_qml)

        for token in (
            'objectName: "collapsePagesButton"',
            'objectName: "expandPagesButton"',
            'objectName: "collapsedPagesRail"',
            'objectName: "collapsedPagesHighlight"',
            'objectName: "collapsedPagesClickArea"',
            'property bool overlayMode: false',
            'readonly property bool interactionBusy:',
            'readonly property bool railHovered: railHoverHandler.hovered',
        ):
            self.assertIn(token, qml)

        for token in ('property bool inspectorOnLeft: false', 'signal toggleSideRequested()', 'objectName: "toggleInspectorSideButton"'):
            self.assertIn(token, props_qml)

        for token in (
            'objectName: "canvasPageTitle"',
            'Layout.fillWidth: false',
            'objectName: "canvasPageRenameButton"',
            'objectName: "canvasPageTitleField"',
            'objectName: "canvasPageTitleConfirm"',
            'objectName: "canvasShortcutBar"',
            'objectName: "canvasUndoButton"',
            'objectName: "canvasRedoButton"',
            'iconFile: "undo.svg"',
            'iconFile: "redo.svg"',
            'objectName: "canvasDeleteWidgetButton"',
            'objectName: "canvasSnapToggleButton"',
            'objectName: "canvasGridSizeSelector"',
            'objectName: "canvasDropShadow"',
            'easing.type: Easing.Linear',
            'opacity: isDraggedBlock ? (preview.dragSettling ? 0.85 : 0.50) : 1.0',
            'import "../core/CanvasDrag.js" as CanvasDrag',
            'CanvasDrag.resolveDrag(',
            'id: canvasSettleAnim',
            'win.store.applyWidgetPositions(updates)',
            'sizeKey: "half"',
            'sizeKey: "normal"',
            'sizeKey: "double"',
            'iconFile: "magnet.svg"',
            'icons/actions/grid.svg',
            'required property real gx; required property real gy; required property real gw; required property real gh',
            'win.store.renamePage(value, win.store.currentPage)',
        ):
            self.assertIn(token, canvas_qml)
        self.assertNotIn('StudioSmallText', canvas_qml)
        self.assertNotIn('Aperçu réel du monitoring', canvas_qml)

        self.assertIn('property alias inspectorOnLeft: settings.inspectorOnLeft', prefs)
        self.assertIn('property alias pageListCollapsed: settings.pageListCollapsed', prefs)
        self.assertIn('property alias canvasGridSize: settings.canvasGridSize', prefs)
        self.assertIn('property alias canvasSnapToGrid: settings.canvasSnapToGrid', prefs)
        self.assertIn('property string canvasGridSize: "half"', prefs)
        self.assertIn('property bool canvasSnapToGrid: true', prefs)

        global_qml = (ROOT / 'studio/GlobalSettings.qml').read_text(encoding='utf-8')
        self.assertIn('objectName: "globalCanvasGridSizeCombo"', global_qml)
        self.assertIn('signal canvasGridSizeRequested(string size)', global_qml)

        geom_js = (ROOT / 'core/LayoutGeometry.js').read_text(encoding='utf-8')
        self.assertIn('function roundGrid(v,step)', geom_js)
        self.assertIn('function clampStep(v,min,max,step)', geom_js)

        shell_qml = (ROOT / 'shell.qml').read_text(encoding='utf-8')
        self.assertEqual(shell_qml.count('required property real gx; required property real gy; required property real gw; required property real gh'), 2)

        undo_js = (ROOT / 'core/UndoHistory.js').read_text(encoding='utf-8')
        for token in ('var MAX_STEPS = 10', 'function create(', 'function push(', 'function replacePresent(', 'function undo(', 'function redo('):
            self.assertIn(token, undo_js)

        for token in (
            'import "UndoHistory.js" as H',
            'readonly property bool canUndo:',
            'readonly property bool canRedo:',
            'function undo()',
            'function redo()',
            'function _reconcilePages(',
            'function _reconcileWidgets(',
            'function _applyHistorySnapshot(',
            'function applyWidgetPositions(',
        ):
            self.assertIn(token, store)

        drag_js = (ROOT / 'core/CanvasDrag.js').read_text(encoding='utf-8')
        for token in ('function resolveDrag(', 'function tryPushPlan(', 'function overlaps('):
            self.assertIn(token, drag_js)
        # History replay must reconcile models in place instead of clearing/recreating every widget.
        apply_body = store[store.index('function _applyHistorySnapshot('):store.index('function undo()')]
        self.assertNotIn('pages.clear()', apply_body)
        self.assertNotIn('widgets.clear()', apply_body)

        for token in (
            'function undoAction()',
            'function redoAction()',
            'sequence: "Ctrl+Z"',
            'sequence: "Ctrl+Shift+Z"',
            'event.key === Qt.Key_Z',
        ):
            self.assertIn(token, win)

        # Verify DashboardStore supports targeted rename and M04-aware page duplication.
        self.assertIn('function renamePage(value, id)', store)
        self.assertIn('function duplicatePage(id)', store)
        self.assertIn('if (s.single) { skippedSingle++; continue }', store)
        self.assertIn('pages.insert(srcIdx + 1, {pid: newPid, name: copyName})', store)

        # Preserve editor palette isolation (never read StudioPalette.colors directly).
        self.assertNotIn('StudioPalette.colors', qml)
        self.assertNotIn('store.theme', qml)

    def test_inspector_fold_option_b_pill_and_vertical_guide(self):
        fold = (ROOT / 'studio/StudioFold.qml').read_text(encoding='utf-8')
        props = (ROOT / 'studio/StudioWidgetProperties.qml').read_text(encoding='utf-8')
        prefs = (ROOT / 'studio/StudioPreferences.qml').read_text(encoding='utf-8')
        win = (ROOT / 'studio/StudioWindow.qml').read_text(encoding='utf-8')
        for token in (
            'objectName: "foldHeaderButton"',
            'objectName: "foldAccentBar"',
            'objectName: "foldVerticalGuide"',
            'objectName: "foldChevron"',
            'StudioPalette.forItem(section)',
            'StudioPalette.controlFill(',
            'Font.AllUppercase',
            'default property alias fields: body.data',
            'rotation: section.expanded ? 90 : 0',
            'Layout.preferredWidth: 14',
            'Layout.preferredHeight: 14',
            'inspectorFoldController',
            'onExpandAllRequested()',
            'onCollapseAllRequested()',
            'onSectionOpened(source)',
            'onSingleOpenEnforced(token)',
        ):
            self.assertIn(token, fold)
        self.assertNotIn('implicitWidth: 14', fold)
        self.assertNotIn('implicitHeight: 14', fold)
        self.assertNotIn('StudioPalette.colors', fold)
        self.assertNotIn('store.theme', fold)

        for token in (
            'objectName: "inspectorActionBar"',
            'component InspectorActionButton:',
            'objectName: "copyWidgetButton"',
            'iconFile: "copy.svg"',
            'objectName: "pasteWidgetButton"',
            'iconFile: "paste.svg"',
            'objectName: "expandAllFoldsButton"',
            'iconFile: "expand-all.svg"',
            'tip: "Tout déplier"',
            'objectName: "collapseAllFoldsButton"',
            'iconFile: "collapse-all.svg"',
            'tip: "Tout replier"',
            'objectName: "autoCollapseFoldsButton"',
            'iconFile: "accordion.svg"',
            'Repli automatique',
            'objectName: "deleteWidgetButton"',
            'iconFile: "trash.svg"',
            'destructive: true',
            'propertiesPanel.editorColors.danger',
            'onClicked: win.requestSelectionDeletion()',
            'readonly property QtObject inspectorFoldController:',
        ):
            self.assertIn(token, props)
        self.assertLess(props.index('objectName: "autoCollapseFoldsButton"'), props.index('objectName: "deleteWidgetButton"'))
        self.assertNotIn('text:"Supprimer le widget"', props)
        self.assertNotIn('deleteMultiWidgetsButton', props)

        for icon in ('copy', 'paste', 'expand-all', 'collapse-all', 'accordion'):
            svg = ROOT / 'studio/icons/actions' / f'{icon}.svg'
            self.assertTrue(svg.is_file(), svg)
            self.assertIn('<svg', svg.read_text(encoding='utf-8'))

        self.assertIn('property alias inspectorAutoCollapse: settings.inspectorAutoCollapse', prefs)
        self.assertIn('property bool inspectorAutoCollapse: false', prefs)
        self.assertIn('property alias inspectorAutoCollapse: studioPrefs.inspectorAutoCollapse', win)

        canvas = (ROOT / 'studio/StudioCanvasCatalog.qml').read_text(encoding='utf-8')
        self.assertIn('function addCatalogWidget(kind)', canvas)
        self.assertIn('onClicked:canvasPanel.addCatalogWidget(modelData.kind)', canvas)
        add_body = canvas[canvas.index('function addCatalogWidget(kind)'):canvas.index('onVisibleChanged: if (!visible)')]
        self.assertIn('win.store.addWidget(kind)', add_body)
        self.assertIn('win.restoreSelectionFocus()', add_body)
        copy_body = win[win.index('function copySelectedWidget()'):win.index('function selectAllPageWidgets()')]
        self.assertGreaterEqual(copy_body.count('restoreSelectionFocus()'), 2)

    def test_save_button_dirty_state_no_live_label_and_global_export(self):
        pages = (ROOT / 'studio/StudioPages.qml').read_text(encoding='utf-8')
        page_list = (ROOT / 'studio/StudioPageList.qml').read_text(encoding='utf-8')
        globals_qml = (ROOT / 'studio/GlobalSettings.qml').read_text(encoding='utf-8')
        drawer_qml = (ROOT / 'studio/DrawerSettings.qml').read_text(encoding='utf-8')
        win_qml = (ROOT / 'studio/StudioWindow.qml').read_text(encoding='utf-8')
        store_qml = (ROOT / 'core/DashboardStore.qml').read_text(encoding='utf-8')
        undo_js = (ROOT / 'core/UndoHistory.js').read_text(encoding='utf-8')

        self.assertNotIn('Édition en direct', pages)
        self.assertNotIn('text:"Pages et widgets"', pages)
        self.assertNotIn('saveDashboardButton', pages)
        for src in (page_list, globals_qml, drawer_qml):
            self.assertIn('hasUnsavedChanges', src)
            self.assertIn('commitSave()', src)
            self.assertIn('opacity: enabled ? 1.0 : 0.42', src)
            self.assertNotIn('highlighted: win.store.hasUnsavedChanges', src)
            self.assertNotIn('highlighted: panel.store.hasUnsavedChanges', src)
        self.assertIn('objectName: "saveDashboardButton"', page_list)
        self.assertIn('objectName: "exportDashboardButton"', page_list)
        self.assertLess(page_list.index('objectName:"monitoringPageButton"'), page_list.index('objectName: "saveDashboardButton"'))
        self.assertLess(page_list.index('objectName: "saveDashboardButton"'), page_list.index('objectName: "exportDashboardButton"'))
        self.assertIn('objectName: "globalSaveButton"', globals_qml)
        self.assertIn('objectName: "globalExportButton"', globals_qml)
        self.assertIn('text: panel.exporting ? "Export…" : "Exporter"', globals_qml)
        self.assertIn('signal exportRequested()', globals_qml)
        self.assertIn('onExportRequested: win.exportDashboard()', win_qml)
        self.assertIn('readonly property bool exportingDashboard: exportProc.running', win_qml)
        canvas_qml = (ROOT / 'studio/StudioCanvasCatalog.qml').read_text(encoding='utf-8')
        self.assertNotIn('objectName: "canvasSnapStatus"', canvas_qml)
        self.assertNotIn('text:"2560 × 720 · "', canvas_qml)
        for token in (
            'objectName: "studioStatusBar"',
            'objectName: "studioStatusSeparator"',
            'objectName: "statusScreenResolution"',
            'objectName: "statusSnapState"',
            'objectName: "statusGridState"',
            'objectName: "statusAutoCollapseState"',
            'objectName: "statusSaveState"',
            'import QtQuick.Layouts',
        ):
            self.assertIn(token, win_qml)
        self.assertIn('/backend/export_dashboard.py', win_qml)
        self.assertIn('readonly property bool hasUnsavedChanges: ready && H.needsSave(historyState, savedComparable)', store_qml)
        self.assertIn('function commitSave()', store_qml)
        self.assertIn('function needsSave(state, savedComparable)', undo_js)

        import importlib.util, tempfile, json
        spec = importlib.util.spec_from_file_location('export_dashboard', ROOT / 'backend/export_dashboard.py')
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        with tempfile.TemporaryDirectory() as tmp:
            state_file = Path(tmp) / 'export-picker.json'
            target = Path(tmp) / 'my-backup'
            payload = json.dumps({'schemaVersion': 1, 'pages': [{'pid': 'p1', 'name': 'P1'}], 'widgets': []})
            res = mod.export_dashboard(
                payload,
                start_dir=tmp,
                state_path=state_file,
                which=lambda b: '/usr/bin/zenity' if b == 'zenity' else None,
                runner=lambda cmd: str(target),
            )
            self.assertTrue(res['ok'])
            exported_path = Path(tmp) / 'my-backup.json'
            self.assertEqual(res['path'], str(exported_path))
            self.assertEqual(json.loads(exported_path.read_text(encoding='utf-8'))['schemaVersion'], 1)
            self.assertEqual(mod.load_last_dir(state_path=state_file), tmp)
            # Cancelled dialog returns cancelled=True cleanly
            cancelled = mod.export_dashboard(
                payload,
                start_dir=tmp,
                state_path=state_file,
                which=lambda b: '/usr/bin/zenity' if b == 'zenity' else None,
                runner=lambda cmd: '',
            )
            self.assertFalse(cancelled['ok'])
            self.assertTrue(cancelled['cancelled'])
            # Invalid JSON is rejected before touching disk
            invalid = mod.export_dashboard('{bad json', start_dir=tmp, state_path=state_file)
            self.assertFalse(invalid['ok'])


if __name__ == '__main__':
    unittest.main()
