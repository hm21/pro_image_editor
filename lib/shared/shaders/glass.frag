#include <flutter/runtime_effect.glsl>

/// Shows the picture beneath a text through glass in the shape of its
/// letters, as `pro_video_editor` renders a `LayerGlass`: keep the two in
/// step.
///
/// The map tells where the glass is and how thick it is: red covers it, green
/// is its height. Light bends where the height falls off, so a pixel shows the
/// picture from further up the slope, the more the steeper it is. The slope is
/// read from the map in screen space, so a turned, flipped or scaled layer
/// bends the right way on its own.

uniform vec2 u_size;        // The size of the input texture.
uniform vec2 u_target_size; // The size of the screen, or of the image the
                            // layer is captured into, in its pixels.
uniform vec4 u_row0;        // xyz: the rows of the map from those pixels to
uniform vec4 u_row1;        // the unit square of the map. u_row0.w: the
                            // opacity of the layer.
uniform vec4 u_glass;       // Refraction, bevel and blur in those pixels, and
                            // the dispersion.
uniform sampler2D u_texture_input;
uniform sampler2D u_map;

out vec4 frag_color;

vec4 map_at(vec2 pixel) {
    vec2 uv = vec2(
        dot(u_row0.xy, pixel) + u_row0.z,
        dot(u_row1.xy, pixel) + u_row1.z
    );
    vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
    return texture(u_map, uv) * inside.x * inside.y;
}

/// The picture at [pixel]; its edges repeat beyond it.
vec4 picture_at(vec2 pixel) {
    return texture(u_texture_input, clamp(pixel / u_target_size, 0.0, 1.0));
}

void main() {
    vec2 pixel = FlutterFragCoord().xy;

    float reach = max(1.0, u_glass.y * 0.35);
    vec2 slope = vec2(
        map_at(pixel + vec2(reach, 0.0)).g - map_at(pixel - vec2(reach, 0.0)).g,
        map_at(pixel + vec2(0.0, reach)).g - map_at(pixel - vec2(0.0, reach)).g
    ) / (2.0 * reach);
    /// The slope of a straight edge blurred by the bevel is 1 / (bevel * 2.5).
    vec2 bend = slope * u_glass.y * 2.5066 * u_glass.x;

    /// An input smaller than the target is a layer of its own, such as a faded
    /// dialog, and where it lies on the target is unknown: the glass stays
    /// flat there rather than showing the wrong part of the picture.
    vec2 whole = step(abs(u_size - u_target_size), vec2(1.5));
    float cover = map_at(pixel).r * u_row0.w * whole.x * whole.y;

    /// Most of the area around the letters has no glass.
    vec4 sum = vec4(0.0);
    if (cover > 0.0) {
        for (int i = 0; i < 9; i++) {
            float angle = float(i) * 0.7853982;
            vec2 around = i == 8
                ? vec2(0.0)
                : vec2(cos(angle), sin(angle)) * u_glass.z;
            float weight = i == 8 ? 0.2 : 0.1;
            vec2 from = pixel + around;
            vec4 green = picture_at(from + bend);
            float red = picture_at(from + bend * (1.0 - u_glass.w)).r;
            float blue = picture_at(from + bend * (1.0 + u_glass.w)).b;
            sum += vec4(red, green.g, blue, green.a) * weight;
        }
    }
    frag_color = sum * cover;
}
