"""Copy animation tracks from one Tripo GLB onto the same character's base GLB.

Usage: python3 tools/merge_glb_animations.py base.glb motions.glb output.glb
The skinned mesh and textures come from base.glb. Both inputs must use the same
named skeleton joints; the motion GLB may have a different mesh export name.
"""

import argparse
import copy
import json
import struct
from pathlib import Path

JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942


def read_glb(path: Path):
    data = path.read_bytes()
    magic, version, total = struct.unpack_from("<III", data)
    if magic != 0x46546C67 or version != 2 or total != len(data):
        raise ValueError(f"Invalid GLB: {path}")
    offset = 12
    chunks = {}
    while offset < len(data):
        length, kind = struct.unpack_from("<II", data, offset)
        offset += 8
        chunks[kind] = data[offset : offset + length]
        offset += length
    if JSON_CHUNK not in chunks or BIN_CHUNK not in chunks:
        raise ValueError(f"GLB needs JSON and BIN chunks: {path}")
    return json.loads(chunks[JSON_CHUNK]), chunks[BIN_CHUNK]


def write_glb(path: Path, doc: dict, binary: bytes):
    encoded = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode()
    encoded += b" " * (-len(encoded) % 4)
    binary += b"\0" * (-len(binary) % 4)
    total = 12 + 8 + len(encoded) + 8 + len(binary)
    with path.open("wb") as out:
        out.write(struct.pack("<III", 0x46546C67, 2, total))
        out.write(struct.pack("<II", len(encoded), JSON_CHUNK))
        out.write(encoded)
        out.write(struct.pack("<II", len(binary), BIN_CHUNK))
        out.write(binary)


def merge(base_path: Path, motion_path: Path, output_path: Path):
    base, base_bin = read_glb(base_path)
    motions, motion_bin = read_glb(motion_path)
    if len(base["buffers"]) != 1 or len(motions["buffers"]) != 1:
        raise ValueError("Only single-buffer GLBs are supported")
    base_nodes = {node.get("name"): i for i, node in enumerate(base["nodes"])}
    motion_nodes = motions["nodes"]
    for skin in motions.get("skins", []):
        for joint in skin["joints"]:
            if motion_nodes[joint].get("name") not in base_nodes:
                raise ValueError(f"Joint missing from base: {motion_nodes[joint].get('name')}")

    view_start = len(base.get("bufferViews", []))
    accessor_start = len(base.get("accessors", []))
    binary_start = len(base_bin)
    for view in motions.get("bufferViews", []):
        new_view = copy.deepcopy(view)
        if new_view.get("buffer", 0) != 0:
            raise ValueError("Unexpected buffer index in motion GLB")
        new_view["byteOffset"] = new_view.get("byteOffset", 0) + binary_start
        base["bufferViews"].append(new_view)
    for accessor in motions.get("accessors", []):
        new_accessor = copy.deepcopy(accessor)
        if "sparse" in new_accessor:
            raise ValueError("Sparse animation accessors are not supported")
        if "bufferView" in new_accessor:
            new_accessor["bufferView"] += view_start
        base["accessors"].append(new_accessor)

    existing = {anim.get("name") for anim in base.get("animations", [])}
    for anim in motions.get("animations", []):
        if anim.get("name") in existing:
            raise ValueError(f"Duplicate animation: {anim.get('name')}")
        new_anim = copy.deepcopy(anim)
        for sampler in new_anim["samplers"]:
            sampler["input"] += accessor_start
            sampler["output"] += accessor_start
        for channel in new_anim["channels"]:
            name = motion_nodes[channel["target"]["node"]].get("name")
            if name not in base_nodes:
                raise ValueError(f"Animated node missing from base: {name}")
            channel["target"]["node"] = base_nodes[name]
        base["animations"].append(new_anim)

    merged_bin = base_bin + motion_bin
    base["buffers"][0]["byteLength"] = len(merged_bin)
    write_glb(output_path, base, merged_bin)
    print(f"Merged {len(motions.get('animations', []))} clips into {output_path}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("motions", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    merge(args.base, args.motions, args.output)
