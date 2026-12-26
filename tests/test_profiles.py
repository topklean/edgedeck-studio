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


if __name__ == "__main__":
    unittest.main()
