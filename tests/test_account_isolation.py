import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import main

OPERATOR_ENV = {
    f"{prefix}_{name}": value
    for prefix in ("SPOTIPY", "SPOTIFY")
    for name, value in {
        "CLIENT_ID": "id",
        "CLIENT_SECRET": "secret",
        "REFRESH_TOKEN": "operator-refresh",
        "REDIRECT_URI": "http://127.0.0.1:8888/callback",
    }.items()
}


class TestAccountIsolation(unittest.TestCase):
    """Asserts whose credentials Spotify receives for a command."""

    def setUp(self):
        self.sent = []

        def fake_request(_session, method, url, headers=None, **_kwargs):
            self.sent.append((url, (headers or {}).get("Authorization")))
            response = requests.Response()
            response.url = url
            response.status_code = 204
            response._content = b""
            if url.endswith("/api/token"):
                response.status_code = 200
                response._content = b'{"access_token": "operator", "expires_in": 3600, "scope": ""}'
            return response

        cwd = os.getcwd()
        self.addCleanup(os.chdir, cwd)
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        os.chdir(tmp.name)  # keeps spotipy away from the operator's .cache file

        for p in (
            patch.dict(os.environ, OPERATOR_ENV),
            patch.object(requests.Session, "request", fake_request),
        ):
            p.start()
            self.addCleanup(p.stop)

    def test_network_command_without_user_token_never_reaches_spotify(self):
        for token in (None, ""):
            with self.subTest(token=token), patch.object(main, "MCP_TRANSPORT", "sse"):
                self.assertIn("error", main.pause_playback(access_token=token))
                self.assertEqual(self.sent, [])

    def test_network_command_uses_the_user_token(self):
        with patch.object(main, "MCP_TRANSPORT", "sse"):
            self.assertNotIn("error", main.pause_playback(access_token="user"))
        self.assertEqual([auth for _, auth in self.sent], ["Bearer user"])

    def test_local_stdio_command_still_uses_operator_credentials(self):
        with patch.object(main, "MCP_TRANSPORT", "stdio"):
            self.assertNotIn("error", main.pause_playback())
        self.assertEqual(self.sent[-1][1], "Bearer operator")


if __name__ == "__main__":
    unittest.main()
