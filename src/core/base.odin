package spacelib_core

import "base:intrinsics"
import "core:math"
import "core:math/linalg"
import "core:math/rand"

Vec2 :: [2] f32
Vec3 :: [3] f32
Vec4 :: [4] f32
Rect :: struct { x, y, w, h: f32 }

rect_xywh :: proc (r: Rect) -> (x, y, w, h: f32) { return r.x, r.y, r.w, r.h }
rect_ltrb :: proc (r: Rect) -> (left, top, right, bottom: f32) { return r.x, r.y, r.x+r.w, r.y+r.h }

rect_top_left       :: proc (r: Rect) -> Vec2 { return { r.x, r.y } }
rect_top            :: proc (r: Rect) -> Vec2 { return { r.x+r.w/2, r.y } }
rect_top_right      :: proc (r: Rect) -> Vec2 { return { r.x+r.w, r.y } }
rect_left           :: proc (r: Rect) -> Vec2 { return { r.x, r.y+r.h/2 } }
rect_center         :: proc (r: Rect) -> Vec2 { return { r.x+r.w/2, r.y+r.h/2 } }
rect_right          :: proc (r: Rect) -> Vec2 { return { r.x+r.w, r.y+r.h/2 } }
rect_bottom_left    :: proc (r: Rect) -> Vec2 { return { r.x, r.y + r.h } }
rect_bottom         :: proc (r: Rect) -> Vec2 { return { r.x+r.w/2, r.y + r.h } }
rect_bottom_right   :: proc (r: Rect) -> Vec2 { return { r.x+r.w, r.y+r.h } }

rect_half_left      :: proc (r: Rect) -> Rect { return { r.x, r.y, r.w/2, r.h } }
rect_half_right     :: proc (r: Rect) -> Rect { return { r.x+r.w/2, r.y, r.w/2, r.h } }
rect_half_top       :: proc (r: Rect) -> Rect { return { r.x, r.y, r.w, r.h/2 } }
rect_half_bottom    :: proc (r: Rect) -> Rect { return { r.x, r.y+r.h/2, r.w, r.h/2 } }

rect_bar_top                :: proc (r: Rect, thick: f32) -> Rect { return { r.x, r.y, r.w, thick } }
rect_bar_bottom             :: proc (r: Rect, thick: f32) -> Rect { return { r.x, r.y+r.h-thick, r.w, thick } }
rect_bar_left               :: proc (r: Rect, thick: f32) -> Rect { return { r.x, r.y, thick, r.h } }
rect_bar_right              :: proc (r: Rect, thick: f32) -> Rect { return { r.x+r.w-thick, r.y, thick, r.h } }
rect_bar_center_horizontal  :: proc (r: Rect, thick: f32) -> Rect { return { r.x, r.y+(r.h-thick)/2, r.w, thick } }
rect_bar_center_vertical    :: proc (r: Rect, thick: f32) -> Rect { return { r.x+(r.w-thick)/2, r.y, thick, r.h } }

rect_move :: proc (r: ^Rect, offset: Vec2) {
    r.x += offset.x
    r.y += offset.y
}

rect_moved :: proc (r: Rect, offset: Vec2) -> Rect {
    return { r.x+offset.x, r.y+offset.y, r.w, r.h }
}

rect_inflate :: proc (r: ^Rect, size: Vec2) {
    r.x -= size.x
    r.y -= size.y
    r.w += 2*size.x
    r.h += 2*size.y
}

rect_inflated :: proc (r: Rect, size: Vec2) -> Rect {
    return { r.x-size.x, r.y-size.y, r.w+2*size.x, r.h+2*size.y }
}

rect_padded :: proc (r: Rect, left, right, top, bottom: f32) -> Rect {
    return { r.x+left, r.y+top, r.w-left-right, r.h-top-bottom }
}

rect_padded_horizontal :: proc (r: Rect, left, right: f32) -> Rect {
    return { r.x+left, r.y, r.w-left-right, r.h }
}

rect_padded_vertical :: proc (r: Rect, top, bottom: f32) -> Rect {
    return { r.x, r.y+top, r.w, r.h-top-bottom }
}

// `r` is treated as `1x1` area, where `top_left_ratio` and `bottom_right_ratio` are
// essentially coordinates on that area (similar to texture uv coordinates);
// examples:
// - `0,1` -- whole rect (same input rect)
// - `{0,.5},{.5,1}` -- bottom left quarter of the rect
// - `.333,.667` -- middle 1/9 of the rect, if we imagine 3x3 rect
rect_fraction :: proc (r: Rect, top_left_ratio, bottom_right_ratio: Vec2) -> Rect {
    dx1 := r.w * top_left_ratio.x
    dy1 := r.h * top_left_ratio.y
    dx2 := r.w * bottom_right_ratio.x
    dy2 := r.h * bottom_right_ratio.y
    return { r.x+dx1, r.y+dy1, dx2-dx1, dy2-dy1 }
}

rect_fraction_horizontal :: proc (r: Rect, left_ratio, right_ratio: f32) -> Rect {
    dx1 := r.w * left_ratio
    dx2 := r.w * right_ratio
    return { r.x+dx1, r.y, dx2-dx1, r.h }
}

rect_fraction_vertical :: proc (r: Rect, top_ratio, bottom_ratio: f32) -> Rect {
    dy1 := r.h * top_ratio
    dy2 := r.h * bottom_ratio
    return { r.x, r.y+dy1, r.w, dy2-dy1 }
}

rect_scaled :: proc (r: Rect, scale: Vec2) -> Rect {
    w := r.w * scale.x
    h := r.h * scale.y
    dx := (r.w-w)/2
    dy := (r.h-h)/2
    return { r.x+dx, r.y+dy, w, h }
}

rect_scaled_top_left    :: proc (r: Rect, s: Vec2) -> Rect { return { r.x, r.y, r.w*s.x, r.h*s.y } }
rect_scaled_top_right   :: proc (r: Rect, s: Vec2) -> Rect { return { r.x+r.w*(1-s.x), r.y, r.w*s.x, r.h*s.y } }
rect_scaled_bottom_left :: proc (r: Rect, s: Vec2) -> Rect { return { r.x, r.y+r.h*(1-s.y), r.w*s.x, r.h*s.y } }
rect_scaled_bottom_right:: proc (r: Rect, s: Vec2) -> Rect { return { r.x+r.w*(1-s.x), r.y+r.h*(1-s.y), r.w*s.x, r.h*s.y } }

rect_from_size          :: proc (size: Vec2)            -> Rect { return { 0, 0, size.x, size.y } }
rect_from_center        :: proc (pos: Vec2, size: Vec2) -> Rect { return { pos.x-size.x/2, pos.y-size.y/2, size.x, size.y } }
rect_from_top_left      :: proc (pos: Vec2, size: Vec2) -> Rect { return { pos.x, pos.y, size.x, size.y } }
rect_from_top_right     :: proc (pos: Vec2, size: Vec2) -> Rect { return { pos.x-size.x, pos.y, size.x, size.y } }
rect_from_bottom_left   :: proc (pos: Vec2, size: Vec2) -> Rect { return { pos.x, pos.y-size.y, size.x, size.y } }
rect_from_bottom_right  :: proc (pos: Vec2, size: Vec2) -> Rect { return { pos.x-size.x, pos.y-size.y, size.x, size.y } }

rect_grow :: proc (r: ^Rect, o: Rect) {
    if o.x < r.x {
        r.w += r.x - o.x
        r.x = o.x
    }

    if o.y < r.y {
        r.h += r.y - o.y
        r.y = o.y
    }

    dx := o.x+o.w - (r.x+r.w)
    if dx > 0 do r.w += dx

    dy := o.y+o.h - (r.y+r.h)
    if dy > 0 do r.h += dy
}

rect_intersection :: proc (a: Rect, b: Rect) -> Rect {
    x1 := max(a.x, b.x)
    x2 := min(a.x+a.w, b.x+b.w)
    if x2 >= x1 {
        y1 := max(a.y, b.y)
        y2 := min(a.y+a.h, b.y+b.h)
        if y2 >= y1 {
            return { x1, y1, x2-x1, y2-y1 }
        }
    }
    return {}
}

rects_intersect :: proc (a: Rect, b: Rect) -> bool {
    x1 := max(a.x, b.x)
    x2 := min(a.x+a.w, b.x+b.w)
    if x2 >= x1 {
        y1 := max(a.y, b.y)
        y2 := min(a.y+a.h, b.y+b.h)
        if y2 >= y1 {
            return true
        }
    }
    return false
}

rect_offset_into_rect :: proc (r: Rect, v: Rect) -> (offset: Vec2) {
    if r.w <= v.w {
        r_x2 := r.x + r.w
        v_x2 := v.x + v.w
        if r.x < v.x        do offset.x = v.x - r.x
        else if r_x2 > v_x2 do offset.x = v_x2 - r_x2
    }

    if r.h <= v.h {
        r_y2 := r.y + r.h
        v_y2 := v.y + v.h
        if r.y < v.y        do offset.y = v.y - r.y
        else if r_y2 > v_y2 do offset.y = v_y2 - r_y2
    }

    return
}

rect_in_rect :: proc (inner: Rect, outer: Rect) -> bool {
    return\
        inner.x >= outer.x &&
        inner.y >= outer.y &&
        (inner.x + inner.w) <= (outer.x + outer.w) &&
        (inner.y + inner.h) <= (outer.y + outer.h)
}

rect_equal_approx :: proc (a: Rect, b: Rect, e: f32) -> bool {
    return abs(a.x-b.x)<e && abs(a.y-b.y)<e && abs(a.w-b.w)<e && abs(a.h-b.h)<e
}

vec_equal_approx :: proc (a: Vec2, b: Vec2, e: f32) -> bool {
    return abs(a.x-b.x)<e && abs(a.y-b.y)<e
}

vec_zero_approx :: proc (a: Vec2, e: f32) -> bool {
    return abs(a.x)<e && abs(a.y)<e
}

// Includes all four edges.
pos_in_rect :: proc (pos: Vec2, r: Rect) -> bool {
    return r.x <= pos.x && pos.x <= r.x+r.w &&
           r.y <= pos.y && pos.y <= r.y+r.h
}

// Includes left and top edges, excludes right and bottom.
pos_in_rect_half_open :: proc (pos: Vec2, r: Rect) -> bool {
    return r.x <= pos.x && pos.x < r.x+r.w &&
           r.y <= pos.y && pos.y < r.y+r.h
}

pos_in_arc :: proc (pos: Vec2, center: Vec2, inner_radius, outer_radius, start_rad, end_rad: f32) -> bool {
    dir := pos - center

    dist := math.hypot(dir.x, dir.y)
    if dist < inner_radius || dist > outer_radius {
        return false
    }

    ang := math.atan2(-dir.y, dir.x) // "-Y" because Y axis grows down
    ang = norm(ang)
    s := norm(start_rad)
    e := norm(end_rad)

    return s <= e\
        ? s <= ang && ang <= e\
        : ang >= s || ang <= e

    norm :: proc (a: f32) -> f32 {
        a := a
        for a < 0           do a += 2*math.PI
        for a >= 2*math.PI  do a -= 2*math.PI
        return a
    }
}

pos_in_triangle :: proc (pos: Vec2, triangle: [3] Vec2) -> bool {
    a, b, c := triangle[0], triangle[1], triangle[2]
    ab, bc, ca := b-a, c-b, a-c
    area := ab.x*(c.y-a.y) - ab.y*(c.x-a.x)
    if area == 0 do return false

    pa, pb, pc := pos-a, pos-b, pos-c
    d0 := ab.x*pa.y - ab.y*pa.x
    d1 := bc.x*pb.y - bc.y*pb.x
    d2 := ca.x*pc.y - ca.y*pc.x

    tolerance := abs(area) * .000001
    return (d0>=-tolerance && d1>=-tolerance && d2>=-tolerance) ||
           (d0<= tolerance && d1<= tolerance && d2<= tolerance)
}

clamp_pos_to_rect :: proc (pos: Vec2, r: Rect) -> Vec2 {
    return {
        clamp(pos.x, r.x, r.x + r.w),
        clamp(pos.y, r.y, r.y + r.h),
    }
}

clamp_ratio :: proc (value, minimum, maximum: $T) -> T where intrinsics.type_is_float(T) {
    return clamp((value - minimum) / (maximum - minimum), 0.0, 1.0)
}

clamp_ratio_span :: proc (value, minimum, span: $T) -> T where intrinsics.type_is_float(T) {
    return clamp((value - minimum) / span, 0.0, 1.0)
}

random_pos_in_rect :: proc (rect: Rect) -> Vec2 {
    return {
        rect.x + rect.w*rand.float32(),
        rect.y + rect.h*rand.float32(),
    }
}

random_offset_in_ring :: proc (inner_radius, outer_radius: f32) -> Vec2 {
    pos := Vec2 { rand.float32()*2 - 1, rand.float32()*2 - 1 }
    dir := linalg.normalize0(pos)
    return dir * rand.float32_range(inner_radius, outer_radius)
}

random_vec_sway :: proc (dir: Vec2, sway_side_rad: f32) -> Vec2 {
    if sway_side_rad == 0 do return dir
    assert(sway_side_rad > 0)
    d := rand.float32_range(-sway_side_rad, +sway_side_rad)
    cos_d := math.cos(d)
    sin_d := math.sin(d)
    return {
        dir.x*cos_d - dir.y*sin_d,
        dir.x*sin_d + dir.y*cos_d,
    }
}

vec_from_angle :: proc (angle_rad: f32, length := f32(1)) -> Vec2 {
    return { math.cos(angle_rad), math.sin(angle_rad) } * length
}

pos_moved_towards_pos :: proc (current, target: Vec2, speed, dt: f32) -> (new: Vec2) {
    dir := linalg.normalize0(target - current)
    return current + dir * speed * dt
}

pos_moved_towards_pos_smooth :: proc (current: Vec2, target: Vec2, sharpness: f32, dt: f32) -> (new: Vec2) {
    t := 1.0 - math.exp(-sharpness * dt)
    return current + {
        (target[0] - current[0]) * t,
        (target[1] - current[1]) * t,
    }
}

pos_orbited_around_pos :: proc (current, center: Vec2, speed, dt: f32, is_clockwise := true) -> (new: Vec2) {
    radius := linalg.distance(center, current)
    angle := linalg.atan2(current.y-center.y, current.x-center.x)
    angular_vel := speed / radius
    new_angle := is_clockwise\
        ?  angle + angular_vel * dt\
        : -angle + angular_vel * dt
    return center + vec_from_angle(new_angle, length=radius)
}

pos_on_rotated_rect :: proc (rect: Rect, origin_uv: Vec2, rot_rad: f32, target_uv: Vec2) -> Vec2 {
    ox, oy := origin_uv.x, origin_uv.y
    u, v := target_uv.x, target_uv.y

    px := u * rect.w
    py := v * rect.h
    oxp := ox * rect.w
    oyp := oy * rect.h

    rx := px - oxp
    ry := py - oyp

    cos_a := math.cos(-rot_rad)
    sin_a := math.sin(-rot_rad)
    rpx := rx * cos_a - ry * sin_a
    rpy := rx * sin_a + ry * cos_a

    return {
        rect.x + oxp + rpx,
        rect.y + oyp + rpy,
    }
}

// Returns angle in radians between -PI to PI, where 0 is `{1,0}`.
//
// Note: This is similar to `core:math/linalg.angle_between(vec, {1,0})`, which returns
//       the smallest angle and result is never full circle, but a semi-circle, e.g. from 0 to PI.
vec_angle :: proc (vec: Vec2) -> f32 {
    return math.atan2(-vec.y, vec.x)
}

lines_intersection :: proc (start1, end1, start2, end2: Vec2) -> (pos: Vec2, ok: bool) {
    r := end1 - start1
    s := end2 - start2
    rxs := linalg.cross(r, s)

    if abs(rxs) < .000001 do return

    qp := start2 - start1
    t := linalg.cross(qp, s) / rxs
    u := linalg.cross(qp, r) / rxs

    if t<0 || t>1 || u<0 || u>1 do return

    return start1 + r*t, true
}
