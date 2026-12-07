#!/usr/bin/env python3
"""Turn NVIDIA's test_args.json into test-runs.txt for the run app.

Usage: test-runs.py <test_args.json> <test-runs.txt>

One line for each run of a sample: "<sample><TAB><arguments>". A
sample that NVIDIA's runner (run_tests.py) does not run, or that it
starts through a launcher that the snap does not have, gets one line
"<sample><TAB>!skip <reason>". A sample that needs more than one GPU
also gets a line "<sample><TAB>!gpus <number>". Samples without an
entry get no line.
"""
import json
import sys


def lines(config):
    for name, entry in sorted(config.items()):
        if not isinstance(entry, dict) or "python" in entry:
            continue
        if entry.get("min_gpus", 1) > 1:
            yield name, "!gpus {}".format(entry["min_gpus"])
        if entry.get("skip"):
            yield name, "!skip NVIDIA does not run it in its own tests"
        elif entry.get("launcher"):
            yield name, "!skip it needs the launcher " + entry["launcher"][0]
        elif isinstance(entry.get("args"), list):
            yield name, " ".join(entry["args"])
        else:
            for run in entry.get("runs", []):
                if not run.get("skip"):
                    yield name, " ".join(run.get("args", []))


def main(source, target):
    with open(source) as stream:
        config = json.load(stream)
    with open(target, "w") as stream:
        for name, text in lines(config):
            # The run app splits the arguments at spaces.
            assert "\t" not in text and "\n" not in text, name
            stream.write("{}\t{}\n".format(name, text))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
