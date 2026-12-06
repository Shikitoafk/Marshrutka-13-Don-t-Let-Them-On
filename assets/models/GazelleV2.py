"""Build the Gazelle v2 asset from GazelleExterior.blend in Blender."""

from collections import defaultdict
import math
from pathlib import Path
import random

import bmesh
import bpy
from mathutils import Vector


DIRECTORY = Path(bpy.data.filepath).parent
SCALE = 0.28
GEOMETRY = defaultdict(lambda: ([], []))
COLORS = {
    "Lining": (168, 151, 124), "Headliner": (131, 124, 105),
    "Floor": (43, 42, 37), "Grip": (167, 157, 137), "Frame": (72, 63, 55),
    "Textile": (255, 255, 255), "Curtain": (117, 38, 48), "Fringe": (182, 107, 64),
    "SideGlass": (107, 125, 134),
}
# Final chassis-local coordinates. The two gaps on the right are the
# contract doors; their glazing and curtains travel with the original welds.
LEFT = [(-14.21, -10.16), (-9.82, -2.55), (-2.21, 5.63), (5.97, 14.46)]
RIGHT = [(-7.84, 5.84), (10.16, 14.56)]


def length(z):
    if z < -12.03:
        return -12.03 + (z + 12.03) * .79
    if z > 10.15:
        return 10.15 + (z - 10.15) * .88
    return z


def lerp(x, lo, hi, a, b):
    return a + (b-a)*min(1, max(0, (x-lo)/(hi-lo)))


def deform_exterior(obj):
    kind = obj.name.removeprefix("GX_")
    for vertex in obj.data.vertices:
        x, y, z = vertex.co.x / SCALE, vertex.co.z / SCALE, -vertex.co.y / SCALE
        new_x = x * lerp(y, 5.9, 10.4, .966, .905)
        new_y = y + max(0, y - 9.73) * .47
        if kind == "Enamel" and z < -15.64 and y > 4.15:
            # Drop the front lip and converge the upper hood into the fenders.
            nose = lerp(z, -20, -15.64, 1, 0)
            new_y -= .36 * nose * lerp(y, 4.15, 5.4, 0, 1)
            new_x *= 1 - .055 * nose
        if kind == "Bumper" and z < -18.95:
            new_y -= .06
        if abs(x) > 5.85:
            # Retain the reach of the bracket, with a taller glass on both sides.
            new_x = x * .972
            new_y = 8.32 + (y - 8.32) * 1.28
        vertex.co = (new_x*SCALE, -length(z)*SCALE, new_y*SCALE)
    obj.data.update()


def clear_old_window_openings(obj):
    if obj.name not in {"GX_Enamel", "GX_Seals"}:
        return
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    remaining = set(bm.verts)
    removed = []
    while remaining:
        component = [remaining.pop()]
        for vertex in component:
            for edge in vertex.link_edges:
                neighbor = edge.other_vert(vertex)
                if neighbor in remaining:
                    remaining.remove(neighbor)
                    component.append(neighbor)
        points = [v.co / SCALE for v in component]
        x = [abs(v.x) for v in points]
        y = [v.z for v in points]
        z = [-v.y for v in points]
        side = min(x) > 4.9 and min(z) > -14.7 and max(z) < 14.7
        pillar = min(y) > 6 and 9.5 < max(y) < 9.68 and max(z) - min(z) < .35
        gasket = 5.9 < min(y) < 9.7 and max(y) < 9.83 and max(y) - min(y) < .3
        if side and (pillar if obj.name == "GX_Enamel" else gasket):
            removed.extend(component)
    bmesh.ops.delete(bm, geom=removed, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def polygon(kind, vertices, faces):
    points, indices = GEOMETRY[kind]
    offset = len(points)
    points.extend((x*SCALE, -z*SCALE, y*SCALE) for x, y, z in vertices)
    indices.extend(tuple(i+offset for i in face) for face in faces)


def loft(kind, rings):
    n = len(rings[0])
    faces = [tuple(range(n)), tuple(range((len(rings)-1)*n, len(rings)*n))]
    faces.extend((i*n+j, i*n+(j+1)%n, (i+1)*n+(j+1)%n, (i+1)*n+j)
                 for i in range(len(rings)-1) for j in range(n))
    polygon(kind, [point for ring in rings for point in ring], faces)


def box(kind, x, y, z, w, h, d, cut=.08):
    a, b, c = w/2, h/2, d/2
    r = min(cut, a*.48, b*.48)
    outline = [(-a+r,-b),(a-r,-b),(a,-b+r),(a,b-r),(a-r,b),(-a+r,b),(-a,b-r),(-a,-b+r)]
    loft(kind, [[(x+u, y+v, z+dz) for u,v in outline] for dz in (-c,c)])


def rod(kind, start, end, radius=.055, sides=8):
    a, b = Vector(start), Vector(end)
    axis = (b-a).normalized()
    reference = Vector((0,1,0)) if abs(axis.y) < .9 else Vector((1,0,0))
    u = axis.cross(reference).normalized() * radius
    v = axis.cross(u)
    loft(kind, [[p + math.cos(i*math.tau/sides)*u + math.sin(i*math.tau/sides)*v
                 for i in range(sides)] for p in (a,b)])


def seat(x, z, driver=False):
    width = 2.43 if not driver else 2.25
    rear = z + .92
    box("Frame", x, 2.81, z, width-.14, .27, 1.95)
    box("Textile", x, 3.05, z-.02, width, .26, 2.03, .12)
    box("Frame", x, 4.60, rear+.10, width-.09, 2.88, .26, .24)
    box("Textile", x, 4.58, rear-.08, width-.14, 2.79, .34, .23)
    grip = [(x-.71,5.93,rear+.04),(x-.71,6.27,rear+.04),(x-.58,6.38,rear+.04),
            (x+.58,6.38,rear+.04),(x+.71,6.27,rear+.04),(x+.71,5.93,rear+.04)]
    for a,b in zip(grip, grip[1:]):
        rod("Grip",a,b,.064)
    for side in (-1,1):
        rod("Grip",(x+side*.77,2.07,z+.55),(x+side*.82,2.82,z+.49),.082)


def valance(start, end, top, transform, drop=.43):
    steps = max(8, round((end-start)*8))
    for i in range(steps):
        z0, z1 = (start+(end-start)*index/steps for index in (i,i+1))
        def edge(z):
            phase = (z-start)/(end-start)
            tuck = .045*math.cos(phase*math.tau*7)
            hem = top-drop-.095*math.sin(math.pi*phase)
            return tuck, hem
        x0, y0 = edge(z0)
        x1, y1 = edge(z1)
        polygon("Curtain", [transform(x0,top,z0),transform(x1,top,z1),
                            transform(x1+.05,y1,z1),transform(x0+.05,y0,z0)], [(0,1,2,3)])
        if i % 2 == 0:
            p, q = transform(x0+.052,y0,z0), transform(x0+.092,y0-.16-.035*(i%3),z0+.023)
            rod("Fringe",p,q,.027,sides=5)
    rod("Grip", transform(-.02,top+.035,start),transform(-.02,top+.035,end),.036)


def curtain(side, start, end):
    def place(inset, y, z):
        return side * (5.10 - inset), y, z
    valance(start, end, 9.41, place)
    for direction in (-1,1):
        edge = start+.06 if direction == 1 else end-.06
        courses = [(9.42,.67),(8.63,.53),(7.85,.31),(6.79,.52)]
        points = [place(.025 + .085*math.sin(j*2.2), y, edge+direction*(j/6)*width)
                  for y,width in courses for j in range(7)]
        faces = [(row*7+j,row*7+j+1,(row+1)*7+j+1,(row+1)*7+j) for row in range(3) for j in range(6)]
        polygon("Curtain",points,faces)
        rod("Fringe",place(.10,7.87,edge),place(.12,7.82,edge+direction*.31),.043)


def outer_window_panel(kind, side, start, end, bottom, top, width):
    rings = []
    for z in (start, end):
        rings.append([(side * (lerp(y, 6.02, 9.73, 5.43, 5.08) + inset), y, z)
                      for y, inset in ((bottom, 0), (bottom, -width), (top, -width), (top, 0))])
    loft(kind, rings)


def body_sides():
    sections = [
        (-1, -14.71, 15.13, LEFT),
        (1, -14.71, -12.03, []),
        (1, -7.98, 5.98, RIGHT[:1]),
        (1, 10.02, 15.16, RIGHT[1:]),
    ]
    for side, start, end, windows in sections:
        cursor = start
        for lo, hi in windows:
            outer_window_panel("Enamel", side, cursor, lo + .08, 5.95, 9.76, .28)
            outer_window_panel("Enamel", side, lo, hi, 5.95, 6.24, .28)
            outer_window_panel("Enamel", side, lo, hi, 9.38, 9.76, .28)
            outer_window_panel("Seals", side, lo, hi, 6.19, 6.31, .10)
            outer_window_panel("Seals", side, lo, hi, 9.31, 9.43, .10)
            outer_window_panel("Seals", side, lo, lo + .13, 6.25, 9.37, .10)
            outer_window_panel("Seals", side, hi - .13, hi, 6.25, 9.37, .10)
            cursor = hi - .08
        outer_window_panel("Enamel", side, cursor, end, 5.95, 9.76, .28)


def cabin_geometry():
    for z in (-7, -3.5, 0, 3.5, 7, 10.5):
        seat(-3.5,z)
    for z in (-5.5,-2,1.5,5):
        seat(3.5,z)
    seat(-3,-12,driver=True)
    box("Floor", 0, 2.031, 0, 10.55,.062,31.85)
    for x in (-2.11,2.11):
        box("Grip",x,2.072,-.38,.065,.038,28.6,.011)
    for a,b in [(-14.9,15.35)]:
        profile = [(-5.12,9.26),(-4.55,9.61),(-3.65,9.84),(3.65,9.84),
                   (4.55,9.61),(5.12,9.26),(5.15,10.35),(-5.15,10.35)]
        loft("Headliner", [[(x,y,z) for x,y in profile] for z in (-13.22,b)])
        box("Headliner",0,10.71,-14.35,9.22,.24,2.22)
        for side in (-1,1):
            segments = [(a,b)] if side < 0 else [(a,-12.02),(-7.97,5.97),(10.03,b)]
            for lo,hi in segments:
                box("Lining",side*5.12,4.22,(lo+hi)/2,.18,3.89,hi-lo)
                box("Grip",side*5.02,6.15,(lo+hi)/2,.10,.14,hi-lo)
            rod("Grip",(side*2.67,9.40,-10.8),(side*2.67,9.40,13.2),.071)
            for z in (-8,0,7,12.7):
                rod("Grip",(side*2.67,9.40,z),(side*2.67,9.78,z),.065)
    for left,windows in [(-1,LEFT),(1,RIGHT)]:
        for start,end in windows:
            curtain(left,start,end)
            outer_window_panel("SideGlass", left, start + .07, end - .07, 6.24, 9.38, .07)
    for start,end in [(-4.65,-.28),(.28,4.65)]:
        valance(start,end,9.07,lambda inset,y,x:(x,y,14.93-inset))
    box("Lining",0,4.31,15.28,10.25,3.9,.26)
    box("Lining",0,8.0,15.28,.38,3.75,.24)
    box("Lining",0,4.49,-15.35,9.71,1.84,.24)
    rod("Grip",(4.70,2.14,-7.91),(4.70,9.25,-7.91),.091)
    rod("Grip",(4.70,2.14,5.86),(4.70,9.25,5.86),.091)


def textile_maps(material, mesh):
    size = 256
    rng = random.Random(13)
    paint, normal, roughness = [], [], []
    for y in range(size):
        for x in range(size):
            u, v = x/size*math.tau, y/size*math.tau
            a = math.sin(3*u+2*v + .81*math.sin(v*4))
            b = math.cos(3*v-4*u+.55*math.sin(u*5))
            c = math.sin(v*5+u*2)
            shade = (rng.random()-.5)*.065 + (.022 if (x+y)%3 == 0 else -.015)
            if abs(a+.45*b)<.21 and c>-.55:
                color=(.84,.54,.33)
            elif abs(b-.24*a)<.26:
                color=(.54,.38,.35)
            elif c>.42 and a>0:
                color=(.56,.27,.17)
            else:
                color=(.30,.133,.115)
            paint.extend((*[max(0,min(1,val+shade)) for val in color],1))
            normal.extend((.5 + shade*.32, .5 + shade*.32,1,1))
            roughness.extend((.91 + shade,.91 + shade,.91 + shade,1))
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    for name,pixels,channel in [("Upholstery",paint,"Base Color"),("WeaveNormal",normal,"Normal"),("WeaveRoughness",roughness,"Roughness")]:
        image = bpy.data.images.new(name,width=size,height=size,alpha=True)
        if channel != "Base Color":
            image.colorspace_settings.name = "Non-Color"
        image.pixels.foreach_set(pixels)
        image.pack()
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image
        if channel == "Normal":
            mapping = nodes.new("ShaderNodeNormalMap")
            links.new(texture.outputs["Color"],mapping.inputs["Color"])
            links.new(mapping.outputs["Normal"],shader.inputs["Normal"])
        else:
            links.new(texture.outputs["Color"],shader.inputs[channel])
    uv = mesh.uv_layers.new(name="Fabric")
    for face in mesh.polygons:
        for index in face.loop_indices:
            x, z, y = mesh.vertices[mesh.loops[index].vertex_index].co / SCALE
            uv.data[index].uv = (x/2.25, (y if abs(face.normal.y) > .5 else z)/2.25)


def enamel_maps(obj):
    mesh = obj.data
    for layer in list(mesh.uv_layers):
        mesh.uv_layers.remove(layer)
    uv = mesh.uv_layers.new(name="Enamel")
    for face in mesh.polygons:
        for index in face.loop_indices:
            x, z, y = mesh.vertices[mesh.loops[index].vertex_index].co / SCALE
            across = -z if abs(face.normal.x) > .58 else x * 2.7
            uv.data[index].uv = ((across + 19.2) / 39, (y - 2.5) / 10.4)

    material = mesh.materials[0]
    nodes = material.node_tree.nodes
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Metallic"].default_value = 0
    material.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    material.diffuse_color = (.83, .62, .21, 1)
    paint, roughness = [], []
    rng = random.Random(13)
    size = 256
    for y in range(size):
        ground = max(0., 1 - y / 68)
        for x in range(size):
            fine = (rng.random() - .5) * .012
            mottling = (math.sin(x * .11 + y * .16) + math.cos(x * .17 - y * .055)) * .003
            grime = ground * (0.046 + rng.random() * .018)
            paint.extend((.84 + fine - grime, .64 + fine + mottling - grime,
                          .205 + fine + grime * .23, 1))
            gloss = .34 + ground * .17 + fine
            roughness.extend((gloss, gloss, gloss, 1))

    for name, pixels, channel in [("YellowEnamel", paint, "Base Color"), ("EnamelRoughness", roughness, "Roughness")]:
        img = bpy.data.images.new(name, width=size, height=size, alpha=True)
        if channel == "Roughness":
            img.colorspace_settings.name = "Non-Color"
        img.pixels.foreach_set(pixels)
        img.pack()
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = img
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs[channel])


def material_mesh(name, vertices, faces, collection):
    mesh = bpy.data.meshes.new("GX_" + name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(mesh.name, mesh)
    collection.objects.link(obj)
    source = collection.objects.get("GX_" + name)
    if name in {"Enamel", "Seals"} and source:
        mesh.materials.append(source.data.materials[0])
        bpy.ops.object.select_all(action="DESELECT")
        source.select_set(True)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = source
        bpy.ops.object.join()
        return source
    material = bpy.data.materials.new(mesh.name)
    material.use_nodes = True
    shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    rgb = [value/255 for value in COLORS[name]]
    shader.inputs["Base Color"].default_value = (*[v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in rgb],1)
    shader.inputs["Roughness"].default_value = .42 if name == "Grip" else .78
    material.diffuse_color = (*rgb,1)
    mesh.materials.append(material)
    if name == "Textile":
        textile_maps(material,mesh)
    if name == "Curtain":
        thickness = obj.modifiers.new("Cloth thickness", "SOLIDIFY")
        thickness.thickness = .025*SCALE
    return obj


scene = bpy.context.scene
collection = bpy.data.collections.new("Gazelle v2")
scene.collection.children.link(collection)
for obj in list(bpy.data.objects):
    if obj.type == "MESH" and obj.name.startswith("GX_"):
        deform_exterior(obj)
        clear_old_window_openings(obj)
        if collection not in obj.users_collection:
            collection.objects.link(obj)
    else:
        bpy.data.objects.remove(obj,do_unlink=True)
body_sides()
cabin_geometry()
for name,(vertices,faces) in GEOMETRY.items():
    material_mesh(name,vertices,faces,collection)
enamel_maps(collection.objects["GX_Enamel"])
bumper = collection.objects["GX_Bumper"].data.materials[0]
bumper.node_tree.nodes.clear()
output = bumper.node_tree.nodes.new("ShaderNodeOutputMaterial")
shader = bumper.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
shader.inputs["Base Color"].default_value = (.128, .141, .154, 1)
shader.inputs["Roughness"].default_value = .64
bumper.node_tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
bumper.diffuse_color = (.393, .412, .429, 1)
for obj in collection.objects:
    obj.select_set(True)
    obj.data.calc_loop_triangles()
    print(obj.name,len(obj.data.loop_triangles))
bpy.ops.wm.save_as_mainfile(filepath=str(DIRECTORY/"GazelleV2.blend"),copy=True,compress=True)
bpy.ops.export_scene.gltf(filepath=str(DIRECTORY/"GazelleV2.glb"),export_format="GLB",use_selection=True,export_apply=True)
