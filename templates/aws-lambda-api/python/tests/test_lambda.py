import json
import unittest

from app.lambda_function import handler


def get(path):
    return handler({"rawPath": path, "requestContext": {"http": {"method": "GET"}}}, None)


class LambdaTest(unittest.TestCase):
    def test_is_healthy(self):
        response = get("/healthz")
        self.assertEqual(response["statusCode"], 200)
        self.assertEqual(json.loads(response["body"]), {"status": "ok"})

    def test_unknown_address(self):
        self.assertEqual(get("/nothing")["statusCode"], 404)
