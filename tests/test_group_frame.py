"""Static & structural tests for group_frame backdrop widget and vertical text alignment."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class GroupFrameAndTextAlignTest(unittest.TestCase):
    def test_catalog_and_backdrop_layer(self):
        catalog = read("core/LayoutCatalog.js")
        self.assertIn("{kind:'group_frame',name:'Cadre de regroupement',group:'Utilitaires',backdrop:true,w:24,h:12,mw:6,mh:4}", catalog)
        self.assertIn("function isBackdrop(kind)", catalog)

        layout = read("core/Layout.js")
        self.assertIn("function isBackdrop(kind)", layout)
        self.assertIn("function titleVAlign(value)", layout)
        self.assertIn('"group_frame"', layout)

        geom = read("core/LayoutGeometry.js")
        self.assertIn("function sameLayer(kindA, kindB)", geom)
        self.assertIn("sameLayer(k, b.kind) && overlaps(w,b)", geom)

        drag = read("core/CanvasDrag.js")
        self.assertIn("function isBackdrop(r)", drag)
        self.assertIn("function sameLayer(a, b)", drag)
        self.assertIn("function stripRect(r)", drag)

        val = read("core/LayoutValidation.js")
        self.assertIn("Geometry.fits(r,widgets.filter(b=>b.pid===w.pid),'',w.kind)", val)
        self.assertIn("titleVAlign:Options.titleVAlign(w.titleVAlign)", val)

    def test_group_frame_widget_contract_and_inspector(self):
        js = read("widgets/GroupFrame.js")
        self.assertIn('kind: "group_frame"', js)
        for key in ("bgColor", "bgOpacity", "borderColor", "textColor", "showTitle"):
            self.assertIn(f"{key}:", js)

        qml = read("widgets/GroupFrameWidget.qml")
        self.assertEqual(qml.count("{"), qml.count("}"))
        self.assertNotIn("MouseArea", qml)
        self.assertNotIn("Process {", qml)
        self.assertIn("Design.EdgeSurface", qml)
        self.assertIn("Design.EdgeRoundedClip", qml)
        self.assertIn('property string titleVAlign: ""', qml)
        self.assertIn('objectName: "groupFrameTitle"', qml)

        insp = read("studio/StudioGroupFrameProperties.qml")
        self.assertEqual(insp.count("{"), insp.count("}"))
        self.assertIn("GroupFrame.contract", insp)
        self.assertIn('objectName: "groupFrameBgInput"', insp)
        self.assertIn('objectName: "groupFrameOpacitySlider"', insp)
        self.assertNotIn("StudioPalette.colors", insp)
        self.assertIsNone(re.search(r"\bComboBox\s*\{", insp))

    def test_general_inspector_title_switch_and_alignment_icons(self):
        for icon in ("align-top.svg", "align-middle.svg", "align-bottom.svg"):
            p = ROOT / "studio/icons/actions" / icon
            self.assertTrue(p.is_file(), p)
            self.assertIn("<svg", p.read_text(encoding="utf-8"))

        props = read("studio/StudioWidgetProperties.qml")
        self.assertEqual(props.count("{"), props.count("}"))
        self.assertNotIn("StudioPalette.colors", props)
        for name in (
            'objectName: "widgetShowTitleSwitch"',
            'objectName: "alignTextTopButton"',
            'objectName: "alignTextCenterButton"',
            'objectName: "alignTextBottomButton"',
            "StudioGroupFrameProperties {",
        ):
            self.assertIn(name, props)

        # Title switch and vertical alignment icons must sit above the label input field.
        label_idx = props.index('roleName:"label"')
        self.assertLess(props.index('objectName: "widgetShowTitleSwitch"'), label_idx)
        self.assertLess(props.index('objectName: "alignTextTopButton"'), label_idx)
        self.assertLess(props.index('objectName: "alignTextCenterButton"'), label_idx)
        self.assertLess(props.index('objectName: "alignTextBottomButton"'), label_idx)

        # No duplicate title switch left inside StudioObsAppearance.
        obs_app = read("studio/StudioObsAppearance.qml")
        self.assertNotIn("obsShowTitleSwitch", obs_app)
        self.assertNotIn("showTitleToggled", obs_app)

    def test_widget_and_canvas_wiring(self):
        for rel in (
            "widgets/ObsSceneWidget.qml",
            "widgets/ObsSourceWidget.qml",
            "widgets/ObsFilterWidget.qml",
            "widgets/ObsMacroWidget.qml",
            "widgets/MetricWidget.qml",
        ):
            src = read(rel)
            self.assertEqual(src.count("{"), src.count("}"), rel)
            self.assertIn('property string titleVAlign: ""', src, rel)

        host = read("widgets/WidgetHost.qml")
        self.assertIn('host.kind==="group_frame"?groupFrameComp:', host)
        self.assertIn("GroupFrameWidget {", host)
        self.assertIn("titleVAlign:host.titleVAlign", host)

        shell = read("shell.qml")
        self.assertIn("DeckCanvas {", shell)
        deck_canvas = read("core/DeckCanvas.qml")
        self.assertIn('widget.kind==="group_frame"?1:2', deck_canvas)
        self.assertIn('groupFramePrefs:', deck_canvas)
        self.assertIn("titleVAlign:widget.titleVAlign", deck_canvas)

        studio_cat = read("studio/StudioCanvasCatalog.qml")
        self.assertIn('widgetSpec.kind === "group_frame"', studio_cat)
        self.assertIn("GroupFrameWidget {", studio_cat)
        self.assertIn("LayoutLogic.isBackdrop(it.kind)", studio_cat)
        self.assertIn("LayoutLogic.isBackdrop(kind)", studio_cat)


if __name__ == "__main__":
    unittest.main()
