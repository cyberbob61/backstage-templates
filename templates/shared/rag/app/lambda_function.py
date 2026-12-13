import json


def ask(event):
    question = json.loads(event.get("body") or "{}").get("question")
    if not question:
        return 400, {"error": "question is missing"}
    # TODO: find the parts of the documents that fit the question in a Bedrock Knowledge Base.
    # TODO: send them with the question to a model in Bedrock, return the answer and its sources.
    return 501, {"error": "not implemented"}


ROUTES = {
    "GET /": lambda event: (200, {"service": "${{ values.name }}"}),
    "GET /healthz": lambda event: (200, {"status": "ok"}),
    "POST /ask": ask,
}


def handler(event, context):
    route = ROUTES.get(f"{event['requestContext']['http']['method']} {event['rawPath']}")
    status, body = route(event) if route else (404, {"error": "not found"})
    return {
        "statusCode": status,
        "headers": {"content-type": "application/json"},
        "body": json.dumps(body),
    }
