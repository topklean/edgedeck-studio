import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


class RoundedClipTest(unittest.TestCase):
    def test_edge_rounded_clip_component_and_usages(self):
        clip_path = ROOT / "design/EdgeRoundedClip.qml"
        self.assertTrue(clip_path.is_file(), "design/EdgeRoundedClip.qml must exist")
        clip_qml = clip_path.read_text(encoding="utf-8")

        for token in (
            "import QtQuick",
            "import QtQuick.Effects",
            "property real radius: 0",
            "property bool clipEnabled: true",
            "readonly property real effectiveRadius: Math.max(0, Math.min(radius, Math.min(width, height) / 2))",
            "readonly property bool maskActive: clipEnabled && effectiveRadius > 0.5 && visible && width > 0 && height > 0",
            "default property alias contentData: inner.data",
            "layer.enabled: clipBox.maskActive",
            "maskEnabled: true",
            "maskSource: clipMask",
            "maskThresholdMin: 0.5",
            "maskSpreadAtMin: 1.0",
            "autoPaddingEnabled: false",
            "visible: false",
        ):
            self.assertIn(token, clip_qml)

        # design/*.qml must remain strictly visual-only (no input handlers / timers / processes).
        self.assertIsNone(
            re.search(
                r"\b(MouseArea|TapHandler|DragHandler|PinchHandler|MultiPointTouchArea|Process|Timer)\s*\{",
                clip_qml,
            )
        )

        clipped_files = (
            ("widgets/ObsSceneWidget.qml", "../design"),
            ("widgets/ObsSourceWidget.qml", "../design"),
            ("widgets/ObsFilterWidget.qml", "../design"),
            ("widgets/ObsMacroWidget.qml", "../design"),
            ("widgets/GroupFrameWidget.qml", "../design"),
            ("widgets/WidgetHost.qml", "../design"),
            ("widgets/MediaButton.qml", "../design"),
            ("widgets/MediaWidget.qml", "../design"),
            ("widgets/StreamStatusWidget.qml", "../design"),
            ("widgets/MetricWidget.qml", "../design"),
            ("widgets/AudioMixer.qml", "../design"),
            ("widgets/ChatWidget.qml", "../design"),
            ("widgets/TwitchFavoritesWidget.qml", "../design"),
            ("widgets/MonitorWidget.qml", "../design"),
            ("widgets/MonitorSummary.qml", "../design"),
            ("modules/audio/waveform/AudioWaveformWidget.qml", "../../../design"),
            ("studio/StudioObsAppearance.qml", "../design"),
        )

        for rel, design_import in clipped_files:
            path = ROOT / rel
            src = path.read_text(encoding="utf-8")
            self.assertEqual(src.count("{"), src.count("}"), f"Brace mismatch in {rel}")
            self.assertIn(f'import "{design_import}" as Design', src, f"Missing Design import in {rel}")
            self.assertIn("Design.EdgeRoundedClip {", src, f"Missing EdgeRoundedClip in {rel}")
            self.assertIsNone(
                re.search(r"\banchors\s*\{[^{}]*\}\s*;", src),
                f"Forbidden semicolon after grouped anchors in {rel}",
            )

        # OBS tiles must adapt corner insets and derive clip radius from EdgeButtonFace.
        for obs_rel in (
            "widgets/ObsSceneWidget.qml",
            "widgets/ObsSourceWidget.qml",
            "widgets/ObsFilterWidget.qml",
            "widgets/ObsMacroWidget.qml",
        ):
            src = (ROOT / obs_rel).read_text(encoding="utf-8")
            self.assertIn("id: keyFace", src, obs_rel)
            self.assertIn("radius: Math.max(0, keyFace.radius - keyButton.padding)", src, obs_rel)
            self.assertIn("cornerInsetX", src, obs_rel)

        # Preserve historical MediaButton & Monitor radius contracts tested by JS suites.
        media_btn = (ROOT / "widgets/MediaButton.qml").read_text(encoding="utf-8")
        self.assertIn(
            "control.hasPicture || control.frameless ? Tokens.buttonRadius : Tokens.buttonRadiusFor",
            media_btn,
        )
        self.assertIn("border.width: frameless ? 0 : 1", media_btn)
        for mon_rel in ("widgets/MonitorWidget.qml", "widgets/MonitorSummary.qml"):
            src = (ROOT / mon_rel).read_text(encoding="utf-8")
            m = re.search(r"^    radius: (.+)$", src, re.MULTILINE)
            self.assertIsNotNone(m, mon_rel)
            self.assertIn("monitorRadius", m.group(1), mon_rel)


if __name__ == "__main__":
    unittest.main()
