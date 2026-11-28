shader_type canvas_item;

// 受击闪白：把画面整体推向纯白，1.0 = 全白剪影，0.0 = 原样（一个像素都不动）。
//
// 为什么不用 modulate：modulate 是乘法，白色乘不出白；要「洗白」只能混色。
//
// 【重要教训，别改回去】Godot 4 canvas_item 的 fragment() 里，COLOR 一进来就
// 已经 = 贴图 × 顶点色（含 modulate）。在这里再 texture(TEXTURE, UV) 采样一次
// 然后相乘，等于把颜色平方（0.8→0.64，0.5→0.25）—— 整个角色变暗、饱和度飙升。
// 所以只对 COLOR.rgb 做混色，绝不重采样。
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);
}
