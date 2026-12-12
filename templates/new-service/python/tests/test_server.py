import json
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import urlopen

from app.server import create_server


class ServerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = create_server(0)
        cls.url = f"http://localhost:{cls.server.server_port}"
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def test_is_healthy(self):
        with urlopen(f"{self.url}/healthz") as response:
            self.assertEqual(json.load(response), {"status": "ok"})

    def test_unknown_address(self):
        with self.assertRaises(HTTPError) as error:
            urlopen(f"{self.url}/nothing")
        self.assertEqual(error.exception.code, 404)
        error.exception.close()
