import json

ROUTES = {
    "GET /": lambda event: {"service": "${{ values.name }}"},
    "GET /healthz": lambda event: {"status": "ok"},
}


def handler(event, context):
    route = ROUTES.get(f"{event['requestContext']['http']['method']} {event['rawPath']}")
    return {
        "statusCode": 200 if route else 404,
        "headers": {"content-type": "application/json"},
        "body": json.dumps(route(event) if route else {"error": "not found"}),
    }
