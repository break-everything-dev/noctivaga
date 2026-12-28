// For things that stand kilometres away and must never be cut off by the camera's far plane.

// Same depth as everything else up close; beyond the far plane, still in front of the sky.
vec4 nv_vast_clip(mat4 projection, vec3 view_position) {
	vec4 clip = projection * vec4(view_position, 1.0);
	float away = max(-view_position.z, 1.0);
	clip.z = max(clip.z, clip.w * 2e-6 / (1.0 + away * 0.001));
	return clip;
}
