shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform sampler2D sprite_texture : source_color, filter_nearest, repeat_disable;
uniform float layer_depth = 0.0;
uniform bool is_hovered = false;

void vertex() {
    // Keep every layer facing the same camera, with a small separation toward
    // the viewer. Never write transparent sprite depth over another layer.
    vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
    vec3 world_pos = MODEL_MATRIX[3].xyz
        + normalize(INV_VIEW_MATRIX[0].xyz) * VERTEX.x * scale.x
        + normalize(INV_VIEW_MATRIX[1].xyz) * VERTEX.y * scale.y
        + normalize(INV_VIEW_MATRIX[2].xyz) * layer_depth;
    POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
    vec4 color = texture(sprite_texture, UV);
    ALBEDO = color.rgb;
    ALPHA = color.a;
}
