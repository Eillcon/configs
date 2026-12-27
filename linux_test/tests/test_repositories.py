"""Repository text and signature-policy tests, never modify host Pacman."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import repositories as r
import install

ORIGINAL = "[options]\nSigLevel = Required DatabaseOptional\n[core]\nInclude = /etc/pacman.d/mirrorlist\n[extra]\nInclude = /etc/pacman.d/mirrorlist\n#[multilib]\n#Include = /etc/pacman.d/mirrorlist\n"


class RepoTests(unittest.TestCase):
    def test_append_does_not_change_original(self):
        result = r.append_cachyos(ORIGINAL, ["core", "extra"])
        self.assertTrue(result.startswith(ORIGINAL))
        self.assertIn("[cachyos]\nSigLevel = Required DatabaseOptional TrustedOnly", result)
        self.assertIn("Usage = Sync Search Upgrade", result)
        self.assertLess(result.index("[extra]"), result.index("[cachyos]"))
        self.assertNotIn("cachyos-core", result)

    def test_existing_repo_not_overwritten(self):
        with self.assertRaisesRegex(ValueError, "Existing"):
            r.append_cachyos(ORIGINAL, ["core", "extra", "cachyos"])
        with self.assertRaisesRegex(ValueError, "already defined"):
            r.append_cachyos(ORIGINAL+"\n[cachyos]\n", ["core", "extra"])

    def test_refuse_cachyos_precedence(self):
        with self.assertRaisesRegex(ValueError, "precedes"):
            r.check_order(["cachyos", "core", "extra"])
        with self.assertRaisesRegex(ValueError, "precedes"):
            r.check_order(["core", "extra", "cachyos", "multilib"])
        r.check_order(["core", "extra", "multilib", "cachyos"])

    def test_multilib_only_stock_stanza(self):
        expected = ORIGINAL.replace("#[multilib]", "[multilib]").replace(
            "#Include = /etc/pacman.d/mirrorlist", "Include = /etc/pacman.d/mirrorlist")
        self.assertEqual(r.enable_multilib_text(ORIGINAL, ["core", "extra"]), expected)
        with self.assertRaisesRegex(ValueError, "Custom"):
            r.enable_multilib_text(ORIGINAL.replace("#Include", "#Other"), ["core", "extra"])

    def test_full_primary_fingerprint_only(self):
        primary = "pub:-:4096:1:ABC:0:0::::\nfpr:::::::::" + r.FINGERPRINT + ":\n"
        r.validate_fingerprint(primary + "sub:-:4096:1:DEF:0:0::::\nfpr:::::::::OTHER:\n")
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            r.validate_fingerprint(primary.replace(r.FINGERPRINT, "WRONG"))
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            r.validate_fingerprint(primary + primary)
        with self.assertRaisesRegex(ValueError, "revoked"):
            r.validate_fingerprint(primary.replace("pub:-", "pub:r"))

    def test_no_signing_wrong_key(self):
        with patch.object(r, "output", side_effect=["/etc/pacman.d/gnupg",
                "pub:-:4096:1:ABC:0:0::::\nfpr:::::::::WRONG:\n"]), patch.object(r, "run") as run:
            with self.assertRaises(ValueError):
                r.trust_cachyos()
            self.assertEqual(run.call_count, 1)
            self.assertIn("--recv-keys", run.call_args.args)

    def test_secure_effective_signature_policy(self):
        with patch.object(r, "output", return_value="PackageRequired PackageTrustedOnly DatabaseOptional DatabaseTrustedOnly"):
            r.check_signature_policy("cachyos")
        for policy in ("Optional", "PackageRequired PackageTrustAll", "Never", "DatabaseRequired"):
            with self.subTest(policy=policy), patch.object(r, "output", return_value=policy):
                with self.assertRaises(ValueError):
                    r.check_signature_policy("cachyos")

    def test_explicit_package_targets(self):
        p = {"native": ["pacman", "linux-cachyos", "linux-cachyos-lts-headers", "cachyos-keyring", "linux"]}
        self.assertEqual(install.native_targets(p, ["core", "extra", "cachyos"]),
            ["pacman", "cachyos/linux-cachyos", "cachyos/linux-cachyos-lts-headers",
             "cachyos/cachyos-keyring", "linux"])

    def test_main_cachyos_headers_require_explicit_pahole(self):
        p = {"native": ["linux-cachyos", "linux-cachyos-headers", "pahole", "pacman"]}
        self.assertEqual(install.native_targets(p, ["core", "extra", "cachyos"]),
                         ["cachyos/linux-cachyos", "cachyos/linux-cachyos-headers",
                          "cachyos/pahole", "pacman"])
        self.assertEqual(install.native_targets({"native": ["linux", "linux-headers", "pahole"]},
                                                ["core", "extra"]), ["linux", "linux-headers", "pahole"])

    def test_rt_lto_requires_repo(self):
        p = {"kernels": ["linux-cachyos", "linux-cachyos-rt-bore-lto"],
             "native": ["linux-cachyos-rt-bore-lto-headers"]}
        self.assertFalse(install.kernel_source_ready(p, ["core", "extra", "cachyos"]))
        self.assertTrue(install.kernel_source_ready(p, ["core", "extra", "cachyos-v3", "cachyos"]))
        with self.assertRaises(ValueError):
            install.native_targets(p, ["core", "extra", "cachyos"])
        self.assertEqual(install.native_targets(p, ["core", "extra", "cachyos-v3", "cachyos"]),
                         ["cachyos-v3/linux-cachyos-rt-bore-lto-headers"])


if __name__ == "__main__":
    unittest.main()
