extends RefCounted
# Minimal Blockbench (.bbmodel) loader: cuboids, groups, embedded PNG textures.
# Units: 16 Blockbench units = 1 meter. Model front is -Z (Blockbench "north").

static func v3(a):
    return Vector3(float(a[0]), float(a[1]), float(a[2]))

static func rot(a):
    return Basis.from_euler(Vector3(deg_to_rad(float(a[0])), deg_to_rad(float(a[1])), deg_to_rad(float(a[2]))))

static func load_model(path, skip = [], center = false):
    var f = FileAccess.open(path, FileAccess.READ)
    if f == null:
        return null
    var data = JSON.parse_string(f.get_as_text())
    if typeof(data) != TYPE_DICTIONARY:
        return null
    var rw = 16.0
    var rh = 16.0
    if data.has("resolution"):
        rw = float(data["resolution"].get("width", 16))
        rh = float(data["resolution"].get("height", 16))
    var mats = []
    for t in data.get("textures", []):
        var m = StandardMaterial3D.new()
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
        m.roughness = 0.9
        m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
        var src = str(t.get("source", ""))
        var comma = src.find(",")
        if src.begins_with("data:") and comma > 0:
            var img = Image.new()
            if img.load_png_from_buffer(Marshalls.base64_to_raw(src.substr(comma + 1))) == OK:
                m.albedo_texture = ImageTexture.create_from_image(img)
        mats.append(m)
    if mats.is_empty():
        var gm = StandardMaterial3D.new()
        gm.cull_mode = BaseMaterial3D.CULL_DISABLED
        gm.albedo_color = Color(0.6, 0.6, 0.6)
        mats.append(gm)
    var els = {}
    for e in data.get("elements", []):
        els[str(e.get("uuid", e.get("name", "")))] = e
    var surf = {}
    var outl = data.get("outliner", [])
    if outl.is_empty():
        for k in els:
            _el(els[k], Transform3D.IDENTITY, surf, rw, rh)
    else:
        _walk(outl, Transform3D.IDENTITY, els, surf, rw, rh, skip)
    var mesh = ArrayMesh.new()
    for ti in surf:
        var s = surf[ti]
        var arr = []
        arr.resize(Mesh.ARRAY_MAX)
        arr[Mesh.ARRAY_VERTEX] = s["v"]
        arr[Mesh.ARRAY_NORMAL] = s["n"]
        arr[Mesh.ARRAY_TEX_UV] = s["uv"]
        arr[Mesh.ARRAY_INDEX] = s["i"]
        mesh.add_surface_from_primitive_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
        mesh.surface_set_material(mesh.get_surface_count() - 1, mats[clampi(ti, 0, mats.size() - 1)])
    var mi = MeshInstance3D.new()
    mi.mesh = mesh
    if center and mesh.get_surface_count() > 0:
        var bb = mesh.get_aabb()
        mi.position = Vector3(-bb.get_center().x, -bb.position.y, -bb.get_center().z)
    var root = Node3D.new()
    root.add_child(mi)
    return root

static func _walk(items, xf, els, surf, rw, rh, skip):
    for it in items:
        if typeof(it) == TYPE_STRING:
            if els.has(it):
                _el(els[it], xf, surf, rw, rh)
        elif typeof(it) == TYPE_DICTIONARY:
            if skip.has(str(it.get("name", ""))):
                continue
            var o = v3(it.get("origin", [0, 0, 0])) / 16.0
            var gx = xf * Transform3D(Basis.IDENTITY, o) * Transform3D(rot(it.get("rotation", [0, 0, 0])), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -o)
            _walk(it.get("children", []), gx, els, surf, rw, rh, skip)

static func _el(e, xf, surf, rw, rh):
    if e.get("visibility", true) == false:
        return
    var fr = v3(e.get("from", [0, 0, 0])) / 16.0
    var to = v3(e.get("to", [1, 1, 1])) / 16.0
    var o = v3(e.get("origin", [0, 0, 0])) / 16.0
    var t = xf * Transform3D(Basis.IDENTITY, o) * Transform3D(rot(e.get("rotation", [0, 0, 0])), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -o)
    var faces = e.get("faces", {})
    var size = (to - fr) * 16.0
    var uo = e.get("uv_offset", null)
    for fname in ["north", "east", "south", "west", "up", "down"]:
        if not faces.has(fname):
            continue
        var f = faces[fname]
        if typeof(f) != TYPE_DICTIONARY or f.get("texture", null) == null:
            continue
        var ti = int(f["texture"])
        var uv = f.get("uv", null)
        if uv == null:
            if uo == null:
                continue
            var ux = float(uo[0])
            var uy = float(uo[1])
            var w = size.x
            var h = size.y
            var d = size.z
            match fname:
                "east":
                    uv = [ux, uy + d, ux + d, uy + d + h]
                "north":
                    uv = [ux + d, uy + d, ux + d + w, uy + d + h]
                "west":
                    uv = [ux + d + w, uy + d, ux + 2 * d + w, uy + d + h]
                "south":
                    uv = [ux + 2 * d + w, uy + d, ux + 2 * d + 2 * w, uy + d + h]
                "up":
                    uv = [ux + d, uy, ux + d + w, uy + d]
                _:
                    uv = [ux + d + w, uy, ux + d + 2 * w, uy + d]
        var ps
        var nrm
        match fname:
            "north":
                ps = [Vector3(to.x, to.y, fr.z), Vector3(fr.x, to.y, fr.z), Vector3(fr.x, fr.y, fr.z), Vector3(to.x, fr.y, fr.z)]
                nrm = Vector3(0, 0, -1)
            "south":
                ps = [Vector3(fr.x, to.y, to.z), Vector3(to.x, to.y, to.z), Vector3(to.x, fr.y, to.z), Vector3(fr.x, fr.y, to.z)]
                nrm = Vector3(0, 0, 1)
            "east":
                ps = [Vector3(to.x, to.y, to.z), Vector3(to.x, to.y, fr.z), Vector3(to.x, fr.y, fr.z), Vector3(to.x, fr.y, to.z)]
                nrm = Vector3(1, 0, 0)
            "west":
                ps = [Vector3(fr.x, to.y, fr.z), Vector3(fr.x, to.y, to.z), Vector3(fr.x, fr.y, to.z), Vector3(fr.x, fr.y, fr.z)]
                nrm = Vector3(-1, 0, 0)
            "up":
                ps = [Vector3(fr.x, to.y, fr.z), Vector3(to.x, to.y, fr.z), Vector3(to.x, to.y, to.z), Vector3(fr.x, to.y, to.z)]
                nrm = Vector3(0, 1, 0)
            _:
                ps = [Vector3(fr.x, fr.y, to.z), Vector3(to.x, fr.y, to.z), Vector3(to.x, fr.y, fr.z), Vector3(fr.x, fr.y, fr.z)]
                nrm = Vector3(0, -1, 0)
        var u1 = float(uv[0]) / rw
        var v1 = float(uv[1]) / rh
        var u2 = float(uv[2]) / rw
        var v2 = float(uv[3]) / rh
        var uvs = [Vector2(u1, v1), Vector2(u2, v1), Vector2(u2, v2), Vector2(u1, v2)]
        var steps = posmod(int(f.get("rotation", 0)) / 90, 4)
        for i in range(steps):
            uvs.push_front(uvs.pop_back())
        if not surf.has(ti):
            surf[ti] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "i": PackedInt32Array()}
        var s = surf[ti]
        var base = s["v"].size()
        var wn = (t.basis * nrm).normalized()
        for i in range(4):
            s["v"].append(t * ps[i])
            s["n"].append(wn)
            s["uv"].append(uvs[i])
        s["i"].append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
