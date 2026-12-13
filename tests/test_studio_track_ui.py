from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]

class StudioTrackUiTests(unittest.TestCase):
    def test_drawer_uses_styled_native_checkbox(self):
        control = (ROOT / 'studio/StudioTrackCheckBox.qml').read_text()
        drawer = (ROOT / 'studio/DrawerSettings.qml').read_text()
        for token in ('CheckBox {', 'Tokens.studioTrackRowHeight',
                      'Tokens.studioTrackIndicatorSize', 'Tokens.studioTrackFont',
                      'StudioPalette.forItem(control)', 'control.editorColors.accent', 'control.visualFocus', 'control.checked'):
            self.assertIn(token, control)
        self.assertIn('StudioTrackCheckBox {', drawer)
        self.assertIn('AudioLogic.toggleSelection(panel.drawerAudioSelection, modelData.key, checked)', drawer)
        self.assertIn('enabled: panel.store.ready && panel.customAudio', drawer)
        self.assertIn('test_zoom_and_full_row_click', (ROOT / 'tests/qml/tst_StudioTrackCheckBox.qml').read_text())

if __name__ == '__main__':
    unittest.main()
