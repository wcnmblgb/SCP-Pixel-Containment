class_name ShadowHelper
extends RefCounted
## 生成柔和椭圆投影：给角色与实体制造伪 3D 的落地阴影


static func ellipse(width: int, height: int, alpha: float) -> ImageTexture:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var cx := width * 0.5
	var cy := height * 0.5
	for y in height:
		for x in width:
			var nx := (x + 0.5 - cx) / (width * 0.5)
			var ny := (y + 0.5 - cy) / (height * 0.5)
			var dist := nx * nx + ny * ny
			if dist < 1.0:
				var a := alpha * pow(1.0 - dist, 0.85)
				image.set_pixel(x, y, Color(0, 0, 0, a))
	return ImageTexture.create_from_image(image)
