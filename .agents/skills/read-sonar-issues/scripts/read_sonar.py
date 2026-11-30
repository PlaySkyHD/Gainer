#!/usr/bin/env python3
"""Read SonarCloud PR gate, all unresolved issues and all security hotspots."""
import argparse
import base64
import json
import os
import sys
import urllib.parse
import urllib.request


def request(endpoint, params):
    url = "https://sonarcloud.io/api/" + endpoint + "?" + urllib.parse.urlencode(params)
    headers = {"Accept": "application/json"}
    token = os.environ.get("SONAR_TOKEN")
    if token:
        credentials = base64.b64encode((token + ":").encode()).decode()
        headers["Authorization"] = "Basic " + credentials
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=30) as response:
        return json.load(response)


def pages(endpoint, params, key):
    result = []
    page = 1
    while True:
        data = request(endpoint, dict(params, p=page, ps=100))
        batch = data[key]
        paging = data["paging"]
        if not isinstance(batch, list) or paging["pageIndex"] != page:
            raise ValueError("Invalid Sonar pagination")
        total = paging["total"]
        if not isinstance(total, int) or total < 0:
            raise ValueError("Invalid Sonar total")
        result.extend(batch)
        if len(result) >= total:
            return result
        if not batch:
            raise ValueError("Sonar pagination ended before total")
        page += 1
        if page > 10000:
            raise ValueError("Sonar pagination exceeded safety bound")


def read_sonar(project, pr):
    gate = request("qualitygates/project_status", {"projectKey": project, "pullRequest": pr})
    return {
        "project": project, "pullRequest": pr,
        "headShaVerified": False,
        "projectStatus": gate["projectStatus"],
        "issues": pages("issues/search", {
            "componentKeys": project, "pullRequest": pr, "resolved": "false"
        }, "issues"),
        "hotspots": pages("hotspots/search", {
            "projectKey": project, "pullRequest": pr
        }, "hotspots"),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True)
    parser.add_argument("--pr", required=True, type=int)
    args = parser.parse_args()
    if args.pr < 1:
        parser.error("--pr must be positive")
    try:
        print(json.dumps(read_sonar(args.project, args.pr), ensure_ascii=False, indent=2))
    except (OSError, ValueError, KeyError) as error:
        print(f"Sonar read failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
