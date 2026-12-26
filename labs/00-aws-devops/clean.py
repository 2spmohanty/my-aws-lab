"""Destroy everything one part of this module created.

Usage, from the repository root:

    make clean PART=01-s3-and-state

Only resources recorded in that part's own state are touched. S3 refuses to
delete a bucket that still holds objects or old versions, so buckets in the
state are emptied before Terraform destroys them.
"""

import argparse
import json
import subprocess
import sys
from pathlib import Path

import boto3
from botocore.exceptions import ClientError

MODULE_DIR = Path(__file__).resolve().parent


def terraform(part: Path, *args: str, capture: bool = False) -> str:
    result = subprocess.run(
        ["terraform", f"-chdir={part}", *args],
        check=True,
        text=True,
        stdout=subprocess.PIPE if capture else None,
    )
    return result.stdout or ""


def managed_resources(part: Path) -> list[dict]:
    """Return the resources this part owns. Data sources are only read, so skip them."""
    state = json.loads(terraform(part, "show", "-json", capture=True))
    resources = state.get("values", {}).get("root_module", {}).get("resources", [])
    return [r for r in resources if r["mode"] == "managed"]


def empty_bucket(name: str, region: str) -> int:
    """Delete every object version and delete marker, and return how many there were."""
    s3 = boto3.client("s3", region_name=region)
    try:
        s3.head_bucket(Bucket=name)
    except ClientError as error:
        if error.response["Error"]["Code"] == "404":
            return 0  # Already deleted outside Terraform, which destroy accepts.
        raise
    deleted = 0
    for page in s3.get_paginator("list_object_versions").paginate(Bucket=name):
        entries = page.get("Versions", []) + page.get("DeleteMarkers", [])
        if not entries:
            continue
        objects = [{"Key": e["Key"], "VersionId": e["VersionId"]} for e in entries]
        response = s3.delete_objects(Bucket=name, Delete={"Objects": objects, "Quiet": True})
        if response.get("Errors"):
            sys.exit(f"Could not empty {name}: {response['Errors'][0]}")
        deleted += len(objects)
    return deleted


def main() -> None:
    parts = sorted(p.parent.name for p in MODULE_DIR.glob("*/versions.tf"))
    parser = argparse.ArgumentParser(description="Destroy everything one part created.")
    parser.add_argument("part", choices=parts)
    parser.add_argument("--yes", action="store_true", help="skip the confirmation")
    args = parser.parse_args()
    part = MODULE_DIR / args.part

    resources = managed_resources(part)
    if not resources:
        print(f"{args.part}: the state is empty, so there is nothing to destroy.")
        return

    account = boto3.client("sts").get_caller_identity()["Account"]
    print(f"To be destroyed in account {account}:")
    for resource in resources:
        print(f"  {resource['address']}  ({resource['values'].get('id', 'no id')})")
    if not args.yes and input(f"Type {args.part} to continue: ") != args.part:
        sys.exit("Nothing was destroyed.")

    for resource in resources:
        if resource["type"] == "aws_s3_bucket":
            bucket = resource["values"]
            count = empty_bucket(bucket["bucket"], bucket["region"])
            print(f"Emptied {bucket['bucket']}: {count} object versions deleted.")

    terraform(part, "destroy", "-auto-approve", "-input=false")

    left = managed_resources(part)
    if left:
        sys.exit(f"Still in the state: {', '.join(r['address'] for r in left)}")
    for name in ("terraform.tfstate", "terraform.tfstate.backup"):
        (part / name).unlink(missing_ok=True)
    print(f"{args.part}: everything is destroyed and the local state files are removed.")


if __name__ == "__main__":
    main()
