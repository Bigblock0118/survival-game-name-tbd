extends SceneTree

var img := Image.create(320, 320, false, Image.FORMAT_RGBA8)
var centre := Vector2.ZERO

func project(p: Vector3) -> Vector2:
	return centre + Vector2(p.z * 1000.0 - p.x * 510.0, -p.y * 1070.0 + p.x * 310.0 + p.z * 160.0)

func face(p: Vector3, u: Vector3, v: Vector3, col: Color, strength := 0.0, height := 0.0) -> void:
	var a := project(p)
	var b := project(p+u) - a
	var c := project(p+v) - a
	var inv := Transform2D(b,c,a).affine_inverse()
	var rect := Rect2(a,Vector2.ZERO).expand(a+b).expand(a+c).expand(a+b+c)
	for y in range(floori(rect.position.y),ceili(rect.end.y)):
		for x in range(floori(rect.position.x),ceili(rect.end.x)):
			var q := inv * Vector2(x+0.5,y+0.5)
			if q.x >= 0 and q.y >= 0 and q.x < 1 and q.y < 1:
				var tone := col
				if strength > 0.0:
					var point := p + u*snappedf(q.x,0.25) + v*snappedf(q.y,0.25)
					var d := Vector2((point.z+0.007)*0.82,point.y-height*0.96).length()
					var phase := fposmod(d,0.027)/0.027
					if phase < 0.16:
						tone = tone.lightened(strength)
					elif phase < 0.31:
						tone = tone.darkened(0.29)
				img.set_pixel(x,y,tone)

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/voxel_items.json"))
	for key in VoxelItems.RIPPLES:
		var boxes: Array = data[key]
		var h := 0.0
		var vox := []
		for b in boxes:
			h = maxf(h,b[4])
			for x in roundi((b[3]-b[0])/0.012):
				for y in roundi((b[4]-b[1])/0.012):
					for z in roundi((b[5]-b[2])/0.012):
						var p := Vector3(b[0],b[1],b[2]) + Vector3(x,y,z)*0.012
						vox.append([p,Color8(b[6],b[7],b[8]),p.dot(Vector3(1,0.36,0.51))])
		vox.sort_custom(func(a,b): return a[2]<b[2])
		centre = Vector2(160,160+h*535)
		img.fill(Color.TRANSPARENT)
		for cell in vox:
			var p: Vector3 = cell[0]
			var col: Color = cell[1]
			var x := Vector3.RIGHT * 0.012
			var y := Vector3.UP * 0.012
			var z := Vector3.BACK * 0.012
			face(p+z,x,y,col.darkened(0.32))
			face(p+y,x,z,col.lightened(0.12))
			face(p+x,y,z,col,VoxelItems.RIPPLES[key] if p.x > 0.012 else 0.0,h)
		var crop := img.get_region(img.get_used_rect())
		var scale := 56.0 / maxi(crop.get_width(),crop.get_height())
		crop.resize(roundi(crop.get_width()*scale),roundi(crop.get_height()*scale),Image.INTERPOLATE_LANCZOS)
		var icon := Image.create(64,64,false,Image.FORMAT_RGBA8)
		icon.blit_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),(Vector2i(64,64)-crop.get_size())/2)
		if icon.save_png("res://assets/textures/items/"+key+".png") != OK:
			quit(1)
			return
	quit()
