#' Say something in a caption
#'
#' The caption stays until the next one. It is at the bottom of the window, or at the
#' top when the pointer needs the place.
#'
#' @param movie A [movie()].
#' @param text The caption. `NULL` removes the current one.
#' @param seconds How long to wait for it to be read, before the next step.
#' @return The movie, with one more step.
#' @export
#' @examples
#' movie("app", "demo.mp4") |>
#'   say("Double-click to add an entity")
say <- function(movie, text, seconds = 1) {
  check_movie(movie)
  check_string(text, null = TRUE)
  check_number(seconds)
  add_step(movie, "say", list(text), settle = FALSE, \(stage) {
    stage$caption <- text
    stage$side <- "bottom"
    avoid_caption(stage, stage$pointer)
    if (seconds > 0) shoot(stage, seconds)
  })
}

#' Use the pointer
#'
#' `move()` takes the pointer to a target, `click()` and `double_click()` also click on
#' it, and `drag()` takes what is there somewhere else.
#'
#' Menus that the operating system draws, such as the choices of
#' `selectInput(selectize = FALSE)`, cannot be filmed.
#'
#' @inheritParams say
#' @param at,from,to Targets: see [movie()].
#' @param by Instead of `to`, how far to drag: pixels to the right, and down.
#' @param seconds How long the pointer takes to get there. For `drag()`, how long it
#'   takes to drag.
#' @inherit say return
#' @name pointer
#' @examples
#' movie("app", "demo.mp4") |>
#'   move("plot") |>
#'   click("#history") |>
#'   double_click(c(400, 300)) |>
#'   drag("threshold", by = c(80, 0))
NULL

#' @rdname pointer
#' @export
move <- function(movie, at, seconds = 0.7) {
  check_movie(movie)
  check_target(at)
  check_number(seconds)
  add_step(movie, "move", list(at), \(stage) {
    go_to(stage, at, seconds, reachable = FALSE)
  })
}

#' @rdname pointer
#' @export
click <- function(movie, at, seconds = 0.7) {
  check_movie(movie)
  check_target(at)
  check_number(seconds)
  add_step(movie, "click", list(at), \(stage) {
    go_to(stage, at, seconds)
    press_button(stage, 1)
  })
}

#' @rdname pointer
#' @export
double_click <- function(movie, at, seconds = 0.7) {
  check_movie(movie)
  check_target(at)
  check_number(seconds)
  add_step(movie, "double_click", list(at), \(stage) {
    go_to(stage, at, seconds)
    press_button(stage, 2)
  })
}

#' @rdname pointer
#' @export
drag <- function(movie, from, to = NULL, by = NULL, seconds = 1) {
  check_movie(movie)
  check_target(from)
  if (is.null(to) == is.null(by)) {
    cli::cli_abort("Use either {.arg to} or {.arg by}.")
  }
  if (is.null(by)) {
    check_target(to)
  } else {
    check_position(by)
  }
  check_number(seconds)
  add_step(movie, "drag", list(from, to = to, by = by), \(stage) {
    go_to(stage, from, 0.7)
    mouse(stage, "mousePressed")
    stage$dragging <- TRUE
    shoot(stage, 0.15)
    go_to(
      stage,
      to %||% as.vector(stage$pointer + by),
      seconds,
      reachable = FALSE
    )
    shoot(stage, 0.15)
    stage$dragging <- FALSE
    mouse(stage, "mouseReleased")
    shoot(stage, 0.3)
  })
}

#' Use the keyboard
#'
#' `type()` types text where the focus is: click on a field first. `press()` presses
#' one key.
#'
#' @inheritParams say
#' @param text Text to type.
#' @param replace Whether to replace what is in the field.
#' @param speed Characters per second.
#' @param key A character, or the name of a key: `"Enter"`, `"Tab"`, `"Escape"`,
#'   `"Backspace"`, `"Delete"`, `"Space"`, `"ArrowUp"`, `"ArrowDown"`, `"ArrowLeft"`,
#'   `"ArrowRight"`, `"Home"`, `"End"`, `"PageUp"` or `"PageDown"`. It can come after
#'   `"Shift+"`, `"Ctrl+"`, `"Alt+"` or `"Meta+"`.
#' @inherit say return
#' @name keyboard
#' @examples
#' movie("app", "demo.mp4") |>
#'   click("name") |>
#'   type("Loss of a partner") |>
#'   press("Enter")
NULL

#' @rdname keyboard
#' @export
type <- function(movie, text, replace = FALSE, speed = 20) {
  check_movie(movie)
  check_string(text)
  check_number(speed, above = 0)
  force(replace)
  add_step(movie, "type", list(text), \(stage) {
    if (!isTRUE(evaluate(stage, js_call("shinywood.canType", replace)))) {
      cli::cli_abort(c(
        "There is no field to type into.",
        i = "Click on a field first."
      ))
    }
    characters <- strsplit(text, "")[[1]]
    for (i in seq_along(characters)) {
      type_character(stage, characters[[i]])
      due <- round(i / speed * stage$fps) - round((i - 1) / speed * stage$fps)
      for (j in seq_len(due)) {
        shoot(stage)
      }
    }
    shoot(stage, 0.3)
  })
}

#' @rdname keyboard
#' @export
press <- function(movie, key) {
  check_movie(movie)
  check_string(key)
  keys <- parse_key(key)
  add_step(movie, "press", list(key), \(stage) {
    send_key(stage, keys)
    shoot(stage, 0.3)
  })
}

#' Keep filming
#'
#' Gives the viewer time to look, and the app time to move.
#'
#' @inheritParams say
#' @param seconds How long.
#' @inherit say return
#' @export
#' @examples
#' movie("app", "demo.mp4") |>
#'   pause(2)
pause <- function(movie, seconds = 1) {
  check_movie(movie)
  check_number(seconds, above = 0)
  add_step(movie, "pause", list(seconds), \(stage) shoot(stage, seconds))
}

#' Zoom
#'
#' `zoom_in()` shows a part of the window in all of the video, and `zoom_out()` all of the
#' window again. The app does not know about it: this is only about what is filmed. The
#' pointer gets larger, but captions do not change. When the pointer goes somewhere else, the
#' view follows it.
#'
#' Text stays sharp. Images do not have more to show, so plots, and what is drawn on a canvas,
#' are less sharp than the rest: a higher `scale` in [movie()] helps.
#'
#' @inheritParams say
#' @param at What to have in the middle, as far as the sides of the window allow. A target: see
#'   [movie()].
#' @param zoom How much larger than without zoom. By default, as much as it takes to see all of
#'   the element, but 2 at most. It is also 2 for coordinates. Another `zoom_in()` replaces the
#'   first one, so use it with another target to go there, or with another `zoom`.
#' @param seconds How long it takes.
#' @inherit say return
#' @export
#' @examples
#' movie("app", "demo.mp4") |>
#'   click("name") |>
#'   zoom_in("name") |>
#'   type("Loss of a partner") |>
#'   zoom_out()
zoom_in <- function(movie, at, zoom = NULL, seconds = 0.8) {
  check_movie(movie)
  check_target(at)
  if (!is.null(zoom)) {
    check_number(zoom)
    if (zoom < 1) {
      cli::cli_abort("{.arg zoom} must be 1 or more.")
    }
  }
  check_number(seconds)
  add_step(movie, "zoom_in", list(at, zoom = zoom), \(stage) {
    position <- locate(stage, at, reachable = FALSE)
    zoom <- zoom %||% zoom_to_fit(stage, attr(position, "size"))
    change_view(stage, view_around(stage, position, zoom), seconds)
  })
}

#' @rdname zoom_in
#' @export
zoom_out <- function(movie, seconds = 0.8) {
  check_movie(movie)
  check_number(seconds)
  add_step(movie, "zoom_out", list(), \(stage) {
    change_view(stage, full_view, seconds)
  })
}

#' Use JavaScript
#'
#' `at_js()` is a target that JavaScript finds, for what is not an element of the
#' page: something drawn on a canvas, a point of a chart. `run_js()` is a step that
#' runs JavaScript, for what a user would not do. It is not filmed.
#'
#' @inheritParams say
#' @param js JavaScript code. For `at_js()`, an expression that returns a position in
#'   the window, such as `[x, y]` or `{x, y}`, or an element. While it returns
#'   `null` or fails, it is tried again until the `timeout` of the movie. For
#'   `run_js()`, statements.
#' @param ... Named values to use in the code as variables of these names. This is safer
#'   than pasting them into the code.
#' @return For `at_js()`, a target to use in [click()] and others. For `run_js()`, the
#'   movie, with one more step.
#' @export
#' @examples
#' node <- function(label) {
#'   at_js("map.nodes().find(node => node.label === label).position", label = label)
#' }
#' movie("app", "demo.mp4") |>
#'   click(node("Loneliness")) |>
#'   run_js("document.activeElement.blur()")
at_js <- function(js, ...) {
  check_string(js)
  structure(list(js = js, args = js_args(...)), class = "shinywood_js")
}

#' @rdname at_js
#' @export
run_js <- function(movie, js, ...) {
  check_movie(movie)
  check_string(js)
  code <- paste0("(", js_function(js, js_args(...), body = TRUE), ")()")
  add_step(movie, "run_js", list(squash(js)), \(stage) {
    evaluate(stage, paste0("Promise.resolve(", code, ").then(() => null)"))
  })
}

#' Check the app
#'
#' These steps fail when the app does not show what it should, and then there is no
#' video. They wait for it, up to the `timeout` of the movie, and are not filmed. Use
#' them at the end of a scenario, and also to wait for something that Shiny does not
#' know about.
#'
#' Without them, the movie already fails when a target is not there, when the app stops, or
#' when an output shows an error.
#'
#' @inheritParams say
#' @param target The id of an element, or a CSS selector.
#' @param text Text that the element has to contain, or its value if it is a field.
#' @param js A JavaScript expression that has to be `true`.
#' @param ... Named values to use in the expression: see [at_js()].
#' @inherit say return
#' @name expect
#' @examples
#' movie("app", "demo.mp4") |>
#'   expect_text("summary", "dist") |>
#'   expect_js("document.querySelectorAll('li').length === n", n = 4)
NULL

#' @rdname expect
#' @export
expect_text <- function(movie, target, text) {
  check_movie(movie)
  check_string(target)
  check_string(text)
  add_step(movie, "expect_text", list(target, text), settle = FALSE, \(stage) {
    result <- evaluate(
      stage,
      js_call("shinywood.hasText", target, text, stage$timeout * 1000)
    )
    if (isTRUE(result$ok)) {
      return()
    }
    if (is.null(result$seen)) {
      cli::cli_abort("Nothing on the page matches {.val {target}}.")
    }
    seen <- rlang::englue("{result$seen}")
    if (nchar(seen) > 200) {
      seen <- paste0(substr(seen, 1, 197), "...")
    }
    cli::cli_abort("The text of {.val {target}} is {.val {seen}}.")
  })
}

#' @rdname expect
#' @export
expect_js <- function(movie, js, ...) {
  check_movie(movie)
  check_string(js)
  check <- js_function(js, js_args(...))
  add_step(movie, "expect_js", list(squash(js)), settle = FALSE, \(stage) {
    result <- evaluate(
      stage,
      js_call("shinywood.until", I(check), stage$timeout * 1000)
    )
    if (!isTRUE(result$ok)) {
      cli::cli_abort("This is {.code {result$value}}, and not {.code true}.")
    }
  })
}
