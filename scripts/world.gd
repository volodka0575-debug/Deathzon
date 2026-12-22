extends Node3D
const Sfx = preload("res://scripts/sfx.gd")
const Zombie = preload("res://scripts/zombie.gd")
const Tex = preload("res://scripts/tex.gd")
const Models = preload("res://scripts/models.gd")
const GX = 100
const GZ = 60
const C = 2.0
const S = 14.0
const DIRS = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const RND_NAMES = ["Магазин", "Кафе", "Жилой дом", "Офис", "Автосервис", "Банк", "Гостиница", "Пекарня", "Прачечная", "Аптека", "Школа", "Склад"]
const COLS = [Color(0.75, 0.62, 0.5), Color(0.62, 0.66, 0.7), Color(0.82, 0.72, 0.58), Color(0.68, 0.5, 0.5), Color(0.55, 0.68, 0.6), Color(0.78, 0.78, 0.72)]
var g
var blk = PackedByteArray()
var reserved = PackedByteArray()
var zs = []
var items = []
var gens = []
var pois = []
var mrects = []
var lamps = []
var bulbs = []
var chunks = {}
var deco = {}
var mats = {}
var meshes = {}
var rng = RandomNumberGenerator.new()
var start = Vector3.ZERO
var hosp_pos = Vector3.ZERO
var sheriff_pos = Vector3.ZERO
var radio_pos = Vector3.ZERO
var cabin_pos = Vector3.ZERO
var gas_pos = Vector3.ZERO
var heli_pos = Vector3.ZERO
var hosp_rect = Rect2()
var pf = PackedInt32Array()
var pf_t = 0.0
var near_d = 99.0
var clean_t = 0.0
var blade = null

# ---------- basics ----------
func cw(x, z):
    return Vector3((x + 0.5) * C, 0.0, (z + 0.5) * C)

func cx(v):
    return clampi(int(floor(v / C)), 0, GX - 1)

func cz(v):
    return clampi(int(floor(v / C)), 0, GZ - 1)

func is_blk(x, z):
    if x < 0 or z < 0 or x >= GX or z >= GZ:
        return true
    return blk[z * GX + x] == 1

func blocked(p):
    return is_blk(int(floor(p.x / C)), int(floor(p.z / C)))

func clear(a, b):
    var d = b - a
    d.y = 0.0
    var l = d.length()
    if l < 0.01:
        return true
    d /= l
    var s = 1.0
    while s < l:
        if blocked(a + d * s):
            return false
        s += 1.0
    return true

# ---------- meshes / materials ----------
func mat(c, glow = false, tx = "", ts = 1.0):
    return Tex.mat(c, tx, ts, glow)

func bm(size):
    var k = "b" + str(size)
    if not meshes.has(k):
        var b = BoxMesh.new()
        b.size = size
        meshes[k] = b
    return meshes[k]

func cylm(rt, rb, h):
    var k = "c" + str(rt) + str(rb) + str(h)
    if not meshes.has(k):
        var c = CylinderMesh.new()
        c.top_radius = rt
        c.bottom_radius = rb
        c.height = h
        c.radial_segments = 10
        c.rings = 1
        meshes[k] = c
    return meshes[k]

func capm(r, h):
    var k = "p" + str(r) + str(h)
    if not meshes.has(k):
        var c = CapsuleMesh.new()
        c.radius = r
        c.height = maxf(h, r * 2.0 + 0.01)
        c.radial_segments = 10
        c.rings = 4
        meshes[k] = c
    return meshes[k]

func sphm(r):
    var k = "s" + str(r)
    if not meshes.has(k):
        var s = SphereMesh.new()
        s.radius = r
        s.height = r * 2.0
        s.radial_segments = 10
        s.rings = 5
        meshes[k] = s
    return meshes[k]

func part(par, mesh, pos, col, glow = false, rot = Vector3.ZERO, tx = "", ts = 1.0):
    var m = MeshInstance3D.new()
    m.mesh = mesh
    m.material_override = mat(col, glow, tx, ts)
    m.position = pos
    m.rotation_degrees = rot
    m.visibility_range_end = 70.0
    par.add_child(m)
    return m

func box(par, pos, size, col, glow = false, yaw = 0.0, tx = "", ts = 1.0):
    return part(par, bm(size), pos, col, glow, Vector3(0, yaw, 0), tx, ts)

# ---------- instanced decor ----------
func dec(grp, p, yaw, col, roll = 0.0, scl = 1.0):
    var k = grp + "|" + str(clampi(int(p.x / (10.0 * C)), 0, 9)) + "|" + str(clampi(int(p.z / (10.0 * C)), 0, 5))
    if not deco.has(k):
        deco[k] = {"xf": [], "col": []}
    var b = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3(0, 0, 1), deg_to_rad(roll))
    b = b.scaled(Vector3(scl, scl, scl))
    deco[k]["xf"].append(Transform3D(b, p))
    deco[k]["col"].append(col)

func tuft_mesh():
    if meshes.has("tuft"):
        return meshes["tuft"]
    var vs = PackedVector3Array()
    var ns = PackedVector3Array()
    var uvs = PackedVector2Array()
    var idx = PackedInt32Array()
    var hw = 0.45
    var hh = 0.7
    for q in range(2):
        var base = vs.size()
        for c in range(4):
            var sx = [-hw, hw, hw, -hw][c]
            var sy = [0.0, 0.0, hh, hh][c]
            if q == 0:
                vs.append(Vector3(sx, sy, 0))
            else:
                vs.append(Vector3(0, sy, sx))
            ns.append(Vector3(0, 1, 0))
            uvs.append(Vector2([0.0, 1.0, 1.0, 0.0][c], [1.0, 1.0, 0.0, 0.0][c]))
        idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
    var arr = []
    arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX] = vs
    arr[Mesh.ARRAY_NORMAL] = ns
    arr[Mesh.ARRAY_TEX_UV] = uvs
    arr[Mesh.ARRAY_INDEX] = idx
    var m = ArrayMesh.new()
    m.add_surface_from_primitive_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
    meshes["tuft"] = m
    return m

func dmesh(grp):
    match grp:
        "win", "winlit":
            if not meshes.has("quad"):
                var q = QuadMesh.new()
                q.size = Vector2(1.2, 1.4)
                meshes["quad"] = q
            return meshes["quad"]
        "plank":
            return bm(Vector3(1.5, 0.16, 0.08))
        "dash":
            return bm(Vector3(0.22, 0.03, 1.6))
        "dashx":
            return bm(Vector3(1.6, 0.03, 0.22))
        "tuft":
            return tuft_mesh()
        "stem":
            return bm(Vector3(0.03, 0.4, 0.03))
        "head":
            return Models.sph(0.07)
        "trunk":
            return Models.lathe(Models.P([0, 0, 0.3, 0, 0.24, 0.5, 0.17, 3.0, 0.1, 4.6, 0, 4.6]), 8)
        "pine":
            return Models.lathe(Models.P([0, 1.6, 1.7, 1.6, 0.5, 3.1, 1.35, 3.0, 0.35, 4.5, 1.0, 4.4, 0, 6.4]), 8)
        "oak":
            return Models.lathe(Models.P([0, 2.2, 1.0, 2.4, 1.8, 3.3, 2.0, 4.2, 1.5, 5.2, 0.6, 5.8, 0, 5.9]), 8)
        "bush":
            return Models.lathe(Models.P([0, 0, 0.55, 0.05, 0.75, 0.5, 0.4, 0.95, 0, 1.0]), 8)
    return bm(Vector3(1, 1, 1))

func flush_deco():
    var mt = {}
    for k in deco:
        var grp = k.split("|")[0]
        if not mt.has(grp):
            var m = StandardMaterial3D.new()
            m.vertex_color_use_as_albedo = true
            m.roughness = 0.6
            m.cull_mode = BaseMaterial3D.CULL_DISABLED
            match grp:
                "win":
                    m.albedo_texture = Tex.get_tex("window")
                "winlit":
                    m.albedo_texture = Tex.get_tex("window_lit")
                    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                "plank":
                    m.albedo_texture = Tex.get_tex("crate")
                "tuft":
                    m.albedo_texture = Tex.get_tex("tuft")
                    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
                    m.alpha_scissor_threshold = 0.5
                    m.roughness = 1.0
                "trunk":
                    m.albedo_texture = Tex.get_tex("bark")
                "pine":
                    m.albedo_texture = Tex.get_tex("pine")
                "oak", "bush":
                    m.albedo_texture = Tex.get_tex("leaves")
            mt[grp] = m
        var d = deco[k]
        var mm = MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = true
        mm.mesh = dmesh(grp)
        mm.instance_count = d["xf"].size()
        for i in range(d["xf"].size()):
            mm.set_instance_transform(i, d["xf"][i])
            mm.set_instance_color(i, d["col"][i])
        var mi = MultiMeshInstance3D.new()
        mi.multimesh = mm
        mi.material_override = mt[grp]
        add_child(mi)

# ---------- walls ----------
@warning_ignore("integer_division")
func wall(x, z, col = Color(0.6, 0.58, 0.55), tx = "concrete"):
    if is_blk(x, z):
        return
    blk[z * GX + x] = 1
    var k = str(mini(x / 10, 9)) + "," + str(mini(z / 10, 5)) + "," + tx
    if not chunks.has(k):
        chunks[k] = {"tx": tx, "cells": []}
    chunks[k]["cells"].append([Vector2i(x, z), col])

func build_walls():
    var mesh = bm(Vector3(C, 3.2, C))
    var wmats = {}
    for k in chunks:
        var tx = chunks[k]["tx"]
        if not wmats.has(tx):
            var wm = StandardMaterial3D.new()
            wm.vertex_color_use_as_albedo = true
            wm.roughness = 1.0
            wm.albedo_texture = Tex.get_tex(tx)
            wm.uv1_triplanar = true
            wm.uv1_scale = Vector3(0.5, 0.5, 0.5)
            wmats[tx] = wm
        var cells = chunks[k]["cells"]
        var mm = MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = true
        mm.mesh = mesh
        mm.instance_count = cells.size()
        for i in range(cells.size()):
            var c = cells[i][0]
            mm.set_instance_transform(i, Transform3D(Basis(), Vector3((c.x + 0.5) * C, 1.6, (c.y + 0.5) * C)))
            mm.set_instance_color(i, cells[i][1])
        var mi = MultiMeshInstance3D.new()
        mi.multimesh = mm
        mi.material_override = wmats[tx]
        add_child(mi)

# ---------- facade ----------
func sidep(x0, z0, side, t, out, y):
    match side:
        0:
            return Vector3(x0 * C + t, y, z0 * C - out)
        1:
            return Vector3(x0 * C + t, y, z0 * C + S + out)
        2:
            return Vector3(x0 * C - out, y, z0 * C + t)
    return Vector3(x0 * C + S + out, y, z0 * C + t)

func faceyaw(side):
    return [180.0, 0.0, -90.0, 90.0][side]

func sideyaw(side):
    return 0.0 if side < 2 else 90.0

func sideout(side):
    return [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]

func facade(x0, z0, door, col, fl, label, wtx, open_door):
    var cxm = (x0 + 3.5) * C
    var czm = (z0 + 3.5) * C
    var top = 3.5 + (fl - 1) * 3.2
    box(self, Vector3(cxm, 3.35, czm), Vector3(S + 0.4, 0.3, S + 0.4), col.darkened(0.3), false, 0.0, "concrete", 0.4)
    if fl > 1:
        box(self, Vector3(cxm, 3.5 + (fl - 1) * 1.6, czm), Vector3(S + 0.1, (fl - 1) * 3.2, S + 0.1), col, false, 0.0, wtx, 0.5)
        for f in range(1, fl):
            box(self, Vector3(cxm, 3.5 + (f - 1) * 3.2 + 0.1, czm), Vector3(S + 0.3, 0.2, S + 0.3), col.darkened(0.3), false, 0.0, "concrete", 0.4)
    var pc = col.darkened(0.35)
    box(self, Vector3(cxm, top + 0.35, z0 * C), Vector3(S + 0.3, 0.7, 0.3), pc, false, 0.0, "concrete", 0.5)
    box(self, Vector3(cxm, top + 0.35, z0 * C + S), Vector3(S + 0.3, 0.7, 0.3), pc, false, 0.0, "concrete", 0.5)
    box(self, Vector3(x0 * C, top + 0.35, czm), Vector3(0.3, 0.7, S + 0.3), pc, false, 0.0, "concrete", 0.5)
    box(self, Vector3(x0 * C + S, top + 0.35, czm), Vector3(0.3, 0.7, S + 0.3), pc, false, 0.0, "concrete", 0.5)
    box(self, Vector3(cxm + rng.randf_range(-4, 4), top + 0.7, czm + rng.randf_range(-4, 4)), Vector3(1.6, 1.0, 1.2), Color(0.5, 0.5, 0.5))
    box(self, Vector3(cxm + rng.randf_range(-4, 4), top + 0.9, czm + rng.randf_range(-4, 4)), Vector3(0.8, 1.4, 0.8), Color(0.2, 0.15, 0.13))
    for side in range(4):
        for k in range(5):
            var t = (k + 1.0) * S / 6.0
            for f in range(fl):
                if f == 0 and side == door and t > 3.2 and t < 8.8:
                    continue
                var y = 1.9 if f == 0 else 1.9 + f * 3.2 + 0.3
                var p = sidep(x0, z0, side, t, 0.05 if f == 0 else 0.1, y)
                var r = rng.randf()
                if r < 0.1:
                    dec("winlit", p, faceyaw(side), Color(1.0, 0.85, 0.6))
                else:
                    dec("win", p, faceyaw(side), Color(1, 1, 1))
                    if r < 0.3:
                        var o = sideout(side) * 0.1
                        dec("plank", p + o + Vector3(0, 0.3, 0), sideyaw(side), Color(0.9, 0.75, 0.55), 10.0)
                        dec("plank", p + o + Vector3(0, -0.25, 0), sideyaw(side), Color(0.8, 0.65, 0.45), -9.0)
    var yaw = sideyaw(door)
    var horiz = door < 2
    if open_door:
        var fs = Vector3(0.3, 3.2, 0.5) if horiz else Vector3(0.5, 3.2, 0.3)
        box(self, sidep(x0, z0, door, 4.1, 0.1, 1.6), fs, Color(0.12, 0.09, 0.07))
        box(self, sidep(x0, z0, door, 7.9, 0.1, 1.6), fs, Color(0.12, 0.09, 0.07))
        box(self, sidep(x0, z0, door, 6.0, 0.05, 2.95), Vector3(4.2, 0.7, 0.5) if horiz else Vector3(0.5, 0.7, 4.2), col.darkened(0.15))
        for sgn in [-1.0, 1.0]:
            var pv = Node3D.new()
            pv.position = sidep(x0, z0, door, 6.0 + sgn * 1.9, 0.15, 1.2)
            pv.rotation_degrees.y = yaw + sgn * 70.0
            add_child(pv)
            box(pv, Vector3(-sgn * 0.9, 0, 0), Vector3(1.8, 2.4, 0.08), Color(0.9, 0.7, 0.5), false, 0.0, "crate", 1.0)
    else:
        var ds = Vector3(2.6, 2.7, 0.12) if horiz else Vector3(0.12, 2.7, 2.6)
        box(self, sidep(x0, z0, door, 6.0, 0.08, 1.35), ds, Color(0.8, 0.65, 0.5), false, 0.0, "crate", 1.0)
        for yy in [0.9, 1.7]:
            box(self, sidep(x0, z0, door, 6.0, 0.16, yy), Vector3(3.0, 0.2, 0.06) if horiz else Vector3(0.06, 0.2, 3.0), Color(0.7, 0.55, 0.4), false, 0.0, "crate", 1.0)
        box(self, sidep(x0, z0, door, 6.0, 0.16, 2.9), Vector3(3.2, 0.6, 0.1) if horiz else Vector3(0.1, 0.6, 3.2), col.darkened(0.15))
    box(self, sidep(x0, z0, door, 6.0, 0.35, 3.05), Vector3(4.4, 0.8, 0.1) if horiz else Vector3(0.1, 0.8, 4.4), Color(0.06, 0.06, 0.07))
    var lb = Label3D.new()
    lb.text = label
    lb.font_size = 56
    lb.pixel_size = 0.01
    lb.outline_size = 8
    lb.modulate = Color(1.0, 0.9, 0.6)
    lb.position = sidep(x0, z0, door, 6.0, 0.45, 3.05)
    lb.rotation_degrees.y = [180.0, 0.0, -90.0, 90.0][door]
    add_child(lb)

# ---------- props / details ----------
func blood(p):
    var m = MeshInstance3D.new()
    var pm = PlaneMesh.new()
    var sz = rng.randf_range(1.2, 2.6)
    pm.size = Vector2(sz, sz)
    m.mesh = pm
    m.material_override = Tex.mat(Color(1, 1, 1), "blood", 1.0, false, true, 0.0, false)
    m.position = p + Vector3(0, 0.045, 0)
    m.rotation_degrees.y = rng.randf_range(0, 360)
    add_child(m)
    return m

func dead_tree(p):
    var n = Node3D.new()
    n.position = p
    add_child(n)
    var bark = Tex.mat(Color(0.7, 0.6, 0.5), "bark", 1.0)
    Models.mi(n, Models.lathe(Models.P([0, 0, 0.3, 0, 0.26, 0.4, 0.17, 1.5, 0.12, 3.4, 0, 3.4]), 8), Vector3.ZERO, bark)
    for i in range(6):
        var br = Node3D.new()
        br.position = Vector3(0, 2.0 + i * 0.3, 0)
        br.rotation_degrees = Vector3(0, rng.randf() * 360.0, 55 + rng.randf() * 15)
        n.add_child(br)
        var ln = 1.8 - i * 0.15
        Models.mi(br, Models.lathe(Models.P([0.06, 0, 0.03, ln * 0.6, 0, ln]), 6), Vector3.ZERO, bark)

func oak(p, blocked_cell = true):
    var sc = rng.randf_range(0.9, 1.3)
    var yaw = rng.randf() * 360.0
    dec("trunk", p, yaw, Color(1, 1, 1), 0.0, sc)
    var tints = [Color(0.8, 1.0, 0.7), Color(0.95, 1.0, 0.6), Color(1.0, 0.85, 0.5), Color(0.7, 0.9, 0.6)]
    dec("oak", p, yaw, tints[rng.randi_range(0, 3)], 0.0, sc)

func scatter(x0, z0, x1, z1, dens, fl_dens):
    for z in range(z0, z1 + 1):
        for x in range(x0, x1 + 1):
            if is_blk(x, z) or reserved[z * GX + x] == 1:
                continue
            for k in range(2):
                if rng.randf() < dens:
                    var p = cw(x, z) + Vector3(rng.randf_range(-0.9, 0.9), 0.0, rng.randf_range(-0.9, 0.9))
                    var gv = rng.randf_range(0.7, 1.15)
                    dec("tuft", p, rng.randf() * 360.0, Color(gv * 0.8, gv, gv * 0.7), 0.0, rng.randf_range(0.7, 1.3))
            if rng.randf() < fl_dens:
                var cols = [Color(0.95, 0.2, 0.25), Color(1.0, 0.85, 0.2), Color(0.7, 0.4, 0.95), Color(1, 1, 1), Color(1.0, 0.5, 0.7)]
                var cc = cols[rng.randi_range(0, cols.size() - 1)]
                var p0 = cw(x, z)
                for k in range(rng.randi_range(3, 6)):
                    var p = p0 + Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.8, 0.8))
                    var hs = rng.randf_range(0.7, 1.2)
                    dec("stem", p + Vector3(0, 0.2 * hs, 0), 0.0, Color(0.3, 0.7, 0.3), 0.0, hs)
                    dec("head", p + Vector3(0, 0.42 * hs, 0), 0.0, cc, 0.0, hs)

func car(cx0, cz0, along_z):
    var p
    if along_z:
        p = Vector3((cx0 + 0.5) * C, 0, (cz0 + 1.0) * C)
        blk[cz0 * GX + cx0] = 1
        blk[(cz0 + 1) * GX + cx0] = 1
    else:
        p = Vector3((cx0 + 1.0) * C, 0, (cz0 + 0.5) * C)
        blk[cz0 * GX + cx0] = 1
        blk[cz0 * GX + cx0 + 1] = 1
    var n = Node3D.new()
    n.position = p
    n.rotation_degrees = Vector3(0, 0 if along_z else 90, rng.randf_range(-3, 3))
    add_child(n)
    var cols = [Color(0.85, 0.3, 0.3), Color(0.35, 0.5, 0.8), Color(0.7, 0.7, 0.7), Color(0.85, 0.75, 0.3), Color(0.3, 0.6, 0.45)]
    var rusty = rng.randf() < 0.35
    var bc = Color(0.9, 0.9, 0.9) if rusty else cols[rng.randi_range(0, 4)]
    var tx = "rust" if rusty else "metal"
    var body = Tex.mat(bc, tx, 0.7)
    var roof = Tex.mat(bc.darkened(0.15), tx, 0.7)
    var glass = Tex.mat(Color(0.03, 0.05, 0.07, 0.85), "", 1.0, false, true)
    var tire = Tex.mat(Color(0.6, 0.6, 0.6), "leather", 3.0)
    var hub = Tex.mat(Color(0.7, 0.7, 0.72), "metal", 3.0)
    var tail = Tex.mat(Color(1, 0.05, 0.05), "", 1.0, true)
    Models.bx(n, Vector3(1.8, 0.65, 3.9), Vector3(0, 0.6, 0), body)
    Models.bx(n, Vector3(1.6, 0.5, 2.0), Vector3(0, 1.15, 0.2), roof)
    Models.bx(n, Vector3(1.64, 0.34, 1.7), Vector3(0, 1.17, 0.2), glass)
    Models.bx(n, Vector3(1.85, 0.12, 0.2), Vector3(0, 0.35, 1.95), hub)
    Models.bx(n, Vector3(1.85, 0.12, 0.2), Vector3(0, 0.35, -1.95), hub)
    for sx in [-0.9, 0.9]:
        for sz in [-1.2, 1.2]:
            Models.mi(n, Models.lathe(Models.P([0, -0.12, 0.3, -0.12, 0.35, -0.08, 0.35, 0.08, 0.3, 0.12, 0, 0.12]), 10), Vector3(sx, 0.35, sz), tire, Vector3(0, 0, 90))
            Models.mi(n, Models.lathe(Models.P([0, -0.13, 0.17, -0.13, 0.17, 0.13, 0, 0.13]), 8), Vector3(sx, 0.35, sz), hub, Vector3(0, 0, 90))
    Models.bx(n, Vector3(0.35, 0.15, 0.06), Vector3(-0.6, 0.7, 1.96), tail)
    Models.bx(n, Vector3(0.35, 0.15, 0.06), Vector3(0.6, 0.7, 1.96), tail)

func furn(cell, style):
    blk[cell.y * GX + cell.x] = 1
    var n = Node3D.new()
    n.position = cw(cell.x, cell.y)
    n.rotation_degrees.y = 90.0 * rng.randi_range(0, 3)
    add_child(n)
    var wood = Tex.mat(Color(0.85, 0.7, 0.55), "wood_floor", 1.5)
    var dwood = Tex.mat(Color(0.6, 0.5, 0.4), "wood_floor", 1.5)
    var crate = Tex.mat(Color(1, 1, 1), "crate", 1.0)
    var metal = Tex.mat(Color(0.5, 0.52, 0.55), "metal", 1.0)
    var fab = Tex.mat(Color(0.5, 0.55, 0.7), "cloth", 3.0)
    var kinds = [[0, 2, 3], [1, 1, 3, 4], [4, 4, 1, 2], [0, 3, 1, 4]][style]
    match kinds[rng.randi_range(0, kinds.size() - 1)]:
        0:
            Models.bx(n, Vector3(1.6, 0.08, 1.1), Vector3(0, 0.8, 0), wood)
            for sx in [-0.7, 0.7]:
                for sz in [-0.45, 0.45]:
                    Models.bx(n, Vector3(0.08, 0.8, 0.08), Vector3(sx, 0.4, sz), dwood)
            Models.bx(n, Vector3(0.4, 0.05, 0.4), Vector3(0.0, 0.5, 0.8), wood)
            Models.bx(n, Vector3(0.4, 0.5, 0.05), Vector3(0.0, 0.8, 0.98), wood)
        1:
            Models.bx(n, Vector3(1.7, 2.1, 0.55), Vector3(0, 1.05, 0), dwood)
            for k in range(3):
                Models.bx(n, Vector3(1.5, 0.3, 0.04), Vector3(0, 0.5 + k * 0.6, -0.29), Tex.mat(Color(rng.randf_range(0.5, 1.0), rng.randf_range(0.3, 0.8), rng.randf_range(0.3, 0.7)), "cloth", 4.0))
        2:
            Models.bx(n, Vector3(1.1, 0.5, 1.9), Vector3(0, 0.25, 0), metal)
            Models.bx(n, Vector3(1.0, 0.12, 1.4), Vector3(0, 0.55, 0.2), fab)
            Models.bx(n, Vector3(0.7, 0.12, 0.35), Vector3(0, 0.6, -0.75), Tex.mat(Color(0.95, 0.95, 0.95), "cloth", 3.0))
        3:
            Models.bx(n, Vector3(1.8, 1.0, 0.7), Vector3(0, 0.5, 0), wood)
            Models.bx(n, Vector3(1.9, 0.06, 0.8), Vector3(0, 1.03, 0), metal)
            Models.bx(n, Vector3(0.4, 0.3, 0.3), Vector3(0.5, 1.2, 0), Tex.mat(Color(0.2, 0.2, 0.22), "plastic", 3.0))
        4:
            Models.bx(n, Vector3(0.9, 0.9, 0.9), Vector3(0, 0.45, 0), crate)
            Models.bx(n, Vector3(0.7, 0.6, 0.7), Vector3(0.1, 1.2, 0), crate, Vector3(0, 20, 0))
            Models.bx(n, Vector3(0.6, 0.7, 0.6), Vector3(-0.8, 0.35, 0.5), crate)

func model_at(name, cell, yaw = 0.0):
    blk[cell.y * GX + cell.x] = 1
    var m = Models.make(name)
    m.position = cw(cell.x, cell.y)
    m.rotation_degrees.y = yaw
    add_child(m)
    return m

# ---------- buildings ----------
func solid_building(x0, z0):
    var label = RND_NAMES[rng.randi_range(0, RND_NAMES.size() - 1)]
    var fl = 1 if rng.randf() < 0.5 else (2 if rng.randf() < 0.65 else 3)
    var col = COLS[rng.randi_range(0, COLS.size() - 1)]
    var wtx = "brick" if rng.randf() < 0.5 else "plaster"
    var door = rng.randi_range(0, 3)
    for i in range(7):
        for j in range(7):
            if i == 0 or j == 0 or i == 6 or j == 6:
                wall(x0 + i, z0 + j, col, wtx)
            else:
                blk[(z0 + j) * GX + x0 + i] = 1
    facade(x0, z0, door, col, fl, label, wtx, false)
    mrects.append({"x": x0, "z": z0, "w": 7, "h": 7, "k": "closed"})

func cell_taken(x, z):
    for it in items:
        if cx(it["n"].position.x) == x and cz(it["n"].position.z) == z:
            return true
    for zb in zs:
        if is_instance_valid(zb) and cx(zb.position.x) == x and cz(zb.position.z) == z:
            return true
    return false

func ring_furniture(x0, z0, door, style, count):
    var dcell = [Vector2i(x0 + 3, z0 + 1), Vector2i(x0 + 3, z0 + 5), Vector2i(x0 + 1, z0 + 3), Vector2i(x0 + 5, z0 + 3)][door]
    var cand = []
    for i in range(1, 6):
        for j in range(1, 6):
            if not (i == 1 or i == 5 or j == 1 or j == 5):
                continue
            var c = Vector2i(x0 + i, z0 + j)
            if is_blk(c.x, c.y) or (absi(c.x - dcell.x) <= 2 and absi(c.y - dcell.y) <= 2) or cell_taken(c.x, c.y):
                continue
            cand.append(c)
    cand.shuffle()
    for k in range(mini(cand.size(), count)):
        furn(cand[k], style)

func enter_building(x0, z0, role):
    var door = {"hosp": 3, "sheriff": 0, "tower": 2}[role]
    var label = {"hosp": "БОЛЬНИЦА", "sheriff": "УЧАСТОК ШЕРИФА", "tower": "РАДИОВЫШКА"}[role]
    var col = {"hosp": Color(0.95, 0.97, 0.95), "sheriff": Color(0.6, 0.66, 0.8), "tower": Color(0.75, 0.75, 0.72)}[role]
    var wtx = {"hosp": "hosp_wall", "sheriff": "brick", "tower": "concrete"}[role]
    var fl = 2 if role == "hosp" else 1
    for i in range(7):
        for j in range(7):
            if not (i == 0 or j == 0 or i == 6 or j == 6):
                continue
            var gap = (door == 0 and j == 0 and (i == 2 or i == 3)) or (door == 1 and j == 6 and (i == 2 or i == 3)) or (door == 2 and i == 0 and (j == 2 or j == 3)) or (door == 3 and i == 6 and (j == 2 or j == 3))
            if not gap:
                wall(x0 + i, z0 + j, col, wtx)
    var ftx = {"hosp": "hosp_tile", "sheriff": "wood_floor", "tower": "concrete"}[role]
    box(self, Vector3((x0 + 3.5) * C, 0.05, (z0 + 3.5) * C), Vector3(5 * C, 0.1, 5 * C), Color(0.9, 0.9, 0.9), false, 0.0, ftx, 0.5)
    facade(x0, z0, door, col, fl, label, wtx, true)
    var il = OmniLight3D.new()
    il.omni_range = 9.0
    il.light_energy = 0.5
    il.light_color = Color(0.8, 0.95, 0.9) if role == "hosp" else Color(1, 0.85, 0.6)
    il.position = Vector3((x0 + 3.5) * C, 2.7, (z0 + 3.5) * C)
    add_child(il)
    var c = Vector2i(x0 + 3, z0 + 3)
    var rect = {"x": x0, "z": z0, "w": 7, "h": 7, "k": role}
    mrects.append(rect)
    match role:
        "hosp":
            hosp_pos = cw(c.x, c.y)
            hosp_rect = Rect2((x0 - 1) * C, (z0 - 1) * C, 9 * C, 9 * C)
            start = hosp_pos
            for bc in [Vector2i(1, 1), Vector2i(3, 1), Vector2i(5, 1), Vector2i(1, 5), Vector2i(3, 5)]:
                model_at("hospital_bed", Vector2i(x0 + bc.x, z0 + bc.y), 0.0 if bc.y == 1 else 180.0)
            add_item("flashlight", cw(x0 + 2, z0 + 2))
            add_item("bat", cw(x0 + 2, z0 + 4))
            add_item("medkit", cw(x0 + 1, z0 + 3))
            add_item("medkit", cw(x0 + 4, z0 + 2))
            add_item("battery", cw(x0 + 4, z0 + 4))
            add_item("note", cw(x0 + 3, z0 + 2), 0)
            spawn(0, cw(x0 + 4, z0 + 1))
            pois.append({"n": "Больница", "p": hosp_pos, "t": "hosp"})
        "sheriff":
            sheriff_pos = cw(c.x, c.y)
            add_item("pistol", cw(x0 + 5, z0 + 5))
            add_item("ammo", cw(x0 + 4, z0 + 5))
            add_item("ammo", cw(x0 + 5, z0 + 4))
            add_item("keycard", cw(x0 + 1, z0 + 5))
            add_item("fuse", cw(x0 + 5, z0 + 3))
            add_item("medkit", cw(x0 + 1, z0 + 3))
            add_item("note", cw(x0 + 3, z0 + 3), 1)
            spawn(0, cw(x0 + 3, z0 + 4))
            ring_furniture(x0, z0, door, 1, 5)
            pois.append({"n": "Участок шерифа", "p": sheriff_pos, "t": "sheriff"})
        "tower":
            radio_pos = cw(c.x, c.y)
            add_item("radio", radio_pos)
            add_item("battery", cw(x0 + 5, z0 + 5))
            add_item("note", cw(x0 + 5, z0 + 1), 5)
            spawn(0, cw(x0 + 4, z0 + 4))
            spawn(0, cw(x0 + 1, z0 + 5))
            ring_furniture(x0, z0, door, 3, 4)
            pois.append({"n": "Радиовышка", "p": radio_pos, "t": "tower"})

func cabin(x0, z0):
    # wooden forester house: 6 x 5 cells, door on the west side
    var logc = Color(0.9, 0.8, 0.7)
    for i in range(6):
        for j in range(5):
            if not (i == 0 or j == 0 or i == 5 or j == 4):
                continue
            if i == 0 and (j == 1 or j == 2):
                continue
            wall(x0 + i, z0 + j, logc, "logwall")
    box(self, Vector3((x0 + 3.0) * C, 0.05, (z0 + 2.5) * C), Vector3(4 * C, 0.1, 3 * C), Color(0.9, 0.9, 0.9), false, 0.0, "wood_floor", 0.5)
    var cxm = (x0 + 3.0) * C
    var czm = (z0 + 2.5) * C
    box(self, Vector3(cxm, 3.3, czm), Vector3(6 * C + 0.6, 0.2, 5 * C + 0.6), Color(0.5, 0.4, 0.3), false, 0.0, "crate", 0.5)
    for sgn in [-1.0, 1.0]:
        var pv = Node3D.new()
        pv.position = Vector3(cxm, 6.6, czm)
        pv.rotation_degrees.x = sgn * 35.0
        add_child(pv)
        box(pv, Vector3(0, -0.1, sgn * 3.2), Vector3(6 * C + 1.2, 0.22, 6.6), Color(0.45, 0.3, 0.25), false, 0.0, "crate", 0.5)
    for k in range(4):
        var wdt = 10.0 - k * 2.4
        for ex in [-1.0, 1.0]:
            box(self, Vector3(cxm + ex * 6.1, 3.7 + k * 0.9, czm), Vector3(0.2, 0.9, wdt), Color(0.8, 0.65, 0.5), false, 0.0, "logwall", 0.5)
    box(self, Vector3(cxm + 3.0, 6.8, czm - 1.5), Vector3(1.0, 3.0, 1.0), Color(0.6, 0.5, 0.45), false, 0.0, "brick", 0.5)
    box(self, Vector3((x0 - 0.2) * C, 0.2, (z0 + 1.0) * C + 2.0), Vector3(2.4, 0.3, 4.4), Color(0.8, 0.65, 0.5), false, 0.0, "wood_floor", 0.5)
    var lb = Label3D.new()
    lb.text = "ЛЕСНИК"
    lb.font_size = 56
    lb.pixel_size = 0.01
    lb.outline_size = 8
    lb.modulate = Color(1.0, 0.9, 0.6)
    lb.position = Vector3(x0 * C - 0.3, 3.0, (z0 + 1.5) * C + 1.0)
    lb.rotation_degrees.y = -90.0
    add_child(lb)
    var il = OmniLight3D.new()
    il.omni_range = 8.0
    il.light_energy = 0.6
    il.light_color = Color(1, 0.8, 0.5)
    il.position = Vector3(cxm, 2.7, czm)
    add_child(il)
    cabin_pos = Vector3(cxm, 0, czm)
    mrects.append({"x": x0, "z": z0, "w": 6, "h": 5, "k": "cabin"})
    pois.append({"n": "Дом лесника", "p": cabin_pos, "t": "cabin"})
    add_item("shotgun", cw(x0 + 4, z0 + 1))
    add_item("shells", cw(x0 + 4, z0 + 3))
    add_item("shells", cw(x0 + 2, z0 + 3))
    add_item("fuse", cw(x0 + 3, z0 + 3))
    add_item("battery", cw(x0 + 2, z0 + 2))
    add_item("note", cw(x0 + 4, z0 + 2), 3)
    model_at("hospital_bed", Vector2i(x0 + 1, z0 + 3), 90.0)
    furn(Vector2i(x0 + 2, z0 + 1), 0)
    furn(Vector2i(x0 + 3, z0 + 1), 3)
    spawn(0, cw(x0 + 3, z0 + 2))

func gas_station(x0, z0):
    gas_pos = cw(x0 + 3, z0 + 3)
    box(self, Vector3((x0 + 3.5) * C, 0.04, (z0 + 3.5) * C), Vector3(S, 0.08, S), Color(0.7, 0.7, 0.68), false, 0.0, "concrete", 0.4)
    for pc in [Vector2i(1, 1), Vector2i(5, 1), Vector2i(1, 4), Vector2i(5, 4)]:
        var cell = Vector2i(x0 + pc.x, z0 + pc.y)
        blk[cell.y * GX + cell.x] = 1
        var p = cw(cell.x, cell.y)
        box(self, p + Vector3(0, 2.1, 0), Vector3(0.4, 4.2, 0.4), Color(0.85, 0.85, 0.85), false, 0.0, "concrete", 1.0)
    box(self, Vector3((x0 + 3.5) * C - 0.0, 4.4, (z0 + 2.5) * C + 0.5), Vector3(S, 0.4, 10.0), Color(0.9, 0.9, 0.9), false, 0.0, "metal", 0.4)
    box(self, Vector3((x0 + 3.5) * C, 4.62, (z0 + 2.5) * C + 0.5), Vector3(S, 0.05, 10.0), Color(0.85, 0.15, 0.1), false, 0.0, "metal", 0.4)
    for pc in [Vector2i(2, 2), Vector2i(4, 2)]:
        model_at("pump", Vector2i(x0 + pc.x, z0 + pc.y), 0.0)
    for k in range(3):
        for j in range(2):
            wall(x0 + 4 + k, z0 + 5 + j, Color(0.9, 0.85, 0.8), "plaster")
    box(self, Vector3((x0 + 5.5) * C, 3.35, (z0 + 6.0) * C), Vector3(3 * C + 0.3, 0.3, 2 * C + 0.3), Color(0.5, 0.2, 0.2), false, 0.0, "concrete", 0.4)
    var lb = Label3D.new()
    lb.text = "ЗАПРАВКА"
    lb.font_size = 56
    lb.pixel_size = 0.01
    lb.outline_size = 8
    lb.modulate = Color(1.0, 0.8, 0.3)
    lb.position = Vector3((x0 + 5.5) * C, 2.8, (z0 + 5.0) * C - 0.1)
    lb.rotation_degrees.y = 180.0
    add_child(lb)
    var crate = Vector2i(x0 + 3, z0 + 3)
    blk[crate.y * GX + crate.x] = 1
    box(self, cw(crate.x, crate.y) + Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.9), Color(1, 1, 1), false, 0.0, "crate", 1.0)
    add_item("fuse", cw(crate.x, crate.y) + Vector3(0, 0.9, 0))
    add_item("shells", cw(x0 + 1, z0 + 3))
    add_item("medkit", cw(x0 + 3, z0 + 5))
    add_item("note", cw(x0 + 2, z0 + 5), 4)
    spawn(2, cw(x0 + 2, z0 + 3))
    mrects.append({"x": x0 + 4, "z": z0 + 5, "w": 3, "h": 2, "k": "closed"})
    mrects.append({"x": x0, "z": z0, "w": 7, "h": 7, "k": "gas"})
    pois.append({"n": "Заправка", "p": gas_pos, "t": "gas"})

func heli_pad(x0, z0):
    heli_pos = cw(x0 + 3, z0 + 3)
    box(self, heli_pos + Vector3(0, 0.05, 0), Vector3(10, 0.1, 10), Color(0.6, 0.6, 0.65), false, 0.0, "concrete", 0.3)
    box(self, heli_pos + Vector3(-1.5, 0.12, 0), Vector3(0.5, 0.05, 4), Color(1, 0.9, 0.1), true)
    box(self, heli_pos + Vector3(1.5, 0.12, 0), Vector3(0.5, 0.05, 4), Color(1, 0.9, 0.1), true)
    box(self, heli_pos + Vector3(0, 0.12, 0), Vector3(3, 0.05, 0.5), Color(1, 0.9, 0.1), true)
    mrects.append({"x": x0, "z": z0, "w": 7, "h": 7, "k": "heli"})
    pois.append({"n": "Вертолётная площадка", "p": heli_pos, "t": "heli"})

func lot(x0, z0):
    box(self, Vector3((x0 + 3.5) * C, 0.04, (z0 + 3.5) * C), Vector3(S, 0.08, S), Color(1, 1, 1), false, 0.0, "grass", 0.3)
    var made = 0
    var tried = 0
    while made < 2 and tried < 12:
        tried += 1
        var x = x0 + rng.randi_range(0, 5)
        var z = z0 + rng.randi_range(0, 5)
        if is_blk(x, z) or is_blk(x + 1, z):
            continue
        car(x, z, false)
        made += 1
    for k in range(3):
        var x = x0 + rng.randi_range(0, 6)
        var z = z0 + rng.randi_range(0, 6)
        if not is_blk(x, z):
            blk[z * GX + x] = 1
            if rng.randf() < 0.5:
                oak(cw(x, z))
            else:
                dead_tree(cw(x, z))
    scatter(x0, z0, x0 + 6, z0 + 6, 0.8, 0.1)
    blood(cw(x0 + 3, z0 + 3))

func reserve(x0, z0, x1, z1):
    for z in range(z0, z1 + 1):
        for x in range(x0, x1 + 1):
            if x >= 0 and x < GX and z >= 0 and z < GZ:
                reserved[z * GX + x] = 1

func path_strip(x0, z0, x1, z1):
    box(self, Vector3((x0 + x1 + 1) * C * 0.5, 0.03, (z0 + z1 + 1) * C * 0.5), Vector3((x1 - x0 + 1) * C, 0.06, (z1 - z0 + 1) * C), Color(0.8, 0.7, 0.6), false, 0.0, "dirt", 0.4)

func add_gen(gx, gz, idx):
    var p = cw(gx, gz)
    var n = Node3D.new()
    n.position = p
    add_child(n)
    var model = Models.make("generator")
    n.add_child(model)
    var l = OmniLight3D.new()
    l.omni_range = 7.0
    l.light_energy = 0.7
    l.light_color = Color(1, 0.7, 0.4)
    l.position = Vector3(0, 1.8, 0)
    n.add_child(l)
    var it = {"n": n, "k": "gen", "id": idx, "st": 0, "model": model}
    items.append(it)
    gens.append(it)
    pois.append({"n": "Генератор " + str(idx + 1), "p": p, "t": "gen", "ref": it})

func gen_set(it, st):
    it["st"] = st
    var model = it["model"]
    var lamp = model.get_meta("lamp")
    var col = [Color(1, 0.1, 0.1), Color(1, 0.8, 0.1), Color(0.2, 1, 0.3)][st]
    lamp.material_override = Tex.mat(col, "", 1.0, true)
    model.get_meta("fuse").visible = st >= 1
    if st == 2:
        var ap = AudioStreamPlayer3D.new()
        ap.stream = Sfx.clip("gen")
        ap.unit_size = 6.0
        ap.max_distance = 60.0
        ap.volume_db = 2.0
        it["n"].add_child(ap)
        ap.play()
        var l = OmniLight3D.new()
        l.omni_range = 9.0
        l.light_energy = 1.2
        l.light_color = Color(0.4, 1, 0.5)
        l.position = Vector3(0, 1.2, -0.6)
        it["n"].add_child(l)

func forest():
    reserve(60, 30, 95, 32)
    reserve(71, 17, 73, 32)
    reserve(77, 32, 79, 45)
    reserve(91, 25, 93, 32)
    reserve(71, 9, 73, 18)
    reserve(73, 9, 81, 11)
    reserve(79, 6, 90, 14)
    for gp in [Vector2i(72, 18), Vector2i(78, 45), Vector2i(92, 25)]:
        reserve(gp.x - 2, gp.y - 2, gp.x + 2, gp.y + 2)
    path_strip(60, 30, 95, 32)
    path_strip(71, 17, 73, 32)
    path_strip(77, 32, 79, 45)
    path_strip(91, 25, 93, 32)
    path_strip(71, 9, 73, 18)
    path_strip(73, 9, 81, 11)
    cabin(82, 8)
    add_gen(72, 18, 0)
    add_gen(78, 45, 1)
    add_gen(92, 25, 2)
    for z in range(1, GZ - 1):
        for x in range(60, GX - 1):
            var i = z * GX + x
            if blk[i] == 1:
                continue
            var p = cw(x, z) + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
            var yaw = rng.randf() * 360.0
            var r = rng.randf()
            if reserved[i] == 0 and r < 0.14:
                blk[i] = 1
                var sc = rng.randf_range(0.8, 1.3)
                if rng.randf() < 0.7:
                    var tn = rng.randf_range(0.7, 1.0)
                    dec("trunk", p, yaw, Color(1, 1, 1), 0.0, sc)
                    dec("pine", p, yaw, Color(tn * 0.8, tn, tn * 0.8), 0.0, sc)
                else:
                    oak(p)
            elif reserved[i] == 0 and r < 0.2:
                dec("bush", p, yaw, Color(rng.randf_range(0.7, 1.0), 1, 0.8), 0.0, rng.randf_range(0.6, 1.2))
    scatter(60, 1, GX - 2, GZ - 2, 0.55, 0.05)

func street_props():
    for bx in range(6):
        for bz in range(6):
            var ox = bx * 10
            var oz = bz * 10
            box(self, Vector3((ox + 6.5) * C, 0.06, (oz + 6.5) * C), Vector3(S + 3.0, 0.12, S + 3.0), Color(0.75, 0.75, 0.72), false, 0.0, "concrete", 0.4)
            for k in range(4):
                dec("dash", Vector3((ox + 1.5) * C, 0.04, (oz + 4.0 + k * 1.6) * C), 0.0, Color(0.8, 0.7, 0.2))
                dec("dashx", Vector3((ox + 4.0 + k * 1.6) * C, 0.04, (oz + 1.5) * C), 0.0, Color(0.8, 0.7, 0.2))
            var hy = Models.make("hydrant")
            hy.position = cw(ox + 2, oz + 3) + Vector3(0.6, 0, 0)
            add_child(hy)
            for k in range(3):
                var q = cw(ox + rng.randi_range(0, 2), oz + rng.randi_range(0, 9))
                part(self, sphm(0.3), q + Vector3(rng.randf_range(-0.6, 0.6), 0.2, rng.randf_range(-0.6, 0.6)), Color(0.15, 0.15, 0.17), false, Vector3.ZERO, "plastic", 3.0)
            if rng.randf() < 0.5:
                blood(cw(ox + rng.randi_range(0, 2), oz + rng.randi_range(3, 9)))
            if bx > 0 and rng.randf() < 0.5:
                var tz = oz + rng.randi_range(4, 8)
                if not is_blk(ox + 2, tz):
                    blk[tz * GX + ox + 2] = 1
                    oak(cw(ox + 2, tz))
            if bx > 0 and rng.randf() < 0.35:
                var cz0 = oz + rng.randi_range(3, 8)
                if not is_blk(ox + 1, cz0) and not is_blk(ox + 1, cz0 + 1):
                    car(ox + 1, cz0, true)
            if bz > 0 and rng.randf() < 0.35:
                var cx0 = ox + rng.randi_range(3, 8)
                if not is_blk(cx0, oz + 1) and not is_blk(cx0 + 1, oz + 1):
                    car(cx0, oz + 1, false)
            # grass and flowers along sidewalks and building bases
            for k in range(6):
                var p = Vector3((ox + 3) * C - 1.0 + rng.randf_range(0, S + 2.0), 0.12, (oz + 3) * C - 1.4)
                dec("tuft", p, rng.randf() * 360.0, Color(0.7, 0.95, 0.6), 0.0, rng.randf_range(0.6, 1.1))
                dec("tuft", Vector3((ox + 3) * C - 1.4, 0.12, (oz + 3) * C - 1.0 + rng.randf_range(0, S + 2.0)), rng.randf() * 360.0, Color(0.7, 0.95, 0.6), 0.0, rng.randf_range(0.6, 1.1))

func build(main):
    g = main
    blk.resize(GX * GZ)
    blk.fill(0)
    reserved.resize(GX * GZ)
    reserved.fill(0)
    rng.seed = 1337
    var names = ["brick", "plaster", "concrete", "asphalt", "wood_floor", "tile", "metal", "rust", "plastic", "paper", "crate", "olive", "warning", "cloth", "skin", "leather", "label_bottle", "label_battery", "window", "window_lit", "bark", "screen", "blood", "grass", "tuft", "hedge", "logwall", "pine", "leaves", "dirt", "hosp_wall", "hosp_tile", "keycard"]
    for i in range(names.size()):
        Tex.get_tex(names[i])
        g.load_p = 0.25 * i / names.size()
        await get_tree().process_frame
    var we = WorldEnvironment.new()
    var env = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.015, 0.02, 0.035)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.35, 0.4, 0.6)
    env.ambient_light_energy = 0.3
    env.fog_enabled = true
    env.fog_light_color = Color(0.03, 0.035, 0.05)
    env.fog_density = 0.03
    we.environment = env
    add_child(we)
    var moon = DirectionalLight3D.new()
    moon.rotation_degrees = Vector3(-55, 30, 0)
    moon.light_energy = 0.35
    moon.light_color = Color(0.55, 0.65, 1.0)
    add_child(moon)
    for bx in range(10):
        for bz in range(6):
            if bx < 6:
                box(self, Vector3((bx * 10 + 5) * C, -0.25, (bz * 10 + 5) * C), Vector3(10 * C, 0.5, 10 * C), Color(1, 1, 1), false, 0.0, "asphalt", 0.3)
            else:
                box(self, Vector3((bx * 10 + 5) * C, -0.25, (bz * 10 + 5) * C), Vector3(10 * C, 0.5, 10 * C), Color(1, 1, 1), false, 0.0, "grass", 0.3)
    for i in range(GX):
        wall(i, 0, Color(0.6, 0.58, 0.55) if i < 60 else Color(0.5, 0.8, 0.5), "concrete" if i < 60 else "hedge")
        wall(i, GZ - 1, Color(0.6, 0.58, 0.55) if i < 60 else Color(0.5, 0.8, 0.5), "concrete" if i < 60 else "hedge")
    for i in range(GZ):
        wall(0, i)
        wall(GX - 1, i, Color(0.5, 0.8, 0.5), "hedge")
    for bx in range(6):
        for bz in range(6):
            var key = Vector2i(bx, bz)
            var x0 = bx * 10 + 3
            var z0 = bz * 10 + 3
            if key == Vector2i(0, 0):
                enter_building(x0, z0, "hosp")
            elif key == Vector2i(2, 2):
                enter_building(x0, z0, "sheriff")
            elif key == Vector2i(5, 2):
                enter_building(x0, z0, "tower")
            elif key == Vector2i(0, 4):
                heli_pad(x0, z0)
            elif key == Vector2i(3, 5):
                gas_station(x0, z0)
            elif rng.randf() < 0.75:
                solid_building(x0, z0)
            else:
                lot(x0, z0)
        g.load_p = 0.25 + 0.05 * (bx + 1)
        await get_tree().process_frame
    street_props()
    await get_tree().process_frame
    forest()
    g.load_p = 0.6
    await get_tree().process_frame
    for bx in range(6):
        for bz in range(6):
            var lp = cw(bx * 10 + 1, bz * 10 + 1)
            Models.mi(self, Models.lathe(Models.P([0, 0, 0.12, 0, 0.1, 0.3, 0.06, 0.5, 0.06, 4.8, 0.03, 5.0, 0, 5.0]), 8), lp, Tex.mat(Color(0.5, 0.52, 0.55), "metal", 1.0))
            if (bx + bz) % 2 == 0:
                var bu = box(self, lp + Vector3(0, 5.0, 0), Vector3(0.5, 0.25, 0.5), Color(1, 0.85, 0.5), true)
                bu.visible = false
                bulbs.append(bu)
                var l = OmniLight3D.new()
                l.omni_range = 14.0
                l.light_energy = 1.3
                l.light_color = Color(1, 0.82, 0.5)
                l.position = lp + Vector3(0, 4.8, 0)
                l.visible = false
                add_child(l)
                lamps.append(l)
    build_walls()
    await get_tree().process_frame
    flush_deco()
    g.load_p = 0.85
    await get_tree().process_frame
    pf = field(cx(start.x), cz(start.z))
    for i in range(22):
        spawn(0, rand_free(22.0, start, 2, 56))
        if i % 8 == 0:
            await get_tree().process_frame
    for i in range(10):
        spawn(0, rand_free(10.0, start, 62, GX - 3))
    for i in range(2):
        spawn(1, rand_free(30.0, start, 2, 56))
    spawn(1, rand_free(10.0, start, 62, GX - 3))
    spawn(2, rand_free(30.0, start, 70, GX - 3))

func add_item(k, pos, note = 0):
    var n = Node3D.new()
    n.position = pos
    add_child(n)
    var model
    var lying = false
    match k:
        "medkit", "battery", "ammo", "bottle", "fuse", "note", "pistol", "shotgun", "shells", "keycard":
            model = Models.make(k)
        "flashlight", "bat":
            model = Models.make(k)
            lying = true
        "radio":
            model = Models.make("radio")
        _:
            model = Models.make("substation")
    n.add_child(model)
    if k == "pistol" or k == "bat":
        model.position.y = 0.06
    if k != "radio":
        model.rotation_degrees = Vector3(0, randf() * 360.0, 90 if (k == "pistol" or k == "bat") else 0)
        var hc = {"medkit": Color(1, 0.3, 0.3), "battery": Color(0.3, 0.7, 1), "ammo": Color(1, 0.8, 0.2), "shells": Color(1, 0.4, 0.2), "bottle": Color(0.3, 1, 0.4), "fuse": Color(0.2, 1, 1), "note": Color(1, 1, 0.6), "pistol": Color(1, 1, 1), "shotgun": Color(1, 1, 1), "bat": Color(1, 1, 1), "flashlight": Color(1, 1, 0.8), "keycard": Color(0.3, 0.5, 1)}
        var c = hc.get(k, Color(1, 1, 1))
        c.a = 0.28
        var halo = MeshInstance3D.new()
        halo.mesh = cylm(0.5, 0.5, 0.01)
        halo.material_override = Tex.mat(c, "", 1.0, true, true)
        halo.position = Vector3(0, 0.02, 0)
        n.add_child(halo)
    if k == "fuse":
        var l = OmniLight3D.new()
        l.omni_range = 7.0
        l.light_energy = 1.2
        l.light_color = Color(0.3, 1.0, 1.0)
        l.position = Vector3(0, 0.6, 0)
        n.add_child(l)
    var it = {"n": n, "k": k, "id": note}
    items.append(it)
    return it

func spawn(kind, pos):
    var z = Zombie.new()
    add_child(z)
    z.init(kind, self, g)
    z.position = pos
    zs.append(z)
    return z

func rand_free(min_d, from, xmin = 2, xmax = 97):
    for i in range(300):
        var x = randi_range(xmin, xmax)
        var z = randi_range(2, GZ - 3)
        if is_blk(x, z):
            continue
        var p = cw(x, z)
        if p.distance_to(from) >= min_d:
            return p
    return cw(xmin + 1, 31)

func field(sx, sz):
    var d = PackedInt32Array()
    d.resize(GX * GZ)
    d.fill(1000000)
    var q = [sz * GX + sx]
    d[sz * GX + sx] = 0
    var h = 0
    while h < q.size():
        var c = q[h]
        h += 1
        var x = c % GX
        var z = (c - x) / GX
        for dd in DIRS:
            var nx = x + dd.x
            var nz = z + dd.y
            if is_blk(nx, nz):
                continue
            var n = nz * GX + nx
            if d[n] != 1000000:
                continue
            d[n] = d[c] + 1
            q.append(n)
    return d

func flow_dir(f, p):
    if f.size() == 0:
        return Vector3.ZERO
    var x = cx(p.x)
    var z = cz(p.z)
    var best = f[z * GX + x]
    var bx = -1
    var bz = -1
    for dd in DIRS:
        var nx = x + dd.x
        var nz = z + dd.y
        if is_blk(nx, nz):
            continue
        var v = f[nz * GX + nx]
        if v < best:
            best = v
            bx = nx
            bz = nz
    if bx < 0:
        return Vector3.ZERO
    var t = cw(bx, bz) - p
    t.y = 0.0
    return t.normalized()

func noise(p, r, f):
    for z in zs:
        if is_instance_valid(z):
            z.hear(p, r, f if f != null else pf)

func noise_at(p, r):
    noise(p, r, field(cx(p.x), cz(p.z)))

func alive():
    var n = 0
    for z in zs:
        if is_instance_valid(z) and not z.dead:
            n += 1
    return n

func power_on():
    for l in lamps:
        l.visible = true
    for b in bulbs:
        b.visible = true

func gen_horde(p):
    var f = field(cx(p.x), cz(p.z))
    for i in range(3):
        var z = spawn(0, rand_free(25.0, p, 62, GX - 3))
        z.hear(p, 999.0, f)
    noise(p, 40.0, f)

func wave():
    for i in range(3):
        if alive() < 60:
            var z = spawn(0, rand_free(26.0, g.player.position, 2, 97))
            z.state = 2
            z.lose = 8.0
    if alive() < 60:
        var r = spawn(1, rand_free(26.0, g.player.position, 2, 97))
        r.state = 2
        r.lose = 8.0

func heli():
    var h = Node3D.new()
    h.position = heli_pos + Vector3(0, 5, 0)
    add_child(h)
    box(h, Vector3.ZERO, Vector3(1.6, 1.4, 4), Color(0.2, 0.25, 0.2), false, 0.0, "metal", 0.5)
    box(h, Vector3(0, 0.2, 3), Vector3(0.3, 0.3, 3), Color(0.2, 0.25, 0.2), false, 0.0, "metal", 0.5)
    blade = Node3D.new()
    blade.position = Vector3(0, 1, 0)
    h.add_child(blade)
    box(blade, Vector3.ZERO, Vector3(10, 0.06, 0.4), Color(0.2, 0.2, 0.2))
    box(blade, Vector3.ZERO, Vector3(0.4, 0.06, 10), Color(0.2, 0.2, 0.2))
    var s = SpotLight3D.new()
    s.rotation_degrees = Vector3(-90, 0, 0)
    s.spot_range = 20.0
    s.spot_angle = 35.0
    s.light_energy = 6.0
    h.add_child(s)

func tick(dt):
    pf_t -= dt
    if pf_t <= 0.0:
        pf_t = 0.5
        var p = g.player.position
        pf = field(cx(p.x), cz(p.z))
    near_d = 99.0
    for z in zs:
        if is_instance_valid(z) and not z.dead and z.state == 2:
            near_d = minf(near_d, z.position.distance_to(g.player.position))
    if blade != null:
        blade.rotate_y(dt * 25.0)
    clean_t -= dt
    if clean_t <= 0.0:
        clean_t = 5.0
        zs = zs.filter(func(z): return is_instance_valid(z))
