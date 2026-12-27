"""Log every uploaded file that S3 reports through SQS."""

import json
from urllib.parse import unquote_plus


def handler(event, context):
    for message in event["Records"]:
        queue = message["eventSourceARN"].split(":")[-1]
        body = json.loads(message["body"])

        # S3 sends one test message without Records when it is first connected.
        for record in body.get("Records", []):
            key = unquote_plus(record["s3"]["object"]["key"])
            size = record["s3"]["object"].get("size", 0)
            if size == 0:
                raise ValueError(f"{key} is empty")
            print(json.dumps({"queue": queue, "key": key, "size_bytes": size}))
