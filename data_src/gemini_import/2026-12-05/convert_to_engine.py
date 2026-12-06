#!/usr/bin/env python3
"""
Convert ALL_QUESTS_SCENARIOS_MASTER.jsonl into game engine files:
- data_src/story/edits/master_story_edits.json
- data_src/scenarios/master_scenarios.json
- data_src/scenarios/individual/<scenario_id>.json
- edges/auto_new_node_edges.jsonl
"""
import argparse, json, os, zipfile, xml.etree.ElementTree as ET
import numpy as np

def read_sheet_xy(xlsx_path, sheet_name="regions_nodes"):
    coords = {}
    if not xlsx_path or not os.path.exists(xlsx_path):
        return coords
    ns = {"m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
    with zipfile.ZipFile(xlsx_path, "r") as z:
        wb_xml = ET.fromstring(z.read("xl/workbook.xml"))
        s_map = {s.attrib["name"]: idx for idx, s in enumerate(wb_xml.findall(".//m:sheet", ns), 1)}
        if sheet_name not in s_map:
            return coords
        ws_xml = ET.fromstring(z.read(f"xl/worksheets/sheet{s_map[sheet_name]}.xml"))
        rows = ws_xml.findall(".//m:sheetData/m:row", ns)
        parsed = []
        for r in rows:
            col_map = {}
            for c in r.findall("m:c", ns):
                ref = c.attrib.get("r", "")
                col_letters = "".join(ch for ch in ref if ch.isalpha())
                col_idx = 0
                for ch in col_letters:
                    col_idx = col_idx * 26 + (ord(ch) - ord("A") + 1)
                v_el = c.find("m:v", ns)
                is_el = c.find("m:is/m:t", ns)
                val = is_el.text if is_el is not None else (v_el.text if v_el is not None else "")
                col_map[col_idx] = val or ""
            if col_map:
                parsed.append([col_map.get(i, "") for i in range(1, max(col_map.keys()) + 1)])
        headers = parsed[0]
        for row in parsed[1:]:
            d = dict(zip(headers, row + [""] * (len(headers) - len(row))))
            nid = str(d.get("id", "")).strip()
            if nid:
                coords[nid] = {
                    "x": float(d.get("x", 0) or 0),
                    "y": float(d.get("y", 0) or 0),
                    "region": str(d.get("region", "")).strip(),
                    "type": str(d.get("type", "")).strip(),
                }
    return coords

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--master", default="ALL_QUESTS_SCENARIOS_MASTER.jsonl")
    ap.add_argument("--dataset", default="데이터셋_전체.xlsx")
    ap.add_argument("--out", default="engine_export")
    args = ap.parse_args()

    with open(args.master, "r", encoding="utf-8") as f:
        recs = [json.loads(l) for l in f if l.strip()]

    coords = read_sheet_xy(args.dataset, "regions_nodes")
    new_nodes_map = {}
    for r in recs:
        if r.get("record_type") == "new_node":
            new_nodes_map[r["node_id"]] = r
            pos = r.get("pos", [0, 0])
            coords[r["node_id"]] = {
                "x": float(pos[0] if len(pos) > 0 else 0),
                "y": float(pos[1] if len(pos) > 1 else 0),
                "region": str(r.get("region", "")).strip(),
                "type": str(r.get("type", "")).strip(),
            }

    auto_edges = []
    all_ids = list(coords.keys())
    for nid, nn in new_nodes_map.items():
        nx, ny, reg = coords[nid]["x"], coords[nid]["y"], coords[nid]["region"]
        dists = []
        for oid in all_ids:
            if oid == nid:
                continue
            ox, oy, oreg = coords[oid]["x"], coords[oid]["y"], coords[oid]["region"]
            dists.append((0 if (reg and oreg == reg) else 1, float(np.hypot(nx - ox, ny - oy)), oid))
        dists.sort(key=lambda t: (t[0], t[1]))
        for _, dist, oid in dists[:3]:
            is_sea = nn.get("type") in ["island", "wreck"] or coords[oid]["type"] in ["island", "wreck"]
            mode = "boat" if is_sea else "walk"
            cost = max(1, int(round(dist / (180.0 if mode == "walk" else 260.0))))
            auto_edges.append({
                "record_type": "auto_edge", "from": nid, "to": oid,
                "bidirectional": True, "mode": mode, "cost": cost,
                "region": reg, "auto_generated": True
            })

    os.makedirs(os.path.join(args.out, "edges"), exist_ok=True)
    os.makedirs(os.path.join(args.out, "data_src/story/edits"), exist_ok=True)
    os.makedirs(os.path.join(args.out, "data_src/scenarios/individual"), exist_ok=True)

    with open(os.path.join(args.out, "edges/auto_new_node_edges.jsonl"), "w", encoding="utf-8") as f:
        for e in auto_edges:
            f.write(json.dumps(e, ensure_ascii=False) + "\n")

    edits = [r for r in recs if r.get("record_type") != "scenario"]
    scenarios = [r for r in recs if r.get("record_type") == "scenario"]

    with open(os.path.join(args.out, "data_src/story/edits/master_story_edits.json"), "w", encoding="utf-8") as f:
        json.dump({"items": edits, "count": len(edits)}, f, ensure_ascii=False, indent=2)
    with open(os.path.join(args.out, "data_src/scenarios/master_scenarios.json"), "w", encoding="utf-8") as f:
        json.dump({"items": scenarios, "count": len(scenarios)}, f, ensure_ascii=False, indent=2)
    for sc in scenarios:
        with open(os.path.join(args.out, f"data_src/scenarios/individual/{sc.get('scenario_id', 'sc')}.json"), "w", encoding="utf-8") as f:
            json.dump(sc, f, ensure_ascii=False, indent=2)

if __name__ == "__main__":
    main()
