# EdgeDeck Studio v0.2.4 — Chat & Keyboard Editing

Patch for v0.2.3. Stop EdgeDeck first. From the existing installation directory:

```sh
mkdir -p .backup-v023/{pages,widgets,studio}
cp pages/{FavoritesPage,TwitchPage}.qml .backup-v023/pages/
cp widgets/{ChatWidget,WidgetHost}.qml .backup-v023/widgets/
cp studio/StudioWindow.qml .backup-v023/studio/
unzip -o ~/Downloads/edgedeck-studio-v0.2.4-chat-edit.zip
./launch.sh
```

## Changes

All three read-only Twitch chats use a shared directional gesture surface. A horizontal drag delegates to the existing page navigation (25% threshold); a vertical drag scrolls messages directly, without horizontal page movement. Direction locks at 6 logical pixels. Mouse wheel/trackpad vertical scrolling is supported. Auto-follow resumes at the bottom of the list and on channel changes; incoming messages do not deliberately snap the view to the bottom while reading history. Vertical finger scrolling is direct, without inertial flick. Favorites selection, video volume and the stream/chat separator are unchanged. Playback options and background streaming are retained.

Studio: select a widget, click X/Y/width/height/font size (where available), type, Enter or Tab to commit. Escape discards the pending edit. Coordinates and sizes are in grid cells (64 x 18); collisions are rejected and the displayed value returns to the accepted value. Values out of field bounds are rejected. Widget title/text and file path use the same buffered edit mechanism. Changing selected widget discards any uncommitted draft rather than applying it to the wrong widget.

## Checks

`node tests/test_chat_edit.js` (run in the updated app directory): 3220 assertions passed. Prior tests for layout (9652), swipe (34852), audio gestures (5691), latency (41) also passed in the assembled app tree. These are logic and static wiring tests, not actual QML/Wayland/Touch integration tests. Quickshell and qmllint are not available in the preparation environment. Test on the XENEON EDGE before relying on the changes.

## Rollback

Stop EdgeDeck; restore the five saved QML files from `.backup-v023` to their corresponding directories. The two new core files and new test can remain unused. No data migration or new dependencies. The widget configuration and OAuth files are not changed by installation.
