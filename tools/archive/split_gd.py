"""큰 GDScript 를 나눈다: 고른 함수를 새 파일의 static 함수로 옮기고, 원래 자리에는 한 줄 연결 함수를 남긴다(호출하는 쪽은 안 바뀜).
2026-12-13 1차 분리에 쓴 일회용 도구. 사용: split(원본, 새파일, class_name, 설명, [함수...], host="host"|"GameState")"""
import re, pathlib

NODE_API = {"add_child", "remove_child", "move_child", "get_tree", "create_tween", "queue_redraw", "get_viewport_rect", "get_viewport",
            "size", "position", "visible", "hide", "show", "modulate", "get_node", "call_deferred", "set_process", "get_theme_font",
            "get_global_rect", "get_global_mouse_position", "get_local_mouse_position", "add_theme_stylebox_override",
            "draw_texture", "draw_texture_rect", "draw_texture_rect_region", "draw_rect", "draw_line", "draw_circle", "draw_string",
            "draw_style_box", "draw_polygon", "draw_string_outline", "draw_multiline_string", "draw_dashed_line", "get_theme_default_font", "draw_colored_polygon", "draw_polyline", "draw_arc", "draw_set_transform", "get_children", "queue_free", "mouse_filter"}
TOKEN = re.compile(r'("""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*)|([&$%^@]?)([A-Za-z_가-힣][\w가-힣]*)')


def members(text):
    m = set()
    for pat in (r'^(?:static\s+)?func\s+(\w+)', r'^(?:@\w+(?:\([^)]*\))?\s+)*var\s+(\w+)', r'^const\s+(\w+)', r'^signal\s+(\w+)', r'^enum\s+(\w+)', r'^class\s+(\w+)'):
        m |= set(re.findall(pat, text, re.M))
    return m


def block(lines, name):
    i = next(k for k, l in enumerate(lines) if re.match(r'^(?:static\s+)?func\s+' + name + r'\s*\(', l))
    s = i
    while s > 0 and lines[s - 1].startswith("##"):
        s -= 1
    e = i + 1
    while e < len(lines) and (lines[e] == "" or lines[e][0] in "\t " or lines[e].startswith(")")):
        e += 1
    while lines[e - 1] == "":
        e -= 1
    return s, i, e


def locals_of(src):
    names = set(re.findall(r'\b(?:var|for)\s+(\w+)', src))
    for params in re.findall(r'\bfunc\s*\w*\s*\(([^)]*)\)', src):
        names |= {p.strip().split(":")[0].split("=")[0].strip() for p in params.split(",") if p.strip()}
    return names


def rewrite(src, mem, host):
    shadow = locals_of(src)

    def rep(mo):
        if mo.group(1) is not None:
            return mo.group(1)
        sig, name = mo.group(2), mo.group(3)
        before = src[:mo.start()]
        if name == "self" and not sig:
            return host
        if sig or (before.endswith(".") and not before.endswith("..")):
            return mo.group(0)
        if name in shadow or (name not in mem and name not in NODE_API):
            return mo.group(0)
        return host + "." + name

    out = TOKEN.sub(rep, src)
    if host == "host":  # host 의 형을 모르므로 := 추론이 안 되는 줄은 = 로
        out = "\n".join(re.sub(r'\bvar (\w+) := ', r'var \1 = ', l) if "host." in l else l for l in out.split("\n"))
    return out


def split(src_path, new_path, cls, doc, names, host="host"):
    raw = pathlib.Path(src_path).read_bytes().decode("utf-8")
    crlf = "\r\n" in raw
    text = raw.replace("\r\n", "\n")
    lines = text.split("\n")
    mem = members(text)
    moved = []
    for name in names:
        s, i, e = block(lines, name)
        head_end = i
        while not lines[head_end].split("#")[0].rstrip().endswith(":"):
            head_end += 1
        head = "\n".join(lines[i:head_end + 1])
        is_static = head.startswith('static ')
        mo = re.match(r'(?:static\s+)?func\s+\w+\s*\(([\s\S]*)\)\s*(->\s*[\w\[\]\.]+)?\s*:', head)
        params, ret = mo.group(1), (mo.group(2) or "").strip()
        body = "\n".join(lines[head_end + 1:e])
        args = [p.strip().split(":")[0].split("=")[0].strip() for p in params.split(",") if p.strip()]
        is_await = re.search(r'\bawait\b', body) is not None
        hp = "" if host != "host" or is_static else "host" + (", " if params.strip() else "")
        whole = rewrite(head + "\n" + body, mem, host) if False else None
        new_body = rewrite("func _x(" + params + "):\n" + body, mem, host).split("\n", 1)[1]
        new_head = "static func %s(%s%s)%s:" % (name, hp, params, " " + ret if ret else "")
        doc_lines = lines[s:i]
        moved.append("\n".join(doc_lines + [new_head, new_body]))
        call = "%s.%s(%s)" % (cls, name, ", ".join((["self"] if host == "host" and not is_static else []) + args))
        if is_await:
            call = "await " + call
        returns = ret not in ("", "-> void") or (not ret and re.search(r'^\t+return [^\n]+', body, re.M) is not None)
        lines[s:e] = doc_lines + [head, "\t" + ("return " if returns else "") + call]
    out = "\n".join(lines)
    new = "class_name %s\nextends RefCounted\n## %s\n\n\n" % (cls, doc) + "\n\n\n".join(moved) + "\n"
    if crlf:
        out = out.replace("\n", "\r\n")
        new = new.replace("\n", "\r\n")
    pathlib.Path(src_path).write_bytes(out.encode("utf-8"))
    pathlib.Path(new_path).parent.mkdir(parents=True, exist_ok=True)
    pathlib.Path(new_path).write_bytes(new.encode("utf-8"))
    print(new_path, "함수", len(names), "· 줄", len(new.split("\n")))
