"""Static shell contracts. Runtime loading belongs to the Qt/Quickshell gate."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
SHELL = (ROOT / 'shell.qml').read_text()
COL = (ROOT / 'core/DashboardCollectors.qml').read_text()


class ShellContracts(unittest.TestCase):
    def test_facade(self):
        names = re.findall(r'^    (?:readonly )?property \w+ (\w+):', SHELL, re.M)
        self.assertCountEqual(names, """outputName studioOutput videosDir configDir i18n overviewOpen
            studioOpen metrics monitorCapabilities stream obs obsBusy obsCommandError obsMacro
            obsScreenshotSource obsScreenshotData obsScreenshotRevision cpuHistory now chatStatus chatChannel chatModel
            twitchAccount obsAccount youtubeAccount twitchFavorites streamDeckRuntime cameraService globalDashboard
            targets editorScreen audioNodes audioPeakBroker audioRouting profiles needsSystem
            needsMedia mediaService weatherService fileBrowser coreDaemon musicService needsTwitch needsObs obsActive
            needsChat _monitorTargetLists""".split())
        for name in ('metrics', 'stream', 'obs', 'obsBusy', 'obsCommandError', 'cpuHistory'):
            self.assertIn(f'property alias {name}: collectors.{name}', SHELL)
        self.assertIn('property alias obsMacro: obsMacroRunner.state', SHELL)
        self.assertIn('property alias twitchFavorites: twitchFavoritesService', SHELL)
        self.assertIn('property alias obsAccount: obsAccountService', SHELL)
        self.assertIn('property alias audioPeakBroker: audioService.peakBroker', SHELL)
        for flag in ('needsSystem', 'needsTwitch', 'needsObs', 'needsMedia', 'needsChat'):
            self.assertIn(f'readonly property bool {flag}: requirements.{flag}', SHELL)
        self.assertIn('return requirements.needs(kinds)', SHELL)

    def test_ownership(self):
        for kind in ('ProfileManager', 'DashboardStore', 'TwitchAccount', 'ObsAccount', 'Audio.AudioService',
                     'Audio.AudioRoutingService', 'MediaService', 'MusicService', 'DashboardRequirements',
                     'DashboardCollectors', 'ObsMacroRunner', 'Twitch.TwitchFavoritesService'):
            self.assertEqual(SHELL.count(kind + ' {'), 1)
            self.assertLess(SHELL.index(kind + ' {'), SHELL.index('Variants {'))
        self.assertEqual(COL.count('Process {'), 3)
        self.assertEqual(COL.count('Timer {'), 2)
        self.assertIn('interval: 5000', COL)
        self.assertIn('onTriggered: collectors.checkCollectors()', COL)
        self.assertIn('collectors.checkCollectors()', SHELL)
        for text in ('chatProc', 'chat.py', 'dashboard.', 'root.', 'FileView'):
            self.assertNotIn(text, COL)
        for command in ('"/backend/monitoring.py"', '"/backend/collector.py", "twitch"', '"/backend/obs_stream.py"'):
            self.assertIn('["python3", "-u", Quickshell.shellDir + ' + command + ']', COL)
            self.assertNotIn(command, SHELL)
        for name in ('System', 'Twitch'):
            self.assertIn(f'needs{name}: root.needs{name}', SHELL)
            self.assertIn(f'onRead: line => collectors.accept{name}Line(line)', COL)
        self.assertIn('needsObs: root.obsActive', SHELL)
        self.assertIn('onRead: line => collectors.acceptObsLine(line)', COL)

    def test_service_resources(self):
        def instances(path, kind):
            source = (ROOT / path).read_text()
            return len(re.findall(r'\b' + kind + r'\s*\{', source))

        for path, kind in (
            ('modules/audio/AudioService.qml', 'PwObjectTracker'),
            ('modules/audio/AudioRoutingService.qml', 'MediaDevices'),
            ('widgets/WidgetHost.qml', 'FavoritesPage'),
            ('pages/FavoritesPage.qml', 'TwitchPlaybackController'),
            ('pages/FavoritesPage.qml', 'RoutedAudioOutput'),
            ('modules/twitch/TwitchPlaybackController.qml', 'MediaPlayer'),
            ('modules/twitch/TwitchPlaybackController.qml', 'Process'),
        ):
            self.assertEqual(instances(path, kind), 1, (path, kind))
        for path in ('studio/StudioCanvasCatalog.qml', 'widgets/TwitchFavoritesWidget.qml'):
            for kind in ('MediaPlayer', 'FavoritesPage', 'TwitchPlaybackController',
                         'Process', 'PwObjectTracker', 'MediaDevices', 'TwitchFavoritesService'):
                self.assertEqual(instances(path, kind), 0, (path, kind))

    def test_ipc(self):
        ipc = SHELL.split('IpcHandler {')[1].split('\n    }')[0]
        self.assertIn('target:"edgedeck"', ipc)
        signatures = re.findall(r'function (\w+\(.*?\):\w+)', ipc)
        self.assertCountEqual(signatures, [
            'studio():void', 'overview():void', 'hide():void', 'next():void',
            'previous():void', 'quit():void', 'audioOutputs():string',
            'audioRoute(playerTarget:string, deviceId:string):string',
            'audioReset(playerTarget:string):string'])
        self.assertIn('dashboard.save();Qt.quit()', ipc)
