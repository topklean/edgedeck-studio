#!/usr/bin/env bash
# Fast iteration only. Run scripts/test.sh for every cumulative delivery.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
export PYTHONDONTWRITEBYTECODE=1
if [[ $# != 1 ]]; then
    printf 'Usage: %s {core|twitch|audio|drawer|studio|monitoring|media|navigation|system|design|all}\n' "$0" >&2
    exit 2
fi
case "$1" in
    core) py=(test_shell_contracts.py test_plugin_registry.py test_lab.py test_plugin_commands.py test_profiles.py); js=(test_lab test_studio_tabs test_devices test_deck_target test_layout_persistence test_store_settings test_widget_contribution test_dashboard_requirements test_dashboard_collectors test_deletion test_undo_history test_canvas_drag test_profiles_ui);;
    twitch)
        py=(test_backend_boundaries.py test_chat_ui.py test_twitch_account.py test_twitch_multi_account.py test_chat.py test_chat_send.py test_chat_icons.py test_favorite_profiles.py test_favorite_status.py test_favorites.py test_followed_channels.py test_favorite_groups.py test_native_favorites.py test_twitch_relay.py)
        js=(test_favorite_groups test_twitch_favorites_widget test_audio_routing test_twitch_account test_chat_composer test_chat_edit test_chat_icons test_chat_links test_chat_resume test_emote_aspect test_favorite_geometry test_favorite_status test_favorites_toolbar test_favorites_view test_twitch_favorites_controller test_twitch_chat_controller test_latency test_playback_stats test_video_pan test_video_pinch test_swipe)
        ;;
    audio) py=(test_chat_ui.py); js=(test_waveform test_audio_player_controls test_audio_service test_audio_routing test_audio_persistence test_audio_peak_meter test_audio_reorder test_audio_strip_design test_drawer_audio_selection test_audio_gestures test_widget_drawer test_drawer_clean test_drawer_coque test_swipe);;
    drawer) py=(test_chat_ui.py test_studio_track_ui.py); js=(test_audio_peak_meter test_audio_reorder test_audio_strip_design test_drawer_audio_selection test_widget_drawer test_drawer_clean test_drawer_coque test_drawer_qml_syntax test_audio_gestures test_global_settings test_overview test_swipe test_tab_geometry);;
    studio) py=(test_chat_ui.py test_twitch_account.py test_twitch_multi_account.py test_studio_track_ui.py test_studio_page_reorder.py test_icon_themes.py test_profiles.py test_music_metadata.py); js=(test_waveform test_studio_tabs test_devices test_studio_theme test_twitch_account test_studio_minimal test_studio_catalog test_page_icons test_profiles_ui test_music_player test_page_reorder test_undo_history test_canvas_drag test_audio_peak_meter test_audio_strip_design test_drawer_audio_selection test_chat_edit test_drawer_clean test_global_settings test_monitor_options test_monitor_preset test_latency test_media test_tab_geometry test_zoom_wheel test_studio_preferences test_audio_persistence);;
    monitoring) py=(test_backend_boundaries.py test_collector.py test_monitoring.py); js=(test_monitor_options test_monitor_preset);;
    media) py=(test_music_library.py test_music_metadata.py); js=(test_media test_music_player test_audio_routing test_widget_drawer);;
    navigation) py=(); js=(test_audio_reorder test_swipe test_overview test_global_settings test_widget_drawer test_audio_gestures test_video_pan test_video_pinch test_favorites_toolbar test_chat_resume);;
    system) py=(test_backend_boundaries.py test_collector.py test_monitoring.py); js=(test_monitor_options test_monitor_preset test_global_settings);;
    design) py=(test_studio_track_ui.py); js=(test_studio_theme test_studio_minimal test_audio_peak_meter test_audio_reorder test_audio_strip_design test_drawer_coque test_drawer_clean test_favorite_geometry test_favorites_toolbar test_audio_gestures test_tab_geometry);;
    all) exec ./scripts/test.sh;;
    *) printf 'Module inconnu: %s\n' "$1" >&2; exit 2;;
esac
printf 'EdgeDeck Studio %s - tests cibles : %s\n' "$(cat VERSION)" "$1"
failed=0; skipped=0
if ((${#py[@]})); then
    if command -v python3 >/dev/null; then
        for test in "${py[@]}"; do
            python3 -m unittest discover -s tests -p "$test" || failed=1
        done
    else
        echo 'SKIP Python: python3 absent'; skipped=1
    fi
fi
# Shared catalogue/assembly checks are always included when Node.js is available.
if command -v node >/dev/null; then
    for test in test_layout test_module_architecture test_design_system test_button_appearance test_extended_appearance "${js[@]}"; do
        printf '\n%s\n' "$test"
        node "tests/$test.js" || failed=1
    done
else
    echo 'SKIP JavaScript: Node.js absent'; skipped=1
fi
printf '\nTests cibles: '
if ((failed)); then echo FAIL; exit 1; fi
if ((skipped)); then echo 'SKIP (validation partielle)'; exit 77; fi
echo 'PASS (runtime Qt/Wayland non couvert)'
