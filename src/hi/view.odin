package hi

import "base:intrinsics"
import "../core"

View_IDX :: distinct i32
View_SID :: distinct i32

View_Init :: struct {
    flags: Flags,

    strata  : Strata,   // Elevation layer: drawing order goes low->high, mouse hit test order goes high->low. By default, the value is set to `parent.strata`. Non-native strata children are excluded from parent layout and input propagation.
    level   : int,      // Order within `strata`, If two views has same `strata` and `level`, the view with bigger `sid` considered to be higher. By default, the value is set to `parent.level`.

    size    : Vec2,     // Width and height in UI units, assuming "fixed value" when `.fit_*` or `.fill_*` is not used; `.ratio_*` interprets the value as a fraction of the parent, or the screen with `.screen_relative`
    place   : Place,    // Used only if parent has no layout, or for `.absolute`, `.screen_relative` and non-native `strata` children
    opacity : f32,      // Opacity from fully transparent (`0.0`) to fully opaque (`1.0`, default value). The value affects `solved_opacity` of the view and all its children (all stratas).
    padding : Vec4,     // Padding for layout children and text content in order: 0=left, 1=top, 2=right, 3=bottom
    scroll  : Vec2,     // Offset for layout children
    layout  : Layout,   // Layout for children. Affects native strata layout children only (excludes `.absolute`, `.screen_relative` and `.intext`).

    name    : string,   // Optional name
    text    : string,   // Text with rich formatting if `.text` is used

    // User pointer.
    //
    // - Cast directly when you know the datatype.
    // - Use `set_user_ptr()` and `user_ptr()` for type validation.
    //
    // Note: `set_user_ptr()` uses `user_idx` for storing the `typeid` needed for proper validation.
    user_ptr: rawptr,
    user_idx: int, // User integer. Note: this value is overwritten by `set_user_ptr()` when used.

    // Event callback.
    //
    // - Set `Event_Clicked.consumed` or `Event_Wheeled.consumed` to stop propagation to native strata parents
    // - Set `Event_Drop_Query.accepted` to accept `Context.capture.source` during dragging
    //
    // Note: Most events are emitted during `update_context()`.
    // `Event_Left` may also be emitted immediately by `set_parent()` when a hovered view is detached or re-parented.
    on_event: proc (v: ^View, event: Event),

    // Drawing callback.
    //
    // If not set and view is `.text`, `Context.on_draw_text()` will be used.
    //
    // Note: Called from within `draw_context()`.
    on_draw: proc (v: ^Visible_View),
}

View :: struct {
    using init: View_Init,

    ctx: ^Context,
    idx: View_IDX, // Reusable index in `ctx.views`. Value is `0` for the root.
    // Serial number. Each time view gets `set_parent()`, the new `sid` is assigned.
    // * The value is `0` for detached subtree root, while its children store the _difference_. The _difference_ is reapplied once view is attached back to the tree.
    // * The value is `1` for the context root.
    sid: View_SID,

    parent      : ^View, // Value is `nil` for the root and detached views
    next_sibling: ^View,
    first_child : ^View,

    solved_rect                 : Rect, // Solved position and size in UI units
    solved_layout_child_count   : i32,  // Solved count of visible children affected by the parent layout
    solved_opacity              : f32,  // Solved combined hierarchical opacity (0 to 1)
}

Flags :: bit_set [Flag; u32]
Flag :: enum {
    // Core

    debug,      // The view drawing will be additionally overdrawn with debug information. Only works when `Context.debug_draw_*` callbacks are set. And the `Context.debug_draw_filter` specifies what is drawn.
    hidden,     // The view and all its children are hidden. `View.solved_*` are not updated for `.hidden` views.
    hitless,    // The view cannot be the direct target of mouse hit-test, but native strata children can still make it `.hovered` and can still bubble events through it
    updating,   // The view receives `Event_Updated` every `update_context()` while visible
    scissor,    // The view clips native strata children. Layout children are clipped to `viewport_rect(parent)` and `.absolute` children are clipped to `parent.solved_rect`.
    absolute,   // Native strata layout escape: the view is positioned by `place` and skips parent layout, scroll and padding. The parent scissor is un-padded (equals to `parent.solved_rect`).
    screen_relative, // Uses the actual screen rect in UI units for `place` and `.ratio_*` sizing. Acts like `.absolute` for layout. Clipping, strata and interaction rules are unchanged.
    intext,     // The view is positioned by a custom token in the parent `.text` view and excluded from normal layout. In a stable solve, the view provides token size while the token provides view position. The view can handle `Event_Intext_Query` to adjust alignment. With `.text_wordy` parents, token size is cached: use static `.intext` sizes, or call `set_text()` on the parent after an `.intext` child size changes. This flag must not be used with `.ratio_y` or `.fill_y`.
    intext_full,// Additionally to `.intext`, the view's solved width is set to take full text line. Text token also owns view width; view still owns height. Use only with `.intext`.
    _intext_bound, // Internal solver flag. Used for tracking `.intext` view is actually bound to a token of the parent `.text` view. If `.intext` view is not bound to a token, the view itself and its subtree gets removed from `Context.visible_views`.

    // Sizing

    ratio_x,    // `size.x` is a ratio (0.5 = 50%) relative to the parent, or the actual screen with `.screen_relative`. `parent.padding` is included only for layout children.
    ratio_y,    // `size.y` is a ratio (0.5 = 50%) relative to the parent, or the actual screen with `.screen_relative`. `parent.padding` is included only for layout children. This flag cannot be used with `.intext`.
    fill_x,     // Native strata layout sizing: `solved_rect.w` takes remaining parent viewport width. In row layout, remaining width is shared evenly between layout `.fill_x` children.
    fill_y,     // Native strata layout sizing: `solved_rect.h` takes remaining parent viewport height. In column layout, remaining height is shared evenly between layout `.fill_y` children. This flag cannot be used with `.intext`.
    fit_x,      // `solved_rect.w` is set to fit visible layout children width
    fit_y,      // `solved_rect.h` is set to fit visible layout children height

    // Text

    text,       // `View.text` is in Rich Text Format. The drawing procedure should use `Visible_View.solved_text_tokens` to draw the text. `View.solved_rect.w` is determined by measured with only if no width constrains are used: `size.x == 0` and no `.ratio_x`, `.fit_x`, `.fill_x`, `.intext_full` flags. `View.solved_rect.h` is determined by measured height of all the text (flags `.ratio_y`, `.fit_y`, `.fill_y` are ignored).
    text_raw,   // Text is processed exclusively in raw mode by the tokenizer. By default, raw mode is disabled until a `|raw|` tag is encountered. This flag forces the tokenizer to process `View.text` in raw mode from start to finish, ignoring any inner `|noraw|` tags. This allows displaying unformatted text contents as-is without requiring extra string manipulation. It should only be used with `.text`.
    text_wordy, // Text tokens of the view are stored in an external buffer provided by `Context.on_text_wordy()`. By default, all text tokens are stored in `Context.visible_text_tokens`, which has a contiguous but limited capacity. This flag allows a view to contain a large amount of static text, tokenized and measured tokens are cached. Use `set_text()` to set new text and invalidate all cached data. It should only be used with `.text`.

    // Behavior

    disabled,   // The view is disabled. It does not receive `Event_Clicked`, `Event_Wheeled`, or `Event_Drop_Query`, and cannot capture the mouse. `Event_Clicked` and `Event_Wheeled` continue propagating to interaction parents.
    hovered,    // The view or any native strata children is hovered by mouse cursor. This flag is retained between `Event_Entered` and `Event_Left` events.
    press,      // The view holds the mouse press and emits `Event_Clicked` on release over itself, unless dragging started. Descendant `Event_Clicked` handlers can prevent the press by consuming the event. Combine with `.drag` for click-or-drag behavior.
    drag,       // The view starts an LMB-controlled drag after movement reaches `Context.drag_threshold` (immediately if zero). Does not require `.press`. Without `.press`, release before dragging does nothing. Descendant `Event_Clicked` handlers can prevent dragging by consuming the event. Once dragging starts, this interaction never emits `Event_Clicked`.
    drag_pan,   // The view automatically updates `View.scroll` while `dragged()` is true. Does nothing during a pending press and does not start dragging on its own. Combine with `.drag` for mouse-driven panning or use `drag_start()`.
    drop_target,// The view can be a drop target. The nearest `.drop_target` under the drag pointer becomes `Context.capture.target` and receives `Event_Drop_Query` every update, unless `.disabled`. The source and its interaction descendants are excluded from targeting.
    selected,   // The view is "selected". It is up to the `on_draw()` to respect this state. The state toggling can be automated using `.check` or `.radio` flags.
    check,      // The view inverts `.selected` when clicked and emits `Event_Selection_Changed`. The `Event_Clicked` event does not propagate to native strata parents.
    radio,      // The view sets own `.selected` when clicked and clears it for all `.radio` siblings. The `Event_Selection_Changed` is emitted for every view which actually got updated `.selected` flag. Emit order: all de-selections -> one selection. In most cases these are two views: one de-selected and one selected. The `Event_Clicked` event does not propagate to native strata parents.
    page,       // The view hides all `.page` siblings when gets `show()`
    wheel_scroll_x, // The view scrolls itself horizontally on mouse wheel. If scrolling changes `View.scroll`, the wheel input is considered consumed after `Event_Wheeled` is emitted. Use only one `wheel_scroll_*`. Flag is ignored when a view is the active drag source.
    wheel_scroll_y, // The view scrolls itself vertically on mouse wheel. If scrolling changes `View.scroll`, the wheel input is considered consumed after `Event_Wheeled` is emitted. Use only one `wheel_scroll_*`. Flag is ignored when a view is the active drag source.
    wheel_scroll_layout, // The view scrolls itself in the direction of `View.layout.dir` on mouse wheel. If scrolling changes `View.scroll`, the wheel input is considered consumed after `Event_Wheeled` is emitted. This flag works only if `View.layout.dir != .none`. Use only one `wheel_scroll_*`. Flag is ignored when a view is the active drag source.
}

Strata :: enum i8 {
    background  = -1,   // For lowest and generally non-interactive views like artistic decorations, HUD, damage numbers, world object labels
    base        = 0,    // For the most views, e.g. panels, buttons, health bars, action bars, non-modal dialogs
    high        = 1,    // For elevated views of `.base` parent which should avoid parent layout and clipping
    overlay     = 2,    // For priority views like menus and dropdowns. For modal dialogs, requiring immediate attention often with screen darkening layer to focus attention and block input.
    tooltip     = 3,    // For topmost and generally non-interactive transient views like tooltips, notifications, system messages
}

Place :: struct {
    anchor  : Vec2, // Parent point (0 to 1), or actual screen point with `.screen_relative`
    pivot   : Vec2, // Local point (0 to 1)
    offset  : Vec2, // Extra offset (always in UI units, even with `.screen_relative`)
}

Layout :: struct {
    dir     : Layout_Direction, // Direction of the main axis. If `.none`, the layout is not used and all the fields are ignored.
    justify : Layout_Alignment, // Alignment along the main axis
    align   : Layout_Alignment, // Alignment along the cross axis
    gap     : f32,              // Spacing between adjacent children
}

Layout_Direction :: enum u8 {
    none,   // No layout. Children positioned by their `place`.
    row,    // Children arranged in a row. Their `place` is ignored.
    column, // Children arranged in a column. Their `place` is ignored.
}

Layout_Alignment :: enum u8 {
    start,  // Children aligned to the "top" or "left", depending on the axis.
    end,    // Children aligned to the "bottom" or "right" depending on the axis.
    center,
}

// View event. Value variants are notifications; pointer variants allow a response.
// Response pointers are non-nil and valid only during the callback. Do not retain them.
// Each emission has its own response storage, including nested emissions.
Event :: union {
    Event_Shown,
    Event_Hidden,
    Event_Updated,
    Event_Entered,
    Event_Left,
    ^Event_Clicked,
    Event_Dragged,
    ^Event_Drop_Query,
    ^Event_Wheeled,
    Event_Scrolled,
    Event_Selection_Changed,
    ^Event_Intext_Query,
}

// The view became shown, e.g. lost `.hidden` flag. The view may not be visible still
// (parent is `.hidden` or clipped out by the parent scissor).
Event_Shown :: struct {}

// The view gained `.hidden` flag
Event_Hidden :: struct {}

// Continuously fired at the end of `update_context()`. Only for *visible* and `.updating` views.
Event_Updated :: struct {}

// *Mouse Status* event. Fired when mouse cursor enters the view or any native strata children.
// Fired once for each newly-hovered view in the hit path.
Event_Entered :: struct {}

// *Mouse Status* event. Fired when mouse cursor leaves the view and all native strata children.
// Fired once for each previously-hovered view that is no longer in the current hit path.
// This event might be emitted immediately when you do view tree modification, e.g. `set_parent()`,
// `remove_view()`. So if you do such action outside of `update_context()`, expect this event to
// fire also outside of `update_context()`.
Event_Left :: struct {}

// Propagable *Mouse Action* event, skipped for `.disabled` views. Without `.press` or `.drag`,
// emitted on mouse down. With `.press`, emitted on release over the view only if dragging never
// started. A `.drag`-only source never emits a mouse-generated click. Once dragging starts,
// its interaction cannot emit `Event_Clicked`, even when released over the source.
Event_Clicked :: struct {
    consumed: bool, // Set to stop propagation. Check/radio behavior also consumes the click.
}

// Continuously fired for `Context.capture.source` during the drag phase, including started and
// terminal frames (see `Context.capture.drag_flags`). Never fired during a pending press.
// Initiated by `.drag` after `Context.drag_threshold`, or immediately by `drag_start()`.
Event_Dragged :: struct {}

// Continuously fired for the nearest eligible `.drop_target` during the drag phase.
// Never fired during a pending press. Does not propagate.
Event_Drop_Query :: struct {
    accepted: bool, // Set to accept `Context.capture.source`.
}

// Propagable *Mouse Action* event. Fired when mouse wheel is used over the view.
// The event is not fired for `.disabled` views.
Event_Wheeled :: struct {
    consumed: bool, // Set to stop propagation. Automatic scrolling also consumes the wheel if it changes `View.scroll`.
}

// `View.scroll` has changed. Note: solve-time clamping is silent.
Event_Scrolled :: struct {}

// `.selected` has changed
Event_Selection_Changed :: struct {}

// Fired for the bound `.intext` view when measuring parent `.text` content.
// Allows overriding `baseline_ratio` initialized from `Text_Custom_Token_Hint`.
Event_Intext_Query :: struct {
    baseline_ratio: f32, // Initialized from `Text_Custom_Token_Hint.baseline_ratio`; leave unchanged to use the hint.
}

// Following properties are auto-set:
// - `strata` and `level` are inherited from `parent` if not set
// - `opacity` set to `1.0` if not set
add_view :: proc (parent: ^View, init: View_Init) -> ^View {
    v := add_view_detached(parent.ctx, init)
    set_parent(v, parent)
    if v.strata == {} do v.strata = parent.strata
    if v.level == {} do v.level = parent.level
    return v
}

add_view_detached :: proc (ctx: ^Context, init: View_Init) -> ^View {
    v_idx, v := core.sparse_array_add(&ctx.views, View { init=init })
    v.idx = View_IDX(v_idx)
    v.ctx = ctx
    if v.opacity == 0 do v.opacity = 1

    ctx.stats.views_peak = max(ctx.stats.views_peak, core.sparse_array_len(ctx.views))
    return v
}

// Detaches view from its current parent and attaches it to the new parent.
// The view becomes the last child of the new parent.
//
// Pass `nil` to keep view detached.
// Detached views are effectively unreachable for `solve_context()` which uses `Context.root` to traverse the tree.
// Detached views are still part of the Context, and will be destroyed on `destroy_context()`.
set_parent :: proc (v, new_parent: ^View) {
    ensure(v.idx != 0, "Cannot re-parent or detach the root view")

    if v.parent == new_parent do return

    ensure(v != new_parent, "The new parent cannot be the view itself")
    ensure(v.parent != nil || v.parent == nil && v.next_sibling == nil, "Detached view cannot have next_sibling set")
    ensure(!view_tree_contains(v, new_parent), "The new parent cannot be a child of the view")
    ensure(new_parent == nil || v.ctx == new_parent.ctx, "Cannot parent a view to a view from another context") // This can be allowed (?). I don't see issues updating context of the view. The view and whole subtree should be moved between contexts (sparse array slots). If we ever allow it, we need to ensure both contexts are not running solve_context(). Probably if allow, make separate proc like move_view_to_context(), and this "ensure" message should hint it.
    ensure(!v.ctx.solving, "Cannot modify view tree while solve_context() is running")

    _hit_clear_if_view_tree_contains_hit(v)

    // Detach from current parent
    if v.parent != nil {
        if v.parent.first_child == v {
            v.parent.first_child = v.next_sibling
        } else {
            prev := prev_sibling(v)
            prev.next_sibling = v.next_sibling
        }
        v.parent = nil
        v.next_sibling = nil
        _apply_sid_delta_view_tree(v, -v.sid)
        v.sid = 0
    }

    // Attach to new parent
    if new_parent != nil {
        new_parent_last_child := last_child(new_parent)
        if new_parent_last_child != nil {
            new_parent_last_child.next_sibling = v
        } else {
            new_parent.first_child = v
        }
        v.parent = new_parent
        v.sid = _next_view_sid(v.ctx)
        max_child_sid := _apply_sid_delta_view_tree(v, v.sid)
        _next_view_sid_adjust(v.ctx, max_child_sid)
    }

    queue_solve_context(v.ctx)
}

_apply_sid_delta_view_tree :: proc (v: ^View, delta: View_SID) -> (max_sid: View_SID) {
    for c := v.first_child; c != nil; c = c.next_sibling {
        c.sid += delta
        max_child_sid := _apply_sid_delta_view_tree(c, delta)
        max_sid = max(max_sid, c.sid, max_child_sid)
    }
    return
}

remove_view :: proc (v: ^View) {
    set_parent(v, nil)
    _remove_detached_view_tree(v)
    queue_solve_context(v.ctx)
}

_remove_detached_view_tree :: proc (v: ^View) {
    for c := v.first_child; c != nil; c = c.next_sibling {
        _remove_detached_view_tree(c)
    }

    // Clear cached wordy tokens before freeing the sparse-array slot.
    // User may key `on_text_wordy` storage by `^View`; if this slot is reused,
    // a future `.text_wordy` view could receive a non-empty stale buffer,
    // which is treated as already tokenized and measured.
    // P.S.: Maybe we need some `._text_dirty` flag to handle this more cleanly.
    if .text_wordy in v.flags do clear(_text_wordy_buffer(v))

    core.sparse_array_remove(&v.ctx.views, int(v.idx))
}

remove_children :: proc (v: ^View) {
    for v.first_child != nil {
        remove_view(v.first_child)
    }
}

// Returns reference to the element of `v.ctx.visible_views` or `nil`.
// - Returned pointer is valid until next solve.
@require_results
visible_view :: proc (v: ^View) -> ^Visible_View {
    for &vv in v.ctx.visible_views do if vv.view == v do return &vv
    return nil
}

// Returns index of `v` in `v.parent` children.
// - Panics if `v.parent` is not set.
// - Panics if `v.parent` children has no `v`.
@require_results
view_index :: proc (v: ^View) -> int {
    ensure(v.parent != nil)
    i: int
    for c := v.parent.first_child; c != nil; c = c.next_sibling {
        if c == v do return i
        i += 1
    }
    panic("Integrity error. View.parent doesn't contain the child. Please use `set_parent()` to correctly re-parent a view.")
}

// Returns child at given index; `v.first_child` has `index == 0`
@require_results
child_by_index :: proc (v: ^View, index: int) -> ^View {
    i: int
    for c := v.first_child; c != nil; c = c.next_sibling {
        if i == index do return c
        i += 1
    }
    return nil
}

// Returns first child with given name
// - `deep` if set, searches depth-first all the subtree
@require_results
child_by_name :: proc (v: ^View, name: string, deep := false) -> ^View {
    for c := v.first_child; c != nil; c = c.next_sibling {
        if c.name == name do return c
        if deep && c.first_child != nil {
            found := child_by_name(c, name, deep=true)
            if found != nil do return found
        }
    }
    return nil
}

// Returns first child with given `user_ptr`
// - `deep` if set, searches depth-first all the subtree
@require_results
child_by_user_ptr :: proc (v: ^View, user_ptr: rawptr, deep := false) -> ^View {
    for c := v.first_child; c != nil; c = c.next_sibling {
        if c.user_ptr == user_ptr do return c
        if deep && c.first_child != nil {
            found := child_by_user_ptr(c, user_ptr, deep=true)
            if found != nil do return found
        }
    }
    return nil
}

// Returns first child with given `user_idx`
// - `deep` if set, searches depth-first all the subtree
@require_results
child_by_user_idx :: proc (v: ^View, user_idx: int, deep := false) -> ^View {
    for c := v.first_child; c != nil; c = c.next_sibling {
        if c.user_idx == user_idx do return c
        if deep && c.first_child != nil {
            found := child_by_user_idx(c, user_idx, deep=true)
            if found != nil do return found
        }
    }
    return nil
}

// Returns first child with any flag in `flags` set
@require_results
child_by_any_flags :: proc (v: ^View, flags: Flags) -> ^View {
    for c := v.first_child; c != nil; c = c.next_sibling {
        if c.flags & flags != {} do return c
    }
    return nil
}

// Returns first child which has none of `flags` set.
// Returns `v.first_child` if `flags` is empty.
@require_results
child_by_no_flags :: proc (v: ^View, flags: Flags) -> ^View {
    if flags == {} do return v.first_child
    for c := v.first_child; c != nil; c = c.next_sibling {
        if c.flags & flags == {} do return c
    }
    return nil
}

// Returns first child with all `flags` set.
// Returns `nil` if `flags` is empty.
@require_results
child_by_all_flags :: proc (v: ^View, flags: Flags) -> ^View {
    if flags == {} do return nil
    for c := v.first_child; c != nil; c = c.next_sibling {
        if c.flags & flags == flags do return c
    }
    return nil
}

@require_results
child_count :: proc (v: ^View) -> (count: int) {
    for c := v.first_child; c != nil; c = c.next_sibling do count += 1
    return
}

@require_results
last_child :: proc (v: ^View) -> ^View {
    for c := v.first_child; c != nil; c = c.next_sibling {
        if c.next_sibling == nil do return c
    }
    return nil
}

@require_results
prev_sibling :: proc (v: ^View) -> ^View {
    if v.parent.first_child != v {
        for c := v.parent.first_child; c != nil; c = c.next_sibling {
            if c.next_sibling == v do return c
        }
    }
    return nil
}

// Moves `v` to become `v.parent.first_child`
bring_to_start :: proc (v: ^View) {
    ensure(v.parent != nil)
    ensure(!v.ctx.solving, "Cannot modify view tree while solve_context() is running")

    if v.parent.first_child == v do return

    prev := prev_sibling(v)
    prev.next_sibling = v.next_sibling
    v.next_sibling = v.parent.first_child
    v.parent.first_child = v

    queue_solve_context(v.ctx)
}

// Moves `v` to become `last_child(v.parent)`
bring_to_end :: proc (v: ^View) {
    ensure(v.parent != nil)
    ensure(!v.ctx.solving, "Cannot modify view tree while solve_context() is running")

    if v.next_sibling == nil do return

    prev := prev_sibling(v)
    if prev != nil {
        prev.next_sibling = v.next_sibling
    } else {
        v.parent.first_child = v.next_sibling
    }

    last := last_child(v.parent)
    last.next_sibling = v
    v.next_sibling = nil

    queue_solve_context(v.ctx)
}

// Returns true if `child` is `v` or inside its subtree
@require_results
view_tree_contains :: proc (v, child: ^View) -> bool {
    for c := child; c != nil; c = c.parent {
        if c == v do return true
    }
    return false
}

// Returns the next parent in the interaction path.
//
// Interaction propagation stops at strata boundaries, because non-native strata
// views are elevated out of the parent's layout/clipping/input flow.
@require_results
_interaction_parent :: proc (v: ^View) -> ^View {
    if v.parent != nil && v.parent.strata == v.strata do return v.parent
    return nil
}

// Returns `v` or its first interaction parent containing any `include` flag
// and none of the `exclude` flags. Empty flag sets are ignored.
@require_results
_interaction_parent_by_any_flags :: proc (v: ^View, include := Flags {}, exclude := Flags {}) -> ^View {
    for p := v; p != nil; p = _interaction_parent(p) {
        if (include == {} || p.flags & include != {}) &&
           (exclude == {} || p.flags & exclude == {}) {
            return p
        }
    }
    return nil
}

// Returns true if `parent` is `v` or inside its interaction path
@require_results
_interaction_path_contains :: proc (v, parent: ^View) -> bool {
    for p := v; p != nil; p = _interaction_parent(p) {
        if p == parent do return true
    }
    return false
}

_hit_clear_if_view_tree_contains_hit :: proc (v: ^View) {
    if v.ctx.hit != nil && view_tree_contains(v, v.ctx.hit) {
        _hit_set_view(v.ctx, nil)
    }
}

_clear_children_intext_bound_flag :: proc (v: ^View) {
    for c := v.first_child; c != nil; c = c.next_sibling {
        if .intext in c.flags do c.flags -= { ._intext_bound }
    }
}

Child_Iterator :: struct {
    next_child      : ^View,
    next_child_i    : int,
    strata_filter   : bit_set [Strata],
}

// If `strata_filter` is empty, it defaults to native strata children only
@require_results
child_iterate :: proc (v: ^View, strata_filter := bit_set [Strata] {}) -> (iter: Child_Iterator) {
    return {
        next_child = v.first_child,
        strata_filter = strata_filter != {} ? strata_filter : { v.strata },
    }
}

@require_results
child_next :: proc (it: ^Child_Iterator) -> (c: ^View, i: int, ok: bool) {
    for c = it.next_child; c != nil; c = c.next_sibling {
        if c.strata in it.strata_filter {
            ok = true
            i = it.next_child_i
            it.next_child_i += 1
            it.next_child = c.next_sibling
            return
        }
    }
    return
}

Set_Filter :: bit_set [enum { self, children }]

set_flag :: proc (v: ^View, flag: Flag, on: bool, filter := Set_Filter { .self }) -> (changed: bool) {
    if .self in filter && (flag in v.flags) != on {
        if on do v.flags += { flag }
        else  do v.flags -= { flag }
        changed = true
    }

    if .children in filter {
        for c := v.first_child; c != nil; c = c.next_sibling {
            if set_flag(c, flag, on, { .self, .children }) {
                changed = true
            }
        }
    }

    return
}

set_debug :: proc (v: ^View, on: bool, filter := Set_Filter { .self }) {
    if set_flag(v, .debug, on, filter) {
        queue_solve_context(v.ctx)
    }
}

set_disabled :: proc (v: ^View, on: bool, filter := Set_Filter { .self }) {
    if set_flag(v, .disabled, on, filter) {
        queue_solve_context(v.ctx)
    }
}

// Updates `.selected` on the given `.check` or `.radio` view.
// Works similar to `click_one()` except:
// - Works on `.disabled` view
// - Doesn't fire events
set_selected :: proc (v: ^View, on: bool) {
    if v.flags & { .check, .radio } == {} do return

    if on {
        if .radio in v.flags && v.parent != nil {
            for s := v.parent.first_child; s != nil; s = s.next_sibling {
                if .radio in s.flags {
                    s.flags -= { .selected }
                }
            }
        }
        v.flags += { .selected }
    } else {
        v.flags -= { .selected }
    }
}

set_strata :: proc (v: ^View, strata: Strata, filter := ~Set_Filter {}) {
    if .self in filter {
        v.strata = strata
    }

    if .children in filter {
        for c := v.first_child; c != nil; c = c.next_sibling {
            c.strata = strata
            if c.first_child != nil {
                set_strata(c, strata, { .children })
            }
        }
    }

    queue_solve_context(v.ctx)
}

set_text :: proc (v: ^View, text: string) {
    ensure(!v.ctx.solving)
    ensure(!v.ctx.drawing)
    v.text = text
    if .text_wordy in v.flags do clear(_text_wordy_buffer(v))
    queue_solve_context(v.ctx)
}

@require_results
_text_wordy_buffer :: proc (v: ^View) -> (buf: ^[dynamic] Text_Token) {
    assert(v.ctx.on_text_wordy != nil, "Context.on_text_wordy must be set when using .text_wordy views")
    buf = v.ctx.on_text_wordy(v)
    assert(buf != nil, "Context.on_text_wordy must not return nil")
    return
}

_emit :: proc (v: ^View, e: Event) {
    if v.on_event != nil do v->on_event(e)
}

show :: proc (v: ^View) {
    if .hidden in v.flags {
        v.flags -= { .hidden }
        _emit(v, Event_Shown {})
        queue_solve_context(v.ctx)
    }

    if .page in v.flags && v.parent != nil {
        for s := v.parent.first_child; s != nil; s = s.next_sibling {
            if s != v && .page in s.flags do hide(s)
        }
    }
}

hide :: proc (v: ^View) {
    if .hidden in v.flags do return

    v.flags += { .hidden }
    _emit(v, Event_Hidden {})
    queue_solve_context(v.ctx)
}

// Fires `Event_Clicked` for the view as it would be clicked with a mouse.
//
// The event will be propagated to native strata parents until consumed.
// If you're in a parent view and want to re-route the event to a child view
// (which might not consume the event), you can `click_one()` to avoid recursive propagation.
click :: proc (v: ^View) -> (consumed: bool) {
    for i := v; i != nil; i = _interaction_parent(i) do if click_one(i) do return true
    return
}

// Fires `Event_Clicked` for the view as it would be clicked with a mouse.
// No propagation.
click_one :: proc (v: ^View) -> (consumed: bool) {
    if .disabled in v.flags do return false

    check_consumed: bool
    if .check in v.flags {
        v.flags ~= { .selected }
        _emit(v, Event_Selection_Changed {})
        check_consumed = true
    }

    radio_consumed: bool
    if .radio in v.flags && v.parent != nil {
        for s := v.parent.first_child; s != nil; s = s.next_sibling {
            if s != v && .radio in s.flags && .selected in s.flags {
                s.flags -= { .selected }
                _emit(s, Event_Selection_Changed {})
            }
        }

        if .selected not_in v.flags {
            v.flags += { .selected }
            _emit(v, Event_Selection_Changed {})
        }

        radio_consumed = true
    }

    event := Event_Clicked {}
    _emit(v, &event)
    return check_consumed || radio_consumed || event.consumed
}

// Bubbles click_one() from `v` up to `stop_before` (which is excluded)
_click_one_before :: proc (v, stop_before: ^View) -> bool {
    for i := v; i != nil && i != stop_before; i = _interaction_parent(i) {
        if click_one(i) do return true
    }
    return false
}

// Fires `Event_Wheeled` for the view as it would be scrolled with a mouse wheel.
//
// The event will be propagated to native strata parents until consumed.
// If you're in a parent view and want to re-route the event to a child view
// (which might not consume the event), you can `wheel_one()` to avoid recursive propagation.
wheel :: proc (v: ^View) -> (consumed: bool) {
    for i := v; i != nil; i = _interaction_parent(i) do if wheel_one(i) do return true
    return
}

// Fires `Event_Wheeled` for the view as it would be scrolled with a mouse wheel.
// No propagation.
wheel_one :: proc (v: ^View) -> (consumed: bool) {
    if .disabled in v.flags do return false

    scrolled: bool
    if !dragged(v) do switch {
    case .wheel_scroll_x in v.flags:
        scrolled = scroll_by_step(v, { v.ctx.mouse.wheel_delta, 0 })
    case .wheel_scroll_y in v.flags:
        scrolled = scroll_by_step(v, { 0, v.ctx.mouse.wheel_delta })
    case .wheel_scroll_layout in v.flags:
        if v.layout.dir != .none {
            scrolled = scroll_layout_by_step(v, v.ctx.mouse.wheel_delta)
        }
    }

    event := Event_Wheeled {}
    _emit(v, &event)
    return scrolled || event.consumed
}

// Padded viewport rect for content children.
// Also a scissor rect for them in case `.scissor` flag is used.
@require_results
viewport_rect :: proc (v: ^View) -> Rect {
    return {
        v.solved_rect.x + v.padding[0],
        v.solved_rect.y + v.padding[1],
        max(0, v.solved_rect.w - (v.padding[0] + v.padding[2])),
        max(0, v.solved_rect.h - (v.padding[1] + v.padding[3])),
    }
}

// True if `child` is positioned relative to its parent's padded, scrolled content origin.
// This includes children positioned with `place` when the parent has no layout.
@require_results
_is_content_child :: proc (child: ^View) -> bool {
    assert(child.parent != nil)
    return .absolute not_in child.flags\
        && .screen_relative not_in child.flags\
        && .intext not_in child.flags\
        && child.strata == child.parent.strata
}

// Total rect of all content children, including the current scroll.
// With no eligible children, returns a zero-size rect at the padded, scrolled viewport origin.
@require_results
content_rect :: proc (v: ^View) -> Rect {
    top_left := content_origin(v)
    bottom_right := top_left
    found_child := false
    for c := v.first_child; c != nil; c = c.next_sibling {
        if .hidden in c.flags || !_is_content_child(c) do continue
        child_start := Vec2 { c.solved_rect.x, c.solved_rect.y }
        child_end := child_start + Vec2 { c.solved_rect.w, c.solved_rect.h }
        if !found_child {
            top_left = child_start
            bottom_right = child_end
            found_child = true
        } else {
            top_left = { min(top_left.x, child_start.x), min(top_left.y, child_start.y) }
            bottom_right = { max(bottom_right.x, child_end.x), max(bottom_right.y, child_end.y) }
        }
    }
    return { top_left.x, top_left.y, bottom_right.x - top_left.x, bottom_right.y - top_left.y }
}

// Padded and scrolled origin for the content.
@require_results
content_origin :: proc (v: ^View) -> Vec2 {
    return {
        v.solved_rect.x + v.padding[0] + v.scroll.x,
        v.solved_rect.y + v.padding[1] + v.scroll.y,
    }
}

// Scroll minimum value. Returned components are always <= 0.
// Scroll offsets range from scroll_min() to scroll_max(); zero preserves the original placement.
@require_results
scroll_min :: proc (v: ^View) -> Vec2 {
    viewport := viewport_rect(v)
    content := content_rect(v)
    return {
        min(0, viewport.x + viewport.w - (content.x + content.w - v.scroll.x)),
        min(0, viewport.y + viewport.h - (content.y + content.h - v.scroll.y)),
    }
}

// Scroll maximum value. Returned components are always >= 0.
// Positive offsets reveal content placed above or to the left of the viewport.
@require_results
scroll_max :: proc (v: ^View) -> Vec2 {
    viewport := viewport_rect(v)
    content := content_rect(v)
    return {
        max(0, viewport.x - (content.x - v.scroll.x)),
        max(0, viewport.y - (content.y - v.scroll.y)),
    }
}

scroll_to :: proc (v: ^View, value: Vec2) -> (scrolled: bool) {
    scroll_min_ := scroll_min(v)
    scroll_max_ := scroll_max(v)
    new_scroll := Vec2 {
        clamp(value.x, scroll_min_.x, scroll_max_.x),
        clamp(value.y, scroll_min_.y, scroll_max_.y),
    }

    if new_scroll != v.scroll {
        v.scroll = new_scroll
        queue_solve_context(v.ctx)
        _emit(v, Event_Scrolled {})
        scrolled = true
    }

    return
}

scroll_by :: proc (v: ^View, offset: Vec2) -> (scrolled: bool) {
    return scroll_to(v, v.scroll + offset)
}

scroll_by_step :: proc (v: ^View, magnitude: Vec2) -> (scrolled: bool) {
    step := v.ctx.scroll_step != {}\
        ? v.ctx.scroll_step\
        : { v.ctx.base_font_height, v.ctx.base_font_height }
    return scroll_by(v, magnitude * step)
}

scroll_to_start :: proc (v: ^View) {
    scroll_to(v, scroll_max(v))
}

scroll_to_end :: proc (v: ^View) {
    scroll_to(v, scroll_min(v))
}

// Scrolls by the smallest amount needed to reveal a direct child.
scroll_to_child :: proc (v, child: ^View) -> (scrolled: bool) {
    ensure(v != nil && child != nil && child.parent == v, "Expected a direct child")
    if .hidden in child.flags || !_is_content_child(child) do return false

    if !v.ctx.solved && !solve_context(v.ctx) do return false
    if visible_view(v) == nil do return false

    viewport := viewport_rect(v)
    rect := child.solved_rect
    offset := core.rect_offset_into_rect(rect, viewport)

    if rect.w > viewport.w || rect.h > viewport.h {
        cover_offset := -core.rect_offset_into_rect(viewport, rect)
        if rect.w > viewport.w do offset.x = cover_offset.x
        if rect.h > viewport.h do offset.y = cover_offset.y
    }

    if offset == {} do return false
    return scroll_by(v, offset)
}

// Scrolls to the first `.selected` non-`.hidden` content child (if any).
scroll_to_selected_child :: proc (v: ^View) -> (scrolled: bool) {
    for c := v.first_child; c != nil; c = c.next_sibling {
        if .selected in c.flags && .hidden not_in c.flags && _is_content_child(c) {
            return scroll_to_child(v, c)
        }
    }
    return
}

scroll_layout_to_start :: proc (v: ^View) {
    switch v.layout.dir {
    case .none  : panic("The view has no layout")
    case .row   : scroll_to(v, { scroll_max(v).x, v.scroll.y })
    case .column: scroll_to(v, { v.scroll.x, scroll_max(v).y })
    }
}

scroll_layout_to_end :: proc (v: ^View) {
    switch v.layout.dir {
    case .none  : panic("The view has no layout")
    case .row   : scroll_to(v, { scroll_min(v).x, v.scroll.y })
    case .column: scroll_to(v, { v.scroll.x, scroll_min(v).y })
    }
}

scroll_layout_by_step :: proc (v: ^View, magnitude: f32) -> (scrolled: bool) {
    switch v.layout.dir {
    case .none  : panic("The view has no layout")
    case .row   : return scroll_by_step(v, { magnitude, 0 })
    case .column: return scroll_by_step(v, { 0, magnitude })
    }
    return
}

// Sets both `v.user_ptr` and `v.user_idx` for later validation by `user_ptr()`
set_user_ptr :: proc (v: ^View, ptr: $T) where intrinsics.type_is_pointer(T) {
    v.user_ptr = ptr
    v.user_idx = int(transmute (u64) typeid_of(T))
}

// Uses both `v.user_ptr` and `v.user_idx` for validation.
// Returns `nil` if pointer is not set or its type is different.
user_ptr :: proc (v: ^View, $T: typeid) -> T where intrinsics.type_is_pointer(T) {
    if v != nil && v.user_ptr != nil {
        t_id := typeid_of(T)
        t_idx := int(transmute (u64) t_id)
        if t_idx == v.user_idx {
            return T(v.user_ptr)
        }
    }
    return nil
}
