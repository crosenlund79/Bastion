extends GutTest
## Operation 002 #008: refined near-LOD voxel models (VoxelRefine), the mesher's
## refined-grid UVs, the background model cache and the LOD swap on EntityView.


func _box(n: int) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(n, n, n), 0.1)
	g.box(Vector3i(0, 0, 0), Vector3i(n - 1, n - 1, n - 1), VoxelMat.PAINT_A, Color(1, 1, 1))
	return g


func test_refine_doubles_resolution_within_the_original_volume() -> void:
	var g := _box(4)
	g.box(Vector3i(1, 4, 1), Vector3i(1, 6, 1), VoxelMat.SOLID, Color(0.3, 0.3, 0.3)) # out of bounds y>3 ignored
	var r := VoxelRefine.refine(g)
	assert_eq(r.inner(), Vector3i(8, 8, 8))
	assert_almost_eq(r.vs, 0.05, 0.0001)
	# Same placement: the refined grid covers the same box in model space.
	assert_almost_eq((r.origin + Vector3.ONE * r.vs).distance_to(g.origin + Vector3.ONE * g.vs), 0.0, 0.0001)
	# Every refined voxel lies inside a solid original voxel.
	for y in 8:
		for z in 8:
			for x in 8:
				if r.get_m(x, y, z) != 0:
					assert_ne(g.get_m(x / 2, y / 2, z / 2), 0)


func test_convex_top_and_vertical_edges_are_bevelled_but_bottom_edges_stay_square() -> void:
	var r := VoxelRefine.refine(_box(4))
	assert_eq(r.get_m(7, 7, 3), 0, "top edge along z bevelled")
	assert_eq(r.get_m(3, 7, 7), 0, "top edge along x bevelled")
	assert_eq(r.get_m(7, 3, 7), 0, "vertical edge bevelled")
	assert_ne(r.get_m(7, 0, 3), 0, "bottom edge kept: models sit on the ground")
	assert_ne(r.get_m(3, 7, 3), 0, "flat top face kept")
	assert_ne(r.get_m(6, 6, 6), 0, "inner voxels kept")


func test_thin_parts_and_lights_are_not_eroded() -> void:
	var g := VoxelGrid.new(Vector3i(5, 6, 5), 0.1)
	g.box(Vector3i(2, 0, 2), Vector3i(2, 5, 2), VoxelMat.METAL, Color(0.3, 0.3, 0.3)) # antenna, 1 voxel thick
	var r := VoxelRefine.refine(g)
	var n := 0
	for y in 12:
		for z in 10:
			for x in 10:
				if r.get_m(x, y, z) != 0:
					n += 1
	assert_eq(n, 6 * 8, "a one-voxel rod keeps all its refined voxels")
	var b := _box(3)
	b.set_v(2, 2, 2, VoxelMat.GLOW, Color(1, 1, 1))
	var rb := VoxelRefine.refine(b)
	assert_eq(rb.get_m(5, 5, 5), VoxelMat.GLOW, "lamps are not bevelled away")


func test_tracks_get_treads_on_running_surfaces() -> void:
	var g := VoxelGrid.new(Vector3i(6, 2, 2), 0.1)
	g.box(Vector3i(0, 0, 0), Vector3i(5, 1, 1), VoxelMat.TRACK, Color(0.2, 0.2, 0.2))
	var r := VoxelRefine.refine(g)
	# The top layer alternates link / gap along the run; the layer below is solid.
	assert_ne(r.get_m(4, 3, 1), 0)
	assert_eq(r.get_m(5, 3, 1), 0)
	assert_ne(r.get_m(5, 2, 1), 0)


func test_mesher_keeps_bevel_uvs_on_the_original_voxel_scale() -> void:
	var g := _box(2)
	var a := VoxelMesher.build_arrays(VoxelRefine.refine(g), Vector3.ZERO, 0.0, VoxelRefine.SUB)
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var has_half := false
	for v in uv2:
		assert_true(v.x >= 0.0 and v.x <= 1.0 and v.y >= 0.0 and v.y <= 1.0)
		if is_equal_approx(v.x, 0.5) or is_equal_approx(v.y, 0.5):
			has_half = true
	assert_true(has_half, "refined faces map to halves of the original voxel face")


func test_near_lod_meshes_match_the_far_parts_and_bounds() -> void:
	var lo := ModelCache.parts("heavy_tank")
	var hi := ModelCache.hi_parts_now("heavy_tank")
	for k in ["body", "turret"]:
		assert_true(hi.has(k), k)
		var la: AABB = (lo[k] as Mesh).get_aabb()
		var ha: AABB = (hi[k] as Mesh).get_aabb()
		assert_almost_eq(la.position.distance_to(ha.position), 0.0, 0.07, k + " position")
		assert_almost_eq(la.size.distance_to(ha.size), 0.0, 0.1, k + " size")
	var tl: int = (lo.body as ArrayMesh).surface_get_array_index_len(0)
	var th: int = (hi.body as ArrayMesh).surface_get_array_index_len(0)
	assert_between(float(th) / tl, 2.5, 6.0, "about 4x the triangles of the far mesh")
	assert_true(ModelCache.hi_parts("rock_a").is_empty(), "props have no near LOD")


func test_entity_view_swaps_lod_meshes_without_adding_nodes() -> void:
	ModelCache.hi_parts_now("light_tank")
	var v := EntityView.make_model("light_tank", 0)
	add_child_autofree(v)
	var nodes := v.get_child_count()
	var far_mesh: Mesh = v.body.mesh
	v.set_detail(true)
	assert_true(v.detail)
	assert_ne(v.body.mesh, far_mesh)
	assert_eq(v.body.mesh, ModelCache.hi_parts("light_tank").body)
	assert_eq(v.get_child_count(), nodes)
	v.set_detail(false)
	assert_eq(v.body.mesh, far_mesh)
