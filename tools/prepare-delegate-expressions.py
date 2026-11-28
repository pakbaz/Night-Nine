"""Derive the delegates' facial patches from the final Sentinel Point room painting."""
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ROOM = ROOT / "art/environments/sentinel-point/room.png"
RUNTIME = ROOT / "game/assets/illustrated/cast"
spec = importlib.util.spec_from_file_location("expression", Path(__file__).with_name("prepare-archivist-sprite.py"))
expression = importlib.util.module_from_spec(spec)
spec.loader.exec_module(expression)

# Source-pixel landmarks follow the angle of each face in the room painting.
DELEGATES = {
    "general_us": {
        "upper_lids": [[(219,395),(223,390),(229,386),(236,381),(239,380)],
                       [(257,376),(259,375),(262,373),(264,373)]],
        "lower_lids": [[(219,395),(224,392),(231,390),(236,384),(239,380)],
                       [(257,376),(259,378),(262,377),(264,373)]],
        "eye_box": (214,367,55,34),
    },
    "general_cn": {
        "upper_lids": [[(1411,390),(1414,389.6),(1416.5,390.5),(1418.8,393),(1421,396)],
                       [(1439.4,397.3),(1441.5,396.7),(1444,397.6),(1448,400),(1453.8,403)]],
        "lower_lids": [[(1411,390),(1414,392),(1416.5,394.5),(1418.8,395.3),(1421,396)],
                       [(1439.4,397.3),(1441.5,399.8),(1444,401.5),(1448,402.5),(1453.8,403)]],
        "eye_box": (1404,382,57,30),
    },
}


def prepare(actor_id, landmarks, pixels):
    eyes = landmarks["eye_box"]
    frames = {}
    pieces = []
    for name, weight in (("blink_half",.52),("blink_closed",1.0)):
        piece = expression.blink(pixels,weight,landmarks["upper_lids"],landmarks["lower_lids"],eyes)
        pieces.append((name,piece,eyes))
    width = max(piece.width for _,piece,_ in pieces) + 2
    height = sum(piece.height + 2 for _,piece,_ in pieces)
    atlas = Image.new("RGBA",(width,height))
    top = 0
    for name,piece,box in pieces:
        atlas.paste(piece,(0,top))
        frames[name] = {"source_origin":list(box[:2]),"atlas_region":[0,top,*piece.size]}
        top += piece.height + 2
    runtime = RUNTIME / actor_id
    runtime.mkdir(parents=True,exist_ok=True)
    filename = actor_id+"-face-atlas.png"
    atlas.save(runtime/filename,optimize=True)
    manifest = {
        "reference": str(ROOM.relative_to(ROOT)), "reference_sha256":hashlib.sha256(ROOM.read_bytes()).hexdigest(),
        "atlas":filename, "frames":frames,
    }
    (runtime/"sprite.json").write_text(json.dumps(manifest,indent=2)+"\n")


if __name__ == "__main__":
    rgb = np.asarray(Image.open(ROOM).convert("RGB"),dtype=float)
    for who,marks in DELEGATES.items():
        prepare(who,marks,rgb)
