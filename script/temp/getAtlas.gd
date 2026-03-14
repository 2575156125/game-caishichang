extends Node

# 图集文件路径（根据你的实际路径修改）
const ATLAS_FILE_PATH  = "res://arts/tex.atlas"
const TEXTURE_FILE_PATH  = "res://arts/tex.png"
# 子纹理保存目录（会自动为每个子纹理生成.tres文件）
const OUTPUT_ATLAS_PATH  = "res://arts/tex"

func _ready():
	# 1. 加载主纹理（tex.png）	
	var main_texture = load(TEXTURE_FILE_PATH)
	if not main_texture:
		printerr("❌ 无法加载纹理文件：", TEXTURE_FILE_PATH)
		printerr("   请检查文件路径是否正确，或文件是否损坏")
		return

	# 2. 读取并解析atlas文件（tex.atlas）
	var atlas_data = _parse_atlas_file(ATLAS_FILE_PATH)
	if atlas_data.empty():
		printerr("❌ 未解析到任何子纹理数据，请检查tex.atlas文件格式")
		return

	# 3. 创建TextureAtlas并添加子纹理
	var texture_atlas = AtlasTexture.new()
	texture_atlas.texture = main_texture  # 关联主纹理

	for sub_name in atlas_data:
		var rect = atlas_data[sub_name]
		# 创建子纹理区域
		var region = AtlasTexture.new()
		region.name = sub_name  # 子纹理名称（如frame1）
		region.rect = rect      # 子纹理坐标和尺寸
		texture_atlas.regions.append(region)
		print("✅ 已添加子纹理：", sub_name, " | 区域：", rect)

	# 4. 保存生成的TextureAtlas资源
	var save_result = ResourceSaver.save(texture_atlas, OUTPUT_ATLAS_PATH)
	if save_result == OK:
		print("\n🎉 纹理图集生成成功！保存路径：", OUTPUT_ATLAS_PATH)
		print("   可在FileSystem面板中找到该文件，直接使用分割后的子纹理")
	else:
		printerr("❌ 纹理图集保存失败！错误码：", save_result)

# 辅助函数：解析atlas文件，返回 {子纹理名称: Rect2} 格式的字典
func _parse_atlas_file(file_path: String) -> Dictionary:
	var result = {}
	var file = FileAccess.open(file_path, FileAccess.READ)
	
	if not file:
		printerr("❌ 无法打开atlas文件：", file_path)
		printerr("   请检查文件路径是否正确，或文件是否存在")
		return result

	# 读取所有行并关闭文件
	var all_text = file.get_as_text()
	file.close()
	var lines = all_text.split("\n")

	# 解析每行数据
	var current_sub_name = ""
	var current_rect = Rect2()
	for line in lines:
		var trimmed_line = line.strip_edges()
		# 跳过空行、注释行
		if trimmed_line.empty() or trimmed_line.begins_with("#"):
			continue

		# 匹配子纹理名称（无冒号的行，如frame1）
		if not trimmed_line.contains(":"):
			# 保存上一个解析完成的子纹理
			if current_sub_name != "" and not current_rect.size.is_zero():
				result[current_sub_name] = current_rect
			# 开始解析新的子纹理
			current_sub_name = trimmed_line
			current_rect = Rect2()  # 重置坐标
		else:
			# 解析x/y/width/height（如x: 0 → key=x, value=0）
			var parts = trimmed_line.split(":", 2)
			if parts.size() < 2:
				continue
			var key = parts[0].strip_edges()
			var value = int(parts[1].strip_edges())

			match key:
				"x": current_rect.position.x = value
				"y": current_rect.position.y = value
				"width": current_rect.size.x = value
				"height": current_rect.size.y = value

	# 保存最后一个子纹理
	if current_sub_name != "" and not current_rect.size.is_zero():
		result[current_sub_name] = current_rect

	return result
