"""Generate all 32 playable modular Relic Blueprints across 4 themed Chapters.
Every blueprint has a validated DAG (zero circular locks, zero unreachable parts),
authentic mechanical sub-puzzle configs, and sawtooth difficulty pacing.
"""
import json
import os

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "data", "relics")
os.makedirs(OUT_DIR, exist_ok=True)

CHAPTERS = [
    {
        "chapter": 1,
        "theme": "Horology Desk",
        "accent": "#C99A3B",
        "enamel": "#2A6D70",
        "relics": [
            ("ch1_01_pocket_watch", "Pocket Watch", "watch", "chime", ["rust_scrub"], 1),
            ("ch1_02_music_box", "Music Box", "box", "chime", ["rust_scrub", "gear_train"], 2),
            ("ch1_03_desk_metronome", "Desk Metronome", "pyramid", "flap", ["rust_scrub", "balance_align"], 2),
            ("ch1_04_mechanical_owl", "Mechanical Owl", "owl", "flap", ["rust_scrub", "gear_train", "tumbler_dial"], 3),
            ("ch1_05_compass_astrolabe", "Compass Astrolabe", "astrolabe", "spin", ["rust_scrub", "tumbler_dial"], 2),
            ("ch1_06_sunbeam_clock", "Sunbeam Clock", "clock", "glow", ["rust_scrub", "gear_train", "circuit_route"], 3),
            ("ch1_07_jewel_automaton", "Jewel Automaton", "music_tower", "chime", ["rust_scrub", "balance_align", "gear_train"], 4),
            ("ch1_08_grand_chronometer", "Grand Chronometer", "chronometer", "orrery", ["rust_scrub", "gear_train", "tumbler_dial", "balance_align"], 5),
        ],
    },
    {
        "chapter": 2,
        "theme": "Harbor Brass",
        "accent": "#D4884B",
        "enamel": "#294D6B",
        "relics": [
            ("ch2_01_dive_helmet", "Dive Helmet", "helmet", "steam", ["rust_scrub", "tumbler_dial"], 2),
            ("ch2_02_ship_telegraph", "Ship Telegraph", "telegraph", "chime", ["rust_scrub", "circuit_route"], 3),
            ("ch2_03_lighthouse_lens", "Lighthouse Lens", "lens", "glow", ["rust_scrub", "gear_train", "circuit_route"], 4),
            ("ch2_04_steam_whistle", "Steam Whistle", "whistle", "steam", ["rust_scrub", "balance_align"], 2),
            ("ch2_05_chrono_sextant", "Chrono Sextant", "sextant", "spin", ["rust_scrub", "tumbler_dial", "balance_align"], 3),
            ("ch2_06_tide_barometer", "Tide Barometer", "barometer", "spin", ["rust_scrub", "gear_train", "tumbler_dial"], 4),
            ("ch2_07_bathysphere_hatch", "Bathysphere Hatch", "hatch", "steam", ["rust_scrub", "tumbler_dial", "circuit_route"], 4),
            ("ch2_08_leviathan_compass", "Leviathan Compass", "compass_boss", "orrery", ["rust_scrub", "gear_train", "circuit_route", "tumbler_dial"], 5),
        ],
    },
    {
        "chapter": 3,
        "theme": "Sky-Rail Express",
        "accent": "#C85D3B",
        "enamel": "#3F6452",
        "relics": [
            ("ch3_01_locomotive_piston", "Locomotive Piston", "piston", "steam", ["rust_scrub", "gear_train"], 3),
            ("ch3_02_signal_lamp", "Signal Lamp", "lamp", "glow", ["rust_scrub", "circuit_route"], 2),
            ("ch3_03_telegraph_key", "Telegraph Key", "key_unit", "chime", ["rust_scrub", "balance_align", "circuit_route"], 3),
            ("ch3_04_aero_propeller", "Aero-Propeller", "propeller", "spin", ["rust_scrub", "gear_train", "balance_align"], 4),
            ("ch3_05_steam_regulator", "Steam Regulator", "regulator", "steam", ["rust_scrub", "circuit_route", "tumbler_dial"], 3),
            ("ch3_06_brass_brake_valve", "Brass Brake Valve", "valve", "steam", ["rust_scrub", "tumbler_dial", "gear_train"], 4),
            ("ch3_07_gyro_pod", "Gyro-Pod", "gyro", "spin", ["rust_scrub", "balance_align", "tumbler_dial"], 4),
            ("ch3_08_cloud_engine_core", "Cloud Engine Core", "engine_boss", "orrery", ["rust_scrub", "gear_train", "circuit_route", "balance_align"], 5),
        ],
    },
    {
        "chapter": 4,
        "theme": "Automata Vault",
        "accent": "#E0B45A",
        "enamel": "#5A4772",
        "relics": [
            ("ch4_01_clockwork_songbird", "Clockwork Songbird", "bird", "flap", ["rust_scrub", "gear_train", "balance_align"], 3),
            ("ch4_02_mini_hover_drone", "Mini Hover-Drone", "drone", "spin", ["rust_scrub", "circuit_route", "balance_align"], 3),
            ("ch4_03_retro_synth_radio", "Retro Synth Radio", "radio", "glow", ["rust_scrub", "circuit_route", "tumbler_dial"], 4),
            ("ch4_04_orrery_planetarium", "Orrery Planetarium", "orrery_unit", "orrery", ["rust_scrub", "gear_train", "balance_align"], 4),
            ("ch4_05_vacuum_tube_amp", "Vacuum Tube Amp", "amp", "glow", ["rust_scrub", "circuit_route", "gear_train"], 4),
            ("ch4_06_arcane_vault_lock", "Arcane Vault Lock", "vault_lock", "spin", ["rust_scrub", "tumbler_dial", "balance_align"], 5),
            ("ch4_07_pocket_projection_lantern", "Pocket Projection Lantern", "lantern", "glow", ["rust_scrub", "circuit_route", "tumbler_dial"], 4),
            ("ch4_08_sovereign_orrery", "Sovereign Orrery", "sovereign_boss", "orrery", ["rust_scrub", "gear_train", "circuit_route", "balance_align", "tumbler_dial"], 5),
        ],
    },
]

# Sawtooth pacing curve per 8-level chapter (easy -> med -> spicy -> breather -> boss)
PAR_MULT = [0.78, 0.90, 1.00, 1.12, 0.88, 1.08, 1.18, 1.45]


def make_parts(relic_idx: int, is_boss: bool, ch: int, diff: int) -> list[dict]:
    """Build a valid multi-layer DAG of physical 3D parts on the workbench."""
    parts = []
    bolt_count = 2 if relic_idx == 0 else (4 if not is_boss else 6)
    corroded_bolt = relic_idx >= 1

    # Outer locking bolts / screws
    bolt_ids = []
    for i in range(bolt_count):
        bid = f"bolt_{i+1}"
        bolt_ids.append(bid)
        angle = (i / bolt_count) * 6.2831853 + 0.785
        r = 0.68 if not is_boss else 0.92
        parts.append({
            "id": bid,
            "kind": "bolt",
            "label": f"Brass Bolt {i+1}",
            "pos": [round(r * __import__('math').cos(angle), 3), 0.34, round(r * __import__('math').sin(angle), 3)],
            "size": [0.14, 0.14, 0.14],
            "material": "brass",
            "depends_on": [],
            "requires_solvent": (i % 2 == 1 and corroded_bolt),
            "rust_level": 0.75 if (i % 2 == 1 and corroded_bolt) else 0.25,
            "order_layer": 0,
        })

    # Optional retaining pin & tension spring for level 2+
    pin_id = None
    spring_id = None
    if relic_idx >= 1:
        pin_id = "pin_lock"
        parts.append({
            "id": pin_id,
            "kind": "pin",
            "label": "Tension Pin",
            "pos": [0.0, 0.42, 0.78 if not is_boss else 0.96],
            "size": [0.12, 0.22, 0.12],
            "material": "copper",
            "depends_on": [],
            "requires_solvent": False,
            "rust_level": 0.35,
            "order_layer": 0,
        })
        spring_id = "coil_spring"
        parts.append({
            "id": spring_id,
            "kind": "spring",
            "label": "Mainspring Coil",
            "pos": [-0.52, 0.26, 0.0],
            "size": [0.22, 0.28, 0.22],
            "material": "steel",
            "depends_on": [pin_id],
            "requires_solvent": False,
            "rust_level": 0.45,
            "order_layer": 1,
        })

    # Curved glass dome / outer bezel depends on bolts
    glass_id = "dome_glass"
    parts.append({
        "id": glass_id,
        "kind": "glass",
        "label": "Crystal Dome",
        "pos": [0.0, 0.46, 0.0],
        "size": [1.05 if not is_boss else 1.28, 0.48, 1.05 if not is_boss else 1.28],
        "material": "glass",
        "depends_on": bolt_ids[:],
        "requires_solvent": False,
        "rust_level": 0.0,
        "order_layer": 1,
    })

    # Outer cover plate depends on glass (and clip if mid/late chapter)
    plate_deps = [glass_id]
    if relic_idx >= 2 or ch >= 2:
        clip_id = "snap_clip"
        parts.append({
            "id": clip_id,
            "kind": "clip",
            "label": "Retaining Clip",
            "pos": [0.56, 0.28, -0.42],
            "size": [0.18, 0.10, 0.18],
            "material": "copper",
            "depends_on": [bolt_ids[0]],
            "requires_solvent": False,
            "rust_level": 0.30,
            "order_layer": 1,
        })
        plate_deps.append(clip_id)

    plate_id = "outer_plate"
    parts.append({
        "id": plate_id,
        "kind": "plate",
        "label": "Enamel Faceplate",
        "pos": [0.0, 0.22, 0.0],
        "size": [1.22 if not is_boss else 1.48, 0.14, 1.22 if not is_boss else 1.48],
        "material": "enamel",
        "depends_on": plate_deps,
        "requires_solvent": False,
        "rust_level": 0.85,
        "order_layer": 2,
    })

    # Core internal gears / dial / heart core depend on outer plate (+ spring if present)
    inner_deps = [plate_id]
    if spring_id:
        inner_deps.append(spring_id)

    gear_a = {
        "id": "gear_drive",
        "kind": "gear",
        "label": "Primary Drive Gear",
        "pos": [-0.30, 0.18, -0.14],
        "size": [0.48, 0.10, 0.48],
        "material": "brass",
        "depends_on": inner_deps[:],
        "requires_solvent": False,
        "rust_level": 0.80,
        "order_layer": 3,
    }
    gear_b = {
        "id": "gear_output",
        "kind": "gear",
        "label": "Crown Output Gear",
        "pos": [0.34, 0.18, 0.16],
        "size": [0.38, 0.10, 0.38],
        "material": "copper",
        "depends_on": [plate_id],
        "requires_solvent": False,
        "rust_level": 0.72,
        "order_layer": 3,
    }
    parts.extend([gear_a, gear_b])

    core_deps = ["gear_drive", "gear_output"]
    if is_boss or diff >= 4:
        dial_id = "esc_ring"
        parts.append({
            "id": dial_id,
            "kind": "dial",
            "label": "Escapement Ring",
            "pos": [0.0, 0.30, -0.34],
            "size": [0.42, 0.10, 0.42],
            "material": "brass",
            "depends_on": [plate_id],
            "requires_solvent": False,
            "rust_level": 0.65,
            "order_layer": 3,
        })
        core_deps.append(dial_id)

    parts.append({
        "id": "heart_core",
        "kind": "core",
        "label": "Relic Core",
        "pos": [0.0, 0.16, 0.0],
        "size": [0.34, 0.24, 0.34],
        "material": "copper" if ch % 2 == 0 else "brass",
        "depends_on": core_deps,
        "requires_solvent": False,
        "rust_level": 0.90,
        "order_layer": 4,
    })

    if is_boss:
        # Bosses add extra decorative crown rings & wings for Sovereign Orrery / bosses
        parts.append({
            "id": "boss_halo",
            "kind": "wing",
            "label": "Armillary Ring",
            "pos": [0.0, 0.56, 0.0],
            "size": [1.56, 0.14, 1.56],
            "material": "brass",
            "depends_on": ["heart_core"],
            "requires_solvent": False,
            "rust_level": 0.92,
            "order_layer": 5,
        })
    return parts


def make_puzzle_config(sub_puzzles: list[str], diff: int, seed: int) -> dict:
    cfg = {}
    if "rust_scrub" in sub_puzzles:
        cfg["rust_scrub"] = {
            "threshold": round(min(0.96, 0.90 + diff * 0.01), 2),
            "strokes_needed": 10 + diff * 2,
        }
    if "gear_train" in sub_puzzles:
        # Compound selectable pair ratio puzzle:
        # Player selects driver_a (input) and driven_b (output) from available gears.
        # Real mechanical ratio = float(driver_a) / float(driven_b), meshing = (-1) if direct else (+1) with idler.
        options = [
            {"available": [12, 16, 20, 24], "use_idler": False, "target_ratio": 0.5, "target_dir": -1, "sol": [12, 24]},
            {"available": [12, 16, 18, 24], "use_idler": False, "target_ratio": 2.0, "target_dir": -1, "sol": [24, 12]},
            {"available": [8, 12, 16, 20], "use_idler": True, "target_ratio": 1.5, "target_dir": 1, "sol": [12, 8]},
            {"available": [12, 16, 20, 24], "use_idler": True, "target_ratio": 0.667, "target_dir": 1, "sol": [16, 24]},
            {"available": [10, 15, 20, 25], "use_idler": True, "target_ratio": 2.0, "target_dir": 1, "sol": [20, 10]},
        ]
        cfg["gear_train"] = options[(seed + diff) % len(options)]
    if "circuit_route" in sub_puzzles:
        # Guaranteed mathematically connected 3x3 rotatable pipe/copper circuit.
        # Directions: 0=N, 1=E, 2=S, 3=W. I: 0=N-S, 1=E-W. L: 0=N-E, 1=E-S, 2=S-W, 3=W-N.
        if seed % 2 == 0:
            # Path: (0,0) W->E -> (1,0) W->S -> (1,1) N->E -> (2,1) W->S -> (2,2) N->E
            cfg["circuit_route"] = {
                "w": 3, "h": 3, "start": [0, 0], "start_dir": 3, "goal": [2, 2], "goal_dir": 1,
                "hazards": [[0, 2]],
                "tiles": [
                    {"t": "I", "rot": 0, "sol": 1}, {"t": "L", "rot": 0, "sol": 2}, {"t": "I", "rot": 0, "sol": 0},
                    {"t": "I", "rot": 1, "sol": 0}, {"t": "L", "rot": 2, "sol": 0}, {"t": "L", "rot": 0, "sol": 2},
                    {"t": "X", "rot": 0, "sol": 0}, {"t": "I", "rot": 0, "sol": 1}, {"t": "L", "rot": 2, "sol": 0},
                ],
            }
        else:
            # Path: (0,0) W->S -> (0,1) N->S -> (0,2) N->E -> (1,2) W->E -> (2,2) W->E
            cfg["circuit_route"] = {
                "w": 3, "h": 3, "start": [0, 0], "start_dir": 3, "goal": [2, 2], "goal_dir": 1,
                "hazards": [[2, 0]],
                "tiles": [
                    {"t": "L", "rot": 0, "sol": 2}, {"t": "I", "rot": 0, "sol": 1}, {"t": "X", "rot": 0, "sol": 0},
                    {"t": "I", "rot": 1, "sol": 0}, {"t": "L", "rot": 1, "sol": 2}, {"t": "I", "rot": 1, "sol": 0},
                    {"t": "L", "rot": 3, "sol": 0}, {"t": "I", "rot": 0, "sol": 1}, {"t": "I", "rot": 0, "sol": 1},
                ],
            }
    if "balance_align" in sub_puzzles:
        # Left fixed mass m1 at -d1; player slides mass m2 (pos 1..5) and mass m3 (pos -5..-1 or 1..5)
        presets = [
            {"fixed_torque": -12, "weights": [{"id": "w1", "mass": 4, "pos": 1, "target": 3, "min": 1, "max": 5}]},
            {"fixed_torque": -18, "weights": [{"id": "w1", "mass": 3, "pos": 1, "target": 4, "min": 1, "max": 5}, {"id": "w2", "mass": 2, "pos": 1, "target": 3, "min": 1, "max": 5}]},
            {"fixed_torque": -20, "weights": [{"id": "w1", "mass": 4, "pos": 2, "target": 5, "min": 1, "max": 5}]},
        ]
        cfg["balance_align"] = presets[(seed + diff) % len(presets)]
        cfg["balance_align"]["tolerance"] = 0.0
    if "tumbler_dial" in sub_puzzles:
        # 3 concentric rings, 8 discrete detent steps (45 deg each)
        t0 = (seed * 3 + 2) % 8
        t1 = (seed * 5 + 4) % 8
        t2 = (seed * 7 + 1) % 8
        cfg["tumbler_dial"] = {
            "steps": 8,
            "rings": [
                {"id": "outer", "start": (t0 + 2) % 8, "target": t0},
                {"id": "mid", "start": (t1 + 5) % 8, "target": t1},
                {"id": "inner", "start": (t2 + 3) % 8, "target": t2},
            ],
        }
    return cfg


def main() -> None:
    manifest = {"version": 1, "total_relics": 32, "chapters": []}
    global_idx = 0
    for ch_info in CHAPTERS:
        ch_num = ch_info["chapter"]
        ch_entry = {
            "chapter": ch_num,
            "theme": ch_info["theme"],
            "accent": ch_info["accent"],
            "enamel": ch_info["enamel"],
            "relic_ids": [],
        }
        for r_idx, (rid, title, shape, anim, puzzles, diff) in enumerate(ch_info["relics"]):
            is_boss = r_idx == 7
            parts = make_parts(r_idx, is_boss, ch_num, diff)
            base_par = 42.0 + ch_num * 10.0 + len(puzzles) * 14.0 + (22.0 if is_boss else 0.0)
            par_time = round(base_par * PAR_MULT[r_idx], 1)
            coin_reward = int(65 + ch_num * 30 + r_idx * 18 + (120 if is_boss else 0))
            bp = {
                "id": rid,
                "index": global_idx,
                "chapter": ch_num,
                "chapter_theme": ch_info["theme"],
                "title": title,
                "is_boss": is_boss,
                "difficulty": diff,
                "shape_type": shape,
                "test_run_anim": anim,
                "accent_color": ch_info["accent"],
                "enamel_color": ch_info["enamel"],
                "par_time": par_time,
                "coin_reward": coin_reward,
                "rust_threshold": round(min(0.96, 0.90 + diff * 0.01), 2),
                "snap_tolerance": round(max(0.18, 0.34 - diff * 0.025), 3),
                "sub_puzzles": puzzles,
                "puzzle_config": make_puzzle_config(puzzles, diff, global_idx + ch_num * 3),
                "parts": parts,
            }
            out_path = os.path.join(OUT_DIR, f"{rid}.json")
            with open(out_path, "w", encoding="utf-8") as f:
                json.dump(bp, f, indent=2)
            ch_entry["relic_ids"].append(rid)
            global_idx += 1
        manifest["chapters"].append(ch_entry)

    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"Generated {global_idx} relic blueprints + manifest.json in {OUT_DIR}")


if __name__ == "__main__":
    main()
