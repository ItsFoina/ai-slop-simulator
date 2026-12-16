import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

EXPORT_DIR = os.path.abspath(r"d:\roblox\assets\models")
PREVIEW_PATH = os.path.abspath(
    r"C:\Users\ADVAN\.gemini\antigravity\brain\85942ca8-1954-4049-8295-9e1839c24907\vga_batch1_preview.png"
)
TRI_BUDGET = 600


def hex_to_rgba(hex_str: str):
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    # Convert sRGB to linear for Blender color sockets
    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (to_lin(r), to_lin(g), to_lin(b), 1.0)


def make_mat(name: str, hex_color: str, metallic: float = 0.0, roughness: float = 0.45, emission_strength: float = 0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = hex_to_rgba(hex_color)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def init_materials():
    return {
        "pcb_green": make_mat("PCB_Green", "#2D5A36", 0.05, 0.55),
        "pcb_dark": make_mat("PCB_Dark", "#141923", 0.05, 0.55),
        "slate_dark": make_mat("Slate_Dark", "#1E2636", 0.15, 0.42),
        "slate_mid": make_mat("Slate_Mid", "#2B364C", 0.20, 0.40),
        "steel": make_mat("Steel_Matte", "#94A3B8", 0.85, 0.32),
        "alu": make_mat("Aluminum", "#B8C4D4", 0.80, 0.35),
        "copper": make_mat("Copper", "#D97736", 0.85, 0.28),
        "gold_pcie": make_mat("Gold_PCIe", "#D4AF37", 0.90, 0.25),
        "gold_trim": make_mat("Gold_Trim", "#FFD147", 0.90, 0.24),
        "pearl": make_mat("Pearl_Frame", "#E2E8F0", 0.15, 0.32),
        "fan_dark": make_mat("Fan_Dark", "#0F172A", 0.10, 0.48),
        "neon_cyan": make_mat("Neon_Cyan", "#38E8FF", 0.0, 0.20, 4.5),
        "neon_purple": make_mat("Neon_Purple", "#A855F7", 0.0, 0.20, 4.5),
        "neon_pink": make_mat("Neon_Pink", "#FF4FD8", 0.0, 0.20, 4.5),
        "neon_green": make_mat("Neon_Green", "#39FF88", 0.0, 0.20, 4.5),
        "neon_gold": make_mat("Neon_Gold", "#FFD147", 0.0, 0.20, 4.0),
    }


def add_box(bm: bmesh.types.BMesh, center, size, mat_index: int, rot_euler=(0.0, 0.0, 0.0), chamfer: float = 0.0):
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    trans = Matrix.Translation(Vector(center))
    scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0)
    verts = ret["verts"]
    for v in verts:
        v.co = scale @ v.co
    if chamfer > 0.0:
        edges = list({e for v in verts if v.is_valid for e in v.link_edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=chamfer, segments=1, affect="EDGES", clamp_overlap=True)
        all_v = [v for v in (set(verts) | set(bev["verts"])) if v.is_valid]
    else:
        all_v = [v for v in verts if v.is_valid]
    all_f = {f for v in all_v for f in v.link_faces}
    for v in all_v:
        v.co = trans @ (rot @ v.co)
    for f in all_f:
        f.material_index = mat_index


def add_fan(bm: bmesh.types.BMesh, center, radius: float, depth: float, mat_ring: int, mat_hub: int, mat_blade: int, mat_well: int):
    cx, cy, cz = center
    rot_x = Matrix.Rotation(math.pi / 2.0, 4, "X")

    # Outer glowing neon rim disc
    ret_ring = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=8,
        radius1=radius, radius2=radius, depth=depth
    )
    t_ring = Matrix.Translation(Vector((cx, cy, cz)))
    for v in ret_ring["verts"]:
        v.co = t_ring @ (rot_x @ v.co)
        for f in v.link_faces:
            f.material_index = mat_ring

    # Inner dark fan well disc slightly forward so only a crisp outer neon ring shows
    ret_well = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=8,
        radius1=radius * 0.82, radius2=radius * 0.82, depth=depth * 0.7
    )
    t_well = Matrix.Translation(Vector((cx, cy - depth * 0.25, cz)))
    for v in ret_well["verts"]:
        v.co = t_well @ (rot_x @ v.co)
        for f in v.link_faces:
            f.material_index = mat_well

    # 3 visible fan blades in front of dark well
    for k in range(3):
        ang = k * (math.pi / 3.0) + 0.35
        add_box(
            bm,
            center=(cx, cy - depth * 0.62, cz),
            size=(radius * 1.48, depth * 0.22, radius * 0.20),
            mat_index=mat_blade,
            rot_euler=(0.0, ang, 0.0),
            chamfer=0.0,
        )

    # Center hub cap in front of blades
    ret_hub = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=8,
        radius1=radius * 0.28, radius2=radius * 0.24, depth=depth * 0.45
    )
    t_hub = Matrix.Translation(Vector((cx, cy - depth * 0.72, cz)))
    for v in ret_hub["verts"]:
        v.co = t_hub @ (rot_x @ v.co)
        for f in v.link_faces:
            f.material_index = mat_hub


def build_mesh_obj(name: str, mats_list, builder_fn, collection):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    for m in mats_list:
        obj.data.materials.append(m)

    bm = bmesh.new()
    mat_idx = {m.name: i for i, m in enumerate(mats_list)}
    builder_fn(bm, mat_idx)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    tri_count = sum(max(1, len(p.vertices) - 2) for p in mesh.polygons)
    return obj, tri_count


def build_vga_budget(bm: bmesh.types.BMesh, m):
    # T1 TrashGPU Refurbished: 1.05 x 0.24 x 0.48 stud
    add_box(bm, (0.0, 0.02, 0.25), (0.98, 0.03, 0.40), m["PCB_Green"])
    # PCIe fingers bottom
    add_box(bm, (-0.08, 0.02, 0.03), (0.50, 0.025, 0.05), m["Gold_PCIe"])
    # L-bracket steel (-X end)
    add_box(bm, (-0.50, 0.0, 0.24), (0.03, 0.16, 0.46), m["Steel_Matte"])
    add_box(bm, (-0.54, 0.0, 0.46), (0.08, 0.16, 0.025), m["Steel_Matte"])
    # Aluminum heatsink block + 5 fins
    add_box(bm, (0.04, -0.03, 0.25), (0.44, 0.07, 0.30), m["Aluminum"])
    for i in range(5):
        z_pos = 0.14 + i * 0.055
        add_box(bm, (0.04, -0.075, z_pos), (0.42, 0.04, 0.02), m["Steel_Matte"])
    # Exposed small capacitors
    for cx in (-0.32, -0.24, 0.36):
        add_box(bm, (cx, -0.02, 0.34), (0.045, 0.045, 0.045), m["Copper"])


def build_vga_t7(bm: bmesh.types.BMesh, m):
    # T7 SlopTX 3050 Budget: 1.42 x 0.24 x 0.48 stud
    # Dark PCB + backplate
    add_box(bm, (0.02, 0.05, 0.26), (1.34, 0.03, 0.40), m["PCB_Dark"])
    add_box(bm, (0.02, 0.085, 0.26), (1.34, 0.03, 0.40), m["Slate_Mid"], chamfer=0.01)
    # PCIe gold connector + steel I/O bracket
    add_box(bm, (-0.18, 0.05, 0.035), (0.56, 0.025, 0.05), m["Gold_PCIe"])
    add_box(bm, (-0.67, 0.0, 0.25), (0.035, 0.20, 0.47), m["Steel_Matte"])
    add_box(bm, (-0.71, 0.0, 0.47), (0.08, 0.20, 0.025), m["Steel_Matte"])
    # Main chamfered 45-degree shroud
    add_box(bm, (0.02, -0.03, 0.26), (1.36, 0.15, 0.42), m["Slate_Dark"], chamfer=0.035)
    # Dual fans
    for fx in (-0.30, 0.34):
        add_fan(bm, (fx, -0.102, 0.26), 0.165, 0.03, m["Neon_Cyan"], m["Slate_Mid"], m["Steel_Matte"], m["Fan_Dark"])
    # Diagonal neon accents + top purple edge bar
    add_box(bm, (0.02, -0.114, 0.26), (0.24, 0.02, 0.028), m["Neon_Purple"], rot_euler=(0.0, 0.68, 0.0))
    add_box(bm, (0.02, -0.114, 0.26), (0.24, 0.02, 0.028), m["Neon_Cyan"], rot_euler=(0.0, -0.68, 0.0))
    add_box(bm, (0.12, -0.02, 0.475), (0.92, 0.04, 0.025), m["Neon_Purple"])


def build_vga_t15(bm: bmesh.types.BMesh, m):
    # T15 SlopGod RTX Celestial: 1.64 x 0.28 x 0.52 stud
    # Core dark slate + pearl chamfered outer shell
    add_box(bm, (0.02, 0.04, 0.28), (1.56, 0.12, 0.44), m["Slate_Dark"], chamfer=0.02)
    add_box(bm, (0.02, -0.03, 0.28), (1.58, 0.14, 0.46), m["Pearl_Frame"], chamfer=0.04)
    # Dark recessed central shroud band for fan contrast
    add_box(bm, (0.02, -0.095, 0.28), (1.44, 0.025, 0.34), m["Slate_Dark"])
    # PCIe gold fingers + I/O bracket
    add_box(bm, (-0.24, 0.05, 0.035), (0.58, 0.025, 0.05), m["Gold_PCIe"])
    add_box(bm, (-0.79, 0.0, 0.27), (0.035, 0.22, 0.50), m["Steel_Matte"])
    add_box(bm, (-0.83, 0.0, 0.51), (0.08, 0.22, 0.025), m["Steel_Matte"])
    # Brushed gold accent plates (top & bottom rail trim)
    add_box(bm, (0.02, -0.02, 0.505), (1.42, 0.17, 0.032), m["Gold_Trim"])
    add_box(bm, (0.02, -0.02, 0.06), (1.42, 0.17, 0.032), m["Gold_Trim"])
    # 3 rainbow fans
    fan_rings = [m["Neon_Cyan"], m["Neon_Pink"], m["Neon_Green"]]
    for idx, fx in enumerate((-0.44, 0.02, 0.48)):
        add_fan(bm, (fx, -0.108, 0.28), 0.15, 0.03, fan_rings[idx], m["Gold_Trim"], m["Slate_Mid"], m["Fan_Dark"])
    # Top segmented rainbow lightbar
    rainbow = [m["Neon_Cyan"], m["Neon_Green"], m["Neon_Gold"], m["Neon_Pink"]]
    for i, mat_i in enumerate(rainbow):
        rx = -0.36 + i * 0.26
        add_box(bm, (rx, -0.03, 0.53), (0.23, 0.05, 0.022), mat_i)


def setup_studio_scene_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 480
    scene.render.filepath = PREVIEW_PATH

    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = hex_to_rgba("#E8EEF5")
    bg.inputs["Strength"].default_value = 1.15

    # Floor plane
    bpy.ops.mesh.primitive_plane_add(size=18.0, location=(0.0, 0.0, -0.02))
    floor = bpy.context.active_object
    floor.data.materials.append(make_mat("Studio_Floor", "#DCE5F0", 0.0, 0.65))

    # 3-point bright studio lights
    def add_light(name, ltype, loc, rot_deg, energy, size=3.0):
        ldata = bpy.data.lights.new(name=name, type=ltype)
        ldata.energy = energy
        if ltype == "AREA":
            ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = Vector(loc)
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)

    add_light("KeyLight", "AREA", (-2.5, -4.5, 3.8), (58, 0, -28), 320.0, 4.0)
    add_light("FillLight", "AREA", (3.8, -3.5, 2.5), (65, 0, 42), 180.0, 4.5)
    add_light("RimLight", "AREA", (0.0, 4.0, 3.0), (120, 0, 180), 220.0, 5.0)

    # Camera framing all 3 models side-by-side cleanly
    cam_data = bpy.data.cameras.new("StudioCam")
    cam_data.lens = 40.0
    cam_obj = bpy.data.objects.new("StudioCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector((0.25, -6.10, 1.95))
    direction = Vector((0.10, 0.0, 0.26)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(EXPORT_DIR, exist_ok=True)
    mats = init_materials()
    mats_list = list(mats.values())

    specs = [
        ("vga_budget", -1.65, build_vga_budget),
        ("vga_t7", 0.0, build_vga_t7),
        ("vga_t15", 1.85, build_vga_t15),
    ]

    created_objs = []
    for item_id, preview_x, fn in specs:
        col = bpy.data.collections.new(item_id)
        bpy.context.scene.collection.children.link(col)
        obj, tris = build_mesh_obj(item_id, mats_list, fn, col)
        assert tris < TRI_BUDGET, f"{item_id} exceeded budget: {tris} >= {TRI_BUDGET}"

        # Export centered at (0,0,0) before offsetting for studio preview
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        glb_path = os.path.join(EXPORT_DIR, f"{item_id}.glb")
        bpy.ops.export_scene.gltf(
            filepath=glb_path,
            export_format="GLB",
            use_selection=True,
            export_apply=True,
        )
        size_bytes = os.path.getsize(glb_path)
        print(f"EXPORTED_VGA: {item_id}.glb tris={tris} bytes={size_bytes}")

        obj.location = Vector((preview_x, 0.0, 0.0))
        obj.rotation_euler = (0.0, 0.0, math.radians(-22))
        created_objs.append(obj)

    setup_studio_scene_and_render()
    print("PREVIEW_RENDERED:", PREVIEW_PATH, os.path.getsize(PREVIEW_PATH))


if __name__ == "__main__":
    main()
