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
            self.assertTrue(any("unique" in w.lower() for w in res_move["warnings"]))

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
            self.assertTrue(any("dernière page" in w.lower() for w in res_last["warnings"]))

    def test_parallel_display_decks_option_b_and_adaptive_grid(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "studio"
            legacy = Path(tmp) / "legacy"
            profiles.ensure_initialized(root, legacy)

            # Activate DP-3 on Principal (64x18)
            r1 = profiles.action_set_display_deck("DP-3", True, "principal", "DP-3 · Edge", 64, 18, root, legacy)
            self.assertTrue(r1["ok"])
            self.assertFalse(r1["createdProfile"])
            self.assertEqual(r1["displayDecks"]["DP-3"], {"enabled": True, "profileId": "principal"})

            # Activate non-touch HDMI-A-1 (1920x1080 -> 64x36) without profileId -> Option B auto-creates dedicated profile
            r2 = profiles.action_set_display_deck("HDMI-A-1", True, "", "HDMI-A-1 · LG", 64, 36, root, legacy)
            self.assertTrue(r2["ok"])
            self.assertTrue(r2["createdProfile"])
            hdmi_pid = r2["profileId"]
            self.assertNotEqual(hdmi_pid, "principal")
            self.assertTrue(r2["displayDecks"]["DP-3"]["enabled"])
            self.assertTrue(r2["displayDecks"]["HDMI-A-1"]["enabled"])
            hdmi_summary = next(p for p in r2["profiles"] if p["id"] == hdmi_pid)
            self.assertEqual((hdmi_summary["canvasCols"], hdmi_summary["canvasRows"]), (64, 36))

            # Place a widget near the bottom of 64x36 then shrink grid to 64x18 -> clamped safely
            hdmi_dash_path = root / "profiles" / hdmi_pid / "dashboard.json"
            hdmi_dash = json.loads(hdmi_dash_path.read_text(encoding="utf-8"))
            hdmi_dash["widgets"] = [
                {"wid": "w-low", "pid": "page-1", "kind": "clock", "label": "Bas", "gx": 0, "gy": 28, "gw": 12, "gh": 6}
            ]
            hdmi_dash_path.write_text(json.dumps(hdmi_dash), encoding="utf-8")
            r3 = profiles.action_set_profile_grid(hdmi_pid, 64, 18, root, legacy)
            self.assertTrue(r3["ok"])
            reloaded = json.loads(hdmi_dash_path.read_text(encoding="utf-8"))
            self.assertNotIn("canvasCols", reloaded)
            self.assertNotIn("canvasRows", reloaded)
            self.assertLessEqual(reloaded["widgets"][0]["gy"] + reloaded["widgets"][0]["gh"], 18)

            # Deleting the auto-created profile disables & clears its displayDecks entry cleanly
            r4 = profiles.action_delete(hdmi_pid, root, legacy)
            self.assertTrue(r4["ok"])
            self.assertEqual(r4["displayDecks"]["HDMI-A-1"], {"enabled": False, "profileId": ""})
            self.assertEqual(r4["displayDecks"]["DP-3"], {"enabled": True, "profileId": "principal"})


if __name__ == "__main__":
    unittest.main()
