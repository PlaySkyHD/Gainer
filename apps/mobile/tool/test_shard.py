"""Splits the Flutter test files into CI shards and prints the files of one shard.

Every run checks that the shards together contain every test file exactly once,
so a new file can never fall between shards. Files are balanced by size, the
largest first onto the lightest shard, which keeps the order deterministic.

Usage: python3 tool/test_shard.py --total 3 --index 0
"""

import argparse
import pathlib
import sys


def shards(files: list[pathlib.Path], total: int) -> list[list[pathlib.Path]]:
    buckets: list[list[pathlib.Path]] = [[] for _ in range(total)]
    loads = [0] * total
    for path in sorted(files, key=lambda item: (-item.stat().st_size, item.as_posix())):
        lightest = loads.index(min(loads))
        buckets[lightest].append(path)
        loads[lightest] += path.stat().st_size
    return [sorted(bucket) for bucket in buckets]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--total", type=int, required=True)
    parser.add_argument("--index", type=int, required=True)
    parser.add_argument("--root", default="test")
    args = parser.parse_args()
    if args.total < 1 or not 0 <= args.index < args.total:
        parser.error("index must be between 0 and total - 1")

    files = sorted(pathlib.Path(args.root).rglob("*_test.dart"))
    if not files:
        print(f"No test files under {args.root}.", file=sys.stderr)
        return 1
    split = shards(files, args.total)
    assigned = [path for bucket in split for path in bucket]
    if sorted(assigned) != files or len(set(assigned)) != len(files):
        print("Shards do not cover every test file exactly once.", file=sys.stderr)
        return 1
    print(
        f"Shard {args.index + 1}/{args.total}: {len(split[args.index])} of {len(files)} test files.",
        file=sys.stderr,
    )
    for path in split[args.index]:
        print(path.as_posix())
    return 0


if __name__ == "__main__":
    sys.exit(main())
