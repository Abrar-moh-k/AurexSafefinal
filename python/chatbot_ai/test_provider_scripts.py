"""These checks must never contact a live provider or read real credentials."""
import os
import runpy
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch


DIRECTORY = Path(__file__).resolve().parent
SCRIPTS = ("test_openrouter.py", "encoding_test.py", "check_openrouter_auth.py")


class ProviderProbeSafetyTest(unittest.TestCase):
    def test_import_or_test_discovery_has_no_network_or_dotenv_side_effects(self):
        with patch("urllib.request.urlopen") as urlopen, patch("httpx.AsyncClient") as client, patch("dotenv.load_dotenv") as dotenv:
            for script in SCRIPTS:
                runpy.run_path(str(DIRECTORY / script), run_name="synthetic_import")
            urlopen.assert_not_called()
            client.assert_not_called()
            dotenv.assert_not_called()

    def test_direct_execution_is_disabled_without_explicit_live_opt_in(self):
        env = dict(os.environ, ALLOW_LIVE_PROVIDER_TEST="", AI_API_KEY="synthetic-not-a-real-key", AI_BASE_URL="http://127.0.0.1:9")
        for script in SCRIPTS:
            result = subprocess.run([sys.executable, str(DIRECTORY / script)], cwd=DIRECTORY, env=env,
                                    capture_output=True, text=True, timeout=10, check=False)
            self.assertIn("Live provider probe disabled", result.stdout, script)
            self.assertNotIn("HTTP Status", result.stdout, script)


if __name__ == "__main__":
    unittest.main()
