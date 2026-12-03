"""Generate three original example projects in the versioned format."""
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def examples():
    editor = (ROOT / "scripts" / "ui" / "studio.gd").read_text(encoding="utf-8")
    colors = json.loads(re.search(r"^const COLOR_VALUES = (\[.*\])", editor, re.MULTILINE)[1])
    palette = ["00000000", *(color + "ff" for color in colors), "ffffffff"]
    projects = ROOT / "examples"
    projects.mkdir(exist_ok=True)

    def save(filename, cells, game=None):
        data = {"format": "VoxelStudio", "version": 1, "size": 32, "palette": palette,
                "cells": [[x, y, z, color] for (x, y, z), color in sorted(cells.items())], "game": game or {}}
        (projects / filename).write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":"))+"\n", encoding="utf-8")

    garden = {(x, 0, z): 27 if (x + z) % 4 else 26 for x in range(7, 24) for z in range(7, 24)}
    for x in range(11, 20):
        for z in range(11, 20):
            for y in range(1, 5):
                if (x in (11, 19) or z in (11, 19)) and not (z == 19 and x in (14, 15, 16) and y < 4):
                    garden[x, y, z] = 23 if y != 3 else 24
    for height in range(6):
        for z in range(10, 21):
            for x in (10 + height, 20 - height):
                garden[x, height + 5, z] = 17 + height % 2
    save("garden.voxelproject", garden)

    program = '# Очистите сцену и запустите программу по шагам.\nclear()\nfor x in range(8):\n    for z in range(8):\n        cube(x + 12, 0, z + 12, "green")\nfor y in range(1, 10):\n    cube(15, y, 15, "blue")\n'
    blocks = [["start", 0, 40, 100, ""], ["block_1", 1, 250, 100, 'cube(15, 1, 15, "blue")'],
              ["block_2", 1, 500, 100, 'cube(15, 2, 15, "blue")']]
    save("algorithm_tower.voxelproject", {}, {"code": program, "blocks": blocks, "links": [["start", "block_1"], ["block_1", "block_2"]]})

    course = {(x, 0, z): (27 if z % 3 == 0 else 26) for x in range(3, 29) for z in range(3, 29)}
    for z in (10, 17, 24):
        for x in range(5, 27):
            gap = 9 if z == 17 else 21
            if abs(x - gap) > 2:
                for y in range(1, 3):
                    course[x, y, z] = 10 if y == 1 else 12
    lookup = ["Старт", "Финиш", "Монета", "Ключ", "Дверь", "Ловушка", "Чекпойнт", "Противник"]
    placements = [(0, 17, 26), (1, 17, 5), (2, 21, 22), (2, 21, 19), (2, 9, 15),
                  (2, 9, 12), (2, 21, 8), (3, 7, 13), (4, 17, 8), (5, 19, 20),
                  (6, 9, 16), (7, 24, 13)]
    objects = [{"kind": kind, "name": lookup[kind], "position": [x, 1, z]} for kind, x, z in placements]
    objects[8]["name"] = "exit"
    rules = 'score = 0\n\ndef on_coin_collected():\n    global score\n    score += 1\n    if score >= 5:\n        open_door("exit")\n'
    save("coin_circuit.voxelproject", course, {"objects": objects, "game_code": rules})


if __name__ == "__main__":
    examples()
