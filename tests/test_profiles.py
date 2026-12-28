import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "backend"))
import profile_paths  # noqa: E402
import profiles  # noqa: E402


class ConfigProfilesTests(unittest.TestCase):
    def _seed_legacy(self, studio_root: Path, legacy_acct: Path):
        studio_root.mkdir(parents=True, exist_ok=True)
        legacy_acct.mkdir(mode=0o700, parents=True, exist_ok=True)

        dash = {
            "schemaVersion": 1,
            "themeIndex": 2,
            "globalSettings": {"confirmDeletion": True},
            "currentPage": "page-1",
            "pages": [
                {"pid": "page-1", "name": "Accueil", "icon": "home"},
                {"pid": "page-2", "name": "Stream", "icon": "stream"},
            ],
            "widgets": [],
        }
        (studio_root / "dashboard.json").write_text(json.dumps(dash), encoding="utf-8")
        (studio_root / "studio.ini").write_text("[studio]\nzoom=125\n", encoding="utf-8")
        pl_dir = studio_root / "playlists"
        pl_dir.mkdir()
        (pl_dir / "rock.m3u8").write_text("#EXTM3U\n/tmp/song.mp3\n", encoding="utf-8")
        (studio_root / "playlist-orders.json").write_text('{"rock": ["/tmp/song.mp3"]}', encoding="utf-8")

        ta_path = legacy_acct / "twitch-accounts.json"
        ta_path.write_text(
            json.dumps({
                "order": ["4242"],
                "accounts": {
                    "4242": {
                        "user_id": "4242",
                        "login": "streamer_demo",
                        "access_token": "SUPER_SECRET_OAUTH_TOKEN",
                    }
                },
            }),
            encoding="utf-8",
        )
        os.chmod(ta_path, 0o600)

        fav_path = legacy_acct / "favorites-4242.json"
        fav_path.write_text(json.dumps({"channels": ["alice", "bob"]}), encoding="utf-8")
        os.chmod(fav_path, 0o600)

        obs_path = legacy_acct / "obs.json"
        obs_path.write_text(
            json.dumps({"host": "127.0.0.1", "port": 4455, "password": "OBS_SUPER_SECRET_PASSWORD"}),
            encoding="utf-8",
        )
        os.chmod(obs_path, 0o600)

    def test_non_destructive_legacy_migration_and_secret_safety(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "edge-deck-studio"
            legacy = Path(tmp) / "edge-deck"
            self._seed_legacy(root, legacy)

            # Before init, profile_paths falls back to legacy paths without writing anything.
            self.assertIsNone(profile_paths.active_profile_dir(root))
            self.assertEqual(profile_paths.studio_config_dir(root), root)
            self.assertEqual(profile_paths.accounts_config_dir(root, legacy), legacy)

            # First init migrates non-destructively into 'principal'.
            proc = subprocess.run(
                [sys.executable, str(REPO_ROOT / "backend" / "profiles.py"), "--root", str(root), "--legacy-accounts-dir", str(legacy), "init"],
                capture_output=True,
                text=True,
                check=True,
            )
            raw_out = proc.stdout
            # Secrets must NEVER appear in stdout JSON.
            self.assertNotIn("SUPER_SECRET_OAUTH_TOKEN", raw_out)
            self.assertNotIn("OBS_SUPER_SECRET_PASSWORD", raw_out)

            data = json.loads(raw_out)
            self.assertTrue(data["ok"])
            self.assertTrue(data["migrated"])
            self.assertTrue(data["migratedFromLegacy"])
            self.assertEqual(data["activeProfileId"], "principal")
            self.assertEqual(data["activeProfileName"], "Principal")
            self.assertEqual(len(data["profiles"]), 1)

            p = data["profiles"][0]
            self.assertEqual(p["pageCount"], 2)
            self.assertEqual(p["twitchAccountCount"], 1)
            self.assertEqual(p["twitchLogins"], ["streamer_demo"])
            self.assertTrue(p["obsConfigured"])
            self.assertEqual(p["playlistCount"], 1)

            # Migrated files exist with strict private permissions.
            pdir = root / "profiles" / "principal"
            acct = pdir / "accounts"
            self.assertTrue((pdir / "dashboard.json").is_file())
            self.assertTrue((pdir / "studio.ini").is_file())
            self.assertTrue((pdir / "playlists" / "rock.m3u8").is_file())
            self.assertTrue((pdir / "playlist-orders.json").is_file())
            self.assertEqual(stat.S_IMODE(acct.stat().st_mode), 0o700)
            self.assertEqual(stat.S_IMODE((acct / "twitch-accounts.json").stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE((acct / "obs.json").stat().st_mode), 0o600)
            self.assertTrue((acct / "favorites-4242.json").is_file())

            # Legacy files MUST remain untouched for safe rollback.
            self.assertTrue((root / "dashboard.json").is_file())
            self.assertTrue((legacy / "twitch-accounts.json").is_file())
            self.assertTrue((legacy / "obs.json").is_file())

            # profile_paths now resolves to the active profile.
            self.assertEqual(profile_paths.studio_config_dir(root), pdir)
            self.assertEqual(profile_paths.accounts_config_dir(root, legacy), acct)

            # Second init is idempotent (migrated=False).
            _, migrated_again = profiles.ensure_initialized(root, legacy)
            self.assertFalse(migrated_again)

    def test_create_clone_switch_rename_and_delete(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "edge-deck-studio"
            legacy = Path(tmp) / "edge-deck"
            self._seed_legacy(root, legacy)
            profiles.ensure_initialized(root, legacy)

            # 1. Create clean profile and switch to it
            created = profiles.action_create("Bureau", "Travail quotidien", True, root, legacy)
            self.assertTrue(created["ok"])
            bureau_id = created["profileId"]
            self.assertEqual(created["activeProfileId"], bureau_id)
            bureau = next(p for p in created["profiles"] if p["id"] == bureau_id)
            self.assertEqual(bureau["pageCount"], 1)
            self.assertEqual(bureau["twitchAccountCount"], 0)
            self.assertFalse(bureau["obsConfigured"])
            self.assertEqual(profile_paths.studio_config_dir(root), root / "profiles" / bureau_id)

            # 2. Selective clone (layout + playlists only, NO Twitch, NO OBS)
            partial = profiles.action_clone(
                "principal", "Invité", "Sans comptes",
                include_layout=True, include_twitch=False, include_obs=False, include_playlists=True,
                switch_now=False, studio_root=root, legacy_acct=legacy,
            )
            self.assertTrue(partial["ok"])
            guest_id = partial["profileId"]
            guest = next(p for p in partial["profiles"] if p["id"] == guest_id)
            self.assertEqual(guest["pageCount"], 2)
            self.assertEqual(guest["playlistCount"], 1)
            self.assertEqual(guest["twitchAccountCount"], 0)
            self.assertFalse(guest["obsConfigured"])
            self.assertEqual(partial["activeProfileId"], bureau_id)

            # 3. Full clone (including Twitch + OBS with chmod 600 preserved)
            full = profiles.action_clone(
                "principal", "Stream Secours", "",
                include_layout=True, include_twitch=True, include_obs=True, include_playlists=True,
                switch_now=True, studio_root=root, legacy_acct=legacy,
            )
            self.assertTrue(full["ok"])
            backup_id = full["profileId"]
            self.assertEqual(full["activeProfileId"], backup_id)
            backup_acct = root / "profiles" / backup_id / "accounts"
            self.assertEqual(stat.S_IMODE((backup_acct / "twitch-accounts.json").stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE((backup_acct / "obs.json").stat().st_mode), 0o600)
            self.assertTrue((backup_acct / "favorites-4242.json").is_file())

            # 4. Rename
            renamed = profiles.action_rename(guest_id, "Démo Publique", "Pour présentations", root, legacy)
            self.assertTrue(renamed["ok"])
            g2 = next(p for p in renamed["profiles"] if p["id"] == guest_id)
            self.assertEqual(g2["name"], "Démo Publique")
            self.assertEqual(g2["description"], "Pour présentations")

            # 5. Switch back to principal
            sw = profiles.action_switch("principal", root, legacy)
            self.assertTrue(sw["ok"])
            self.assertEqual(sw["activeProfileId"], "principal")

            # 6. Delete active profile switches cleanly to another remaining profile
            del_active = profiles.action_delete("principal", root, legacy)
            self.assertTrue(del_active["ok"])
            self.assertTrue(del_active["switched"])
            self.assertFalse((root / "profiles" / "principal").exists())
            self.assertNotEqual(del_active["activeProfileId"], "principal")

            # 7. Delete down to last remaining profile, then deleting last one must fail
            for pid in [p["id"] for p in del_active["profiles"][1:]]:
                r = profiles.action_delete(pid, root, legacy)
                self.assertTrue(r["ok"])
            last_id = profiles.build_state(root, legacy)["activeProfileId"]
            refused = profiles.action_delete(last_id, root, legacy)
            self.assertFalse(refused["ok"])

    def test_inspect_and_transfer_copy_move_all_element_types(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "edge-deck-studio"
            legacy = Path(tmp) / "edge-deck"
            self._seed_legacy(root, legacy)

            # Enrich legacy dashboard with widgets (including M04 pluginSettings and a single:true widget)
            dash_path = root / "dashboard.json"
            dash = json.loads(dash_path.read_text(encoding="utf-8"))
            dash["widgets"] = [
                {
                    "wid": "w-clock", "pid": "page-1", "kind": "clock", "label": "Horloge",
                    "gx": 0, "gy": 0, "gw": 12, "gh": 6,
                    "pluginSettings": {"version": 1, "values": {"custom": 42}},
                },
                {
                    "wid": "w-fav", "pid": "page-2", "kind": "favorites", "label": "Twitch",
                    "gx": 0, "gy": 0, "gw": 64, "gh": 18,
                },
                {
                    "wid": "w-cpu", "pid": "page-2", "kind": "cpu", "label": "CPU",
                    "gx": 14, "gy": 0, "gw": 10, "gh": 6,
                },
            ]
            dash_path.write_text(json.dumps(dash), encoding="utf-8")

            profiles.ensure_initialized(root, legacy)
            created = profiles.action_create("Cible", "", False, root, legacy)
            target_id = created["profileId"]

            # Place an occupying widget at (0,0,12,6) in target page-1 to test auto-placement
            t_dash_path = root / "profiles" / target_id / "dashboard.json"
            t_dash = json.loads(t_dash_path.read_text(encoding="utf-8"))
            t_dash["widgets"] = [
                {"wid": "w-existing", "pid": "page-1", "kind": "clock", "label": "Déjà là", "gx": 0, "gy": 0, "gw": 12, "gh": 6},
                {"wid": "w-fav-dst", "pid": "page-1", "kind": "favorites", "label": "Twitch dst", "gx": 0, "gy": 6, "gw": 44, "gh": 12},
            ]
            t_dash_path.write_text(json.dumps(t_dash), encoding="utf-8")

            # 1. Inspect source: never leaks secrets
            ins = profiles.action_inspect("principal", root, legacy)
            self.assertTrue(ins["ok"])
            raw_ins = json.dumps(ins)
            self.assertNotIn("SUPER_SECRET_OAUTH_TOKEN", raw_ins)
            self.assertNotIn("OBS_SUPER_SECRET_PASSWORD", raw_ins)
            inv = ins["inventory"]
            self.assertEqual(len(inv["pages"]), 2)
            self.assertEqual(len(inv["widgets"]), 3)
            self.assertEqual(inv["twitchAccounts"][0]["favoriteCount"], 2)
            self.assertTrue(inv["obs"]["configured"])
            self.assertEqual(inv["playlists"][0]["filename"], "rock.m3u8")

            # 2. Copy widget w-clock (collides with (0,0) -> auto-placed) + copy settings + copy playlist
            res_copy = profiles.action_transfer({
                "sourceId": "principal",
                "targetId": target_id,
                "mode": "copy",
                "widgets": ["w-clock"],
                "targetPageId": "page-1",
                "playlists": ["rock.m3u8"],
                "copySettings": True,
            }, root, legacy)
            self.assertTrue(res_copy["ok"])
            self.assertEqual(res_copy["counts"]["widgets"], 1)
            self.assertEqual(res_copy["counts"]["playlists"], 1)
            self.assertEqual(res_copy["counts"]["settings"], 1)
            t_dash_after = json.loads(t_dash_path.read_text(encoding="utf-8"))
            self.assertEqual(t_dash_after["themeIndex"], 2)
            copied_clock = next(w for w in t_dash_after["widgets"] if w.get("label") == "Horloge")
            self.assertNotEqual((copied_clock["gx"], copied_clock["gy"]), (0, 0))
            self.assertEqual(copied_clock["pluginSettings"]["values"]["custom"], 42)
            self.assertTrue((root / "profiles" / target_id / "playlists" / "rock.m3u8").is_file())

            # 3. Move page-2 (has single:true favorites already in target -> skipped with warning, cpu moved)
            # + move Twitch account 4242 + move OBS + move playlist (collides with rock.m3u8 -> rock-2.m3u8)
            spec_move = {
                "sourceId": "principal",
                "targetId": target_id,
                "mode": "move",
                "pages": ["page-2"],
                "twitchAccounts": ["4242"],
                "includeObs": True,
                "playlists": ["rock.m3u8"],
            }
            proc = subprocess.run(
                [sys.executable, str(REPO_ROOT / "backend" / "profiles.py"), "--root", str(root), "--legacy-accounts-dir", str(legacy), "transfer", "--stdin"],
                input=json.dumps(spec_move) + "\n",
                capture_output=True,
                text=True,
                check=True,
            )
            self.assertNotIn("SUPER_SECRET_OAUTH_TOKEN", proc.stdout)
            self.assertNotIn("OBS_SUPER_SECRET_PASSWORD", proc.stdout)
            res_move = json.loads(proc.stdout)
            self.assertTrue(res_move["ok"])
            self.assertEqual(res_move["counts"]["pages"], 1)
            self.assertEqual(res_move["counts"]["twitchAccounts"], 1)
            self.assertEqual(res_move["counts"]["obs"], 1)
            self.assertEqual(res_move["counts"]["playlists"], 1)
            self.assertTrue(any("unique" in w.lower() or "singleton" in w.lower() for w in res_move["warnings"]))

            # Verify source updated & target permissions strictly 0600
            s_dash_after = json.loads((root / "profiles" / "principal" / "dashboard.json").read_text(encoding="utf-8"))
            self.assertEqual([p["pid"] for p in s_dash_after["pages"]], ["page-1"])
            self.assertFalse((root / "profiles" / "principal" / "accounts" / "obs.json").exists())
            self.assertFalse((root / "profiles" / "principal" / "accounts" / "favorites-4242.json").exists())
            self.assertFalse((root / "profiles" / "principal" / "playlists" / "rock.m3u8").exists())

            t_acct = root / "profiles" / target_id / "accounts"
            self.assertEqual(stat.S_IMODE((t_acct / "twitch-accounts.json").stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE((t_acct / "obs.json").stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE((t_acct / "favorites-4242.json").stat().st_mode), 0o600)
            self.assertTrue((root / "profiles" / target_id / "playlists" / "rock-2.m3u8").is_file())

            # 4. Refusing to move the last remaining page out of source
            res_last = profiles.action_transfer({
                "sourceId": "principal",
                "targetId": target_id,
                "mode": "move",
                "pages": ["page-1"],
            }, root, legacy)
            self.assertFalse(res_last["ok"])
            self.assertTrue(any("dernière page" in w.lower() or "last page" in w.lower() for w in res_last["warnings"]))

    def test_profile_scoped_multi_displays_empty_default_and_migration(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "studio"
            legacy = Path(tmp) / "legacy"
            # Legacy dashboard.json with existing pages/widgets must remain untouched on migration
            root.mkdir(parents=True, exist_ok=True)
            (root / "dashboard.json").write_text(json.dumps({
                "schemaVersion": 1,
                "themeIndex": 1,
                "globalSettings": {},
                "currentPage": "p-main",
                "pages": [{"pid": "p-main", "name": "Accueil", "icon": "home"}],
                "widgets": [{"wid": "w1", "pid": "p-main", "kind": "clock", "gx": 0, "gy": 0, "gw": 12, "gh": 6}],
            }), encoding="utf-8")

            index, migrated = profiles.ensure_initialized(root, legacy)
            self.assertTrue(migrated)
            state0 = profiles.build_state(root, legacy, index)
            self.assertEqual(state0["activeDisplays"], {})
            self.assertEqual(state0["profiles"][0]["pageCount"], 1)
            self.assertEqual(state0["profiles"][0]["widgetCount"], 1)

            # Activate DP-3 (primary) -> uses profiles/principal/dashboard.json without breaking anything
            r1 = profiles.action_set_display_deck("DP-3", True, True, 64, 18, root, legacy)
            self.assertTrue(r1["ok"])
            self.assertTrue(r1["activeDisplays"]["DP-3"]["enabled"])
            self.assertTrue(r1["activeDisplays"]["DP-3"]["primary"])
            self.assertEqual(r1["activeDisplays"]["DP-3"]["pageCount"], 1)
            self.assertEqual(r1["activeDisplays"]["DP-3"]["widgetCount"], 1)

            # Activate new secondary screen HDMI-A-1 (2560x1440 -> native 128x72) inside Principal
            # -> NO new profile created, and HDMI-A-1 starts EMPTY (0 pages, 0 widgets)!
            r2 = profiles.action_set_display_deck("HDMI-A-1", True, False, 128, 72, root, legacy)
            self.assertTrue(r2["ok"])
            self.assertEqual(len(r2["profiles"]), 1)
            hdmi_cfg = r2["activeDisplays"]["HDMI-A-1"]
            self.assertTrue(hdmi_cfg["enabled"])
            self.assertFalse(hdmi_cfg["primary"])
            self.assertEqual((hdmi_cfg["canvasCols"], hdmi_cfg["canvasRows"]), (128, 72))
            self.assertEqual((hdmi_cfg["pageCount"], hdmi_cfg["widgetCount"]), (0, 0))
            hdmi_path = root / "profiles" / "principal" / "displays" / "HDMI-A-1.json"
            self.assertTrue(hdmi_path.is_file())
            hdmi_doc = json.loads(hdmi_path.read_text(encoding="utf-8"))
            self.assertEqual(hdmi_doc["pages"], [])
            self.assertEqual(hdmi_doc["widgets"], [])

            # Creating & switching to another profile isolates its display config completely
            r_new = profiles.action_create("Streaming", "", True, root, legacy)
            self.assertTrue(r_new["ok"])
            self.assertEqual(r_new["activeDisplays"], {})

            # Cloning Principal preserves both displays.json and displays/HDMI-A-1.json (including 128x72 grid)
            r_clone = profiles.action_clone("principal", "Copie", "", True, False, False, False, True, root, legacy)
            self.assertTrue(r_clone["ok"])
            self.assertTrue(r_clone["activeDisplays"]["HDMI-A-1"]["enabled"])
            self.assertEqual((r_clone["activeDisplays"]["HDMI-A-1"]["canvasCols"], r_clone["activeDisplays"]["HDMI-A-1"]["canvasRows"]), (128, 72))
            self.assertEqual(r_clone["activeDisplays"]["HDMI-A-1"]["pageCount"], 0)

            # Adjusting grid on HDMI-A-1 updates its layout file inside the active profile and clamps widgets
            clone_id = r_clone["profileId"]
            clone_hdmi = root / "profiles" / clone_id / "displays" / "HDMI-A-1.json"
            clone_hdmi.write_text(json.dumps({
                "schemaVersion": 1, "canvasCols": 128, "canvasRows": 72, "themeIndex": 0, "globalSettings": {},
                "currentPage": "p1", "pages": [{"pid": "p1", "name": "P1", "icon": ""}],
                "widgets": [{"wid": "w-low", "pid": "p1", "kind": "clock", "gx": 100, "gy": 60, "gw": 12, "gh": 6}],
            }), encoding="utf-8")
            r_grid = profiles.action_set_display_grid("HDMI-A-1", False, 64, 18, root, legacy)
            self.assertTrue(r_grid["ok"])
            reloaded = json.loads(clone_hdmi.read_text(encoding="utf-8"))
            self.assertLessEqual(reloaded["widgets"][0]["gx"] + reloaded["widgets"][0]["gw"], 64)
            self.assertLessEqual(reloaded["widgets"][0]["gy"] + reloaded["widgets"][0]["gh"], 18)

            # Primary (Edge) defaults to fullscreen=True, zoom=100%; non-Edge secondary defaults to windowed (fullscreen=False) and zoom=150%
            self.assertTrue(r1["activeDisplays"]["DP-3"]["fullscreen"])
            self.assertEqual(r1["activeDisplays"]["DP-3"]["zoomPercent"], 100)
            self.assertFalse(r_grid["activeDisplays"]["HDMI-A-1"]["fullscreen"])
            self.assertEqual(r_grid["activeDisplays"]["HDMI-A-1"]["zoomPercent"], 150)
            # Explicit zoom change (125%) updates both zoomPercent and grid atomically
            r_zoom = profiles.action_set_display_zoom("HDMI-A-1", 125, False, 102, 58, root, legacy)
            self.assertTrue(r_zoom["ok"])
            self.assertEqual(r_zoom["activeDisplays"]["HDMI-A-1"]["zoomPercent"], 125)
            self.assertEqual((r_zoom["activeDisplays"]["HDMI-A-1"]["canvasCols"], r_zoom["activeDisplays"]["HDMI-A-1"]["canvasRows"]), (102, 58))
            # Fine 5% step (135%) and 75% lower bound + Edge 200% (32x9) are preserved cleanly
            r_zoom_fine = profiles.action_set_display_zoom("HDMI-A-1", 137, False, 95, 53, root, legacy)
            self.assertTrue(r_zoom_fine["ok"])
            self.assertEqual(r_zoom_fine["activeDisplays"]["HDMI-A-1"]["zoomPercent"], 135)
            r_zoom_edge = profiles.action_set_display_zoom("DP-3", 200, True, 32, 9, root, legacy)
            self.assertTrue(r_zoom_edge["ok"])
            self.assertEqual(r_zoom_edge["activeDisplays"]["DP-3"]["zoomPercent"], 200)
            self.assertEqual((r_zoom_edge["activeDisplays"]["DP-3"]["canvasCols"], r_zoom_edge["activeDisplays"]["DP-3"]["canvasRows"]), (32, 9))
            profiles.action_set_display_zoom("DP-3", 100, True, 64, 18, root, legacy)
            profiles.action_set_display_zoom("HDMI-A-1", 125, False, 102, 58, root, legacy)
            # Explicit toggle to fullscreen ON on HDMI-A-1 preserves zoomPercent=125
            r_fs = profiles.action_set_display_fullscreen("HDMI-A-1", True, False, 102, 58, root, legacy)
            self.assertTrue(r_fs["ok"])
            self.assertTrue(r_fs["activeDisplays"]["HDMI-A-1"]["fullscreen"])
            self.assertEqual(r_fs["activeDisplays"]["HDMI-A-1"]["zoomPercent"], 125)
            # Switching back to windowed mode works and zoomPercent + fullscreen are preserved when cloning
            r_win = profiles.action_set_display_fullscreen("HDMI-A-1", False, False, 102, 58, root, legacy)
            self.assertTrue(r_win["ok"])
            self.assertFalse(r_win["activeDisplays"]["HDMI-A-1"]["fullscreen"])
            # Custom display label persists across display updates and profile cloning, and clears cleanly
            r_lbl = profiles.action_set_display_label("HDMI-A-1", "  Mon  Écran  Secondaire ", False, 102, 58, root, legacy)
            self.assertTrue(r_lbl["ok"])
            self.assertEqual(r_lbl["activeDisplays"]["HDMI-A-1"]["label"], "Mon Écran Secondaire")
            r_zoom_keep = profiles.action_set_display_zoom("HDMI-A-1", 125, False, 102, 58, root, legacy)
            self.assertEqual(r_zoom_keep["activeDisplays"]["HDMI-A-1"]["label"], "Mon Écran Secondaire")
            r_clone2 = profiles.action_clone(clone_id, "Copie Fenetre", "", True, False, False, False, True, root, legacy)
            self.assertTrue(r_clone2["ok"])
            self.assertFalse(r_clone2["activeDisplays"]["HDMI-A-1"]["fullscreen"])
            self.assertEqual(r_clone2["activeDisplays"]["HDMI-A-1"]["zoomPercent"], 125)
            self.assertEqual(r_clone2["activeDisplays"]["HDMI-A-1"]["label"], "Mon Écran Secondaire")
            r_clear = profiles.action_set_display_label("HDMI-A-1", "", False, 102, 58, root, legacy)
            self.assertTrue(r_clear["ok"])
            self.assertEqual(r_clear["activeDisplays"]["HDMI-A-1"]["label"], "")

    def test_profile_icon_and_avatar_photo_lifecycle(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "studio"
            legacy = Path(td) / "legacy"
            sample_png = Path(td) / "photo.png"
            sample_png.write_bytes(b"\x89PNG\r\n\x1a\n" + b"\x00" * 32)
            bad_txt = Path(td) / "not-image.txt"
            bad_txt.write_text("hello", encoding="utf-8")

            # Create profile with preset icon
            r_icon = profiles.action_create("Gaming", "", True, root, legacy, icon="gaming")
            self.assertTrue(r_icon["ok"])
            pid = r_icon["profileId"]
            self.assertEqual(r_icon["activeProfileIcon"], "gaming")
            self.assertEqual(r_icon["activeProfileAvatarPath"], "")

            # Reject unsupported avatar format
            r_bad = profiles.action_set_avatar(pid, None, str(bad_txt), False, root, legacy)
            self.assertFalse(r_bad["ok"])

            # Install custom photo -> copied inside profile dir and exposed with version
            r_photo = profiles.action_set_avatar(pid, None, str(sample_png), False, root, legacy)
            self.assertTrue(r_photo["ok"])
            avatar_path = Path(r_photo["activeProfileAvatarPath"])
            self.assertTrue(avatar_path.is_file())
            self.assertEqual(avatar_path.parent, (root / "profiles" / pid).resolve())
            self.assertTrue(bool(r_photo["activeProfileAvatarVersion"]))

            # Cloning preserves both icon and avatar file independently
            r_clone = profiles.action_clone(pid, "Gaming 2", "", True, False, False, False, False, root, legacy)
            self.assertTrue(r_clone["ok"])
            cloned = next(p for p in r_clone["profiles"] if p["id"] == r_clone["profileId"])
            self.assertEqual(cloned["icon"], "gaming")
            self.assertTrue(Path(cloned["avatarPath"]).is_file())
            self.assertNotEqual(cloned["avatarPath"], r_photo["activeProfileAvatarPath"])

            # Switching to a preset icon with clear_avatar removes the photo file
            r_sw_icon = profiles.action_set_avatar(pid, "stream", None, True, root, legacy)
            self.assertTrue(r_sw_icon["ok"])
            self.assertEqual(r_sw_icon["activeProfileIcon"], "stream")
            self.assertEqual(r_sw_icon["activeProfileAvatarPath"], "")
            self.assertFalse(avatar_path.exists())

            # Reset to default clears both icon and avatar
            r_reset = profiles.action_set_avatar(pid, "", None, True, root, legacy)
            self.assertTrue(r_reset["ok"])
            self.assertEqual(r_reset["activeProfileIcon"], "")
            self.assertEqual(r_reset["activeProfileAvatarPath"], "")


if __name__ == "__main__":
    unittest.main()
