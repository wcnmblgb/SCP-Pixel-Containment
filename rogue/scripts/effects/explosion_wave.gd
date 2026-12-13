extends Node2D
## 苦力怕爆炸视觉冲击波（动态扩散圆圈与红色预警外环，结束后自动释放）

var max_radius: float = 56.0
var fill_color: Color = Color(1.0, 0.72, 0.25)
var edge_color: Color = Color(1.0, 0.35, 0.1)
var _timer: float = 0.0
var _duration: float = 0.35


func setup(radius: float, fill_col: Color = Color(1.0, 0.72, 0.25), edge_col: Color = Color(1.0, 0.35, 0.1)) -> void:
	max_radius = radius
	fill_color = fill_col
	edge_color = edge_col


func _process(delta: float) -> void:
	_timer += delta
	queue_redraw()
	if _timer >= _duration:
		queue_free()


func _draw() -> void:
	var t: float = clampf(_timer / _duration, 0.0, 1.0)
	var r: float = max_radius * lerpf(0.25, 1.05, t)
	var alpha: float = 1.0 - t
	draw_circle(Vector2.ZERO, r, Color(fill_color.r, fill_color.g, fill_color.b, 0.45 * alpha))
	draw_circle(Vector2.ZERO, r * 0.55, Color(1.0, 0.95, 0.75, 0.55 * alpha))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(edge_color.r, edge_color.g, edge_color.b, 0.9 * alpha), 3.0)
