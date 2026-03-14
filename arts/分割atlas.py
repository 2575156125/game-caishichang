import os
from PIL import Image

# 简化的atlas解析（只提取xy和size）
def parse_atlas_simple(atlas_path):
    sprites = []
    current_name = None
    current_xy = (0, 0)
    current_size = (0, 0)
    
    with open(atlas_path, 'r', encoding='utf-8') as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            # 匹配精灵名称
            if ':' not in line and not line.startswith(('size:', 'format:', 'filter:', 'repeat:', 'tex.png')):
                if current_name and current_size[0] > 0 and current_size[1] > 0:
                    sprites.append((current_name, current_xy, current_size))
                current_name = line
                current_xy = (0, 0)
                current_size = (0, 0)
            # 匹配xy
            elif line.startswith('xy:'):
                try:
                    current_xy = tuple(map(int, line.split(':', 1)[1].strip().split(',')))
                except:
                    pass
            # 匹配size
            elif line.startswith('size:'):
                try:
                    current_size = tuple(map(int, line.split(':', 1)[1].strip().split(',')))
                except:
                    pass
        # 添加最后一个精灵
        if current_name and current_size[0] > 0 and current_size[1] > 0:
            sprites.append((current_name, current_xy, current_size))
    
    return sprites

# 快速分割
def quick_split():
    image_path = "tex.png"
    atlas_path = "tex.atlas"
    output_dir = "sprites_quick"
    
    if not os.path.exists(output_dir):
        os.makedirs(output_dir)
    
    if not os.path.exists(image_path) or not os.path.exists(atlas_path):
        print("文件不存在！请确保tex.png和tex.atlas在同一目录")
        return
    
    sprites = parse_atlas_simple(atlas_path)
    print(f"找到 {len(sprites)} 个有效精灵")
    
    with Image.open(image_path) as img:
        for i, (name, xy, size) in enumerate(sprites):
            x, y = xy
            w, h = size
            safe_name = name.replace('/', '_').replace('\\', '_').replace(':', '_')
            output_path = os.path.join(output_dir, f"{i:03d}_{safe_name}.png")
            try:
                img.crop((x, y, x+w, y+h)).save(output_path)
                if (i+1) % 50 == 0:
                    print(f"已保存 {i+1} 个")
            except:
                print(f"跳过无效资源: {name}")

if __name__ == "__main__":
    quick_split()
    print("分割完成！")