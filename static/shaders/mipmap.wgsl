// mipmap.wgsl - GPU Bilinear Blit Shader for Zero-Hitch PBR Mip Generation

@group(0) @binding(0) var srcTex  : texture_2d<f32>;
@group(0) @binding(1) var linSamp : sampler;

struct MipOut {
  @builtin(position) pos : vec4<f32>,
  @location(0) uv : vec2<f32>,
};

@vertex
fn vs_mip(@builtin(vertex_index) vid : u32) -> MipOut {
  var p = array<vec2<f32>, 3>(
    vec2<f32>(-1.0, -1.0),
    vec2<f32>( 3.0, -1.0),
    vec2<f32>(-1.0,  3.0)
  );
  var out : MipOut;
  out.pos = vec4<f32>(p[vid], 0.0, 1.0);
  out.uv  = vec2<f32>(p[vid].x * 0.5 + 0.5, 0.5 - p[vid].y * 0.5);
  return out;
}

@fragment
fn fs_mip(inp : MipOut) -> @location(0) vec4<f32> {
  return textureSample(srcTex, linSamp, inp.uv);
}
