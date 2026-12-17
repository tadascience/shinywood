#' Describe a movie of a Shiny app
#'
#' `movie()` starts the description of a movie. Add steps to it with a pipe, such
#' as [say()], [click()] or [type()], and then make the video with [film()].
#' Nothing happens in the app before that: print the movie to see its steps.
#'
#' @param app The app to film, one of:
#'   * the folder of an app, or its `app.R` file,
#'   * the URL of an app that runs already,
#'   * a function without arguments that returns an app. It is called in the
#'     process of the app, so it can start with `pkgload::load_all()`, for example,
#'   * an app object, from [shiny::shinyApp()].
#' @param path Where to write the video, an `.mp4` file. Its first image goes next
#'   to it, with the extension `.jpg`, to show while the video loads.
#' @param width,height Size of the window, in CSS pixels.
#' @param scale Level of detail: how many pixels of the video there are for each
#'   CSS pixel. With the default size, 1.5 makes a video of 1920 x 1080 pixels.
#' @param fps Images per second.
#' @param language Language of the app, such as `"fr"` or `"pt-BR"`. It is the
#'   language of the messages of R, in the process of the app, and the one that the
#'   browser asks for. By default, they are left as they are.
#' @param timeout How long a step can wait, in seconds: for the app to be idle, for
#'   its target to appear, or for what it expects to be true.
#'
#' @details
#' Except for a URL, the app runs in another R process. An app object and a function
#' bring along the packages that are attached, and the objects of the global
#' environment that they use. When that is not enough, use a folder.
#'
#' @section Time:
#' Time is counted in images: a second of the video is always `fps` images, however
#' long they take to make. The app itself runs in real time. On a slow computer, or
#' with many images per second, what moves by itself in the app looks faster than it
#' is. Waiting for the app is not filmed.
#'
#' @section Targets:
#' The steps that point at something take a target, one of:
#' * the id of an input, an output, or any element. When an input and an output have
#'   the same one, it is the input,
#' * a CSS selector, such as `"#history"` or `"[data-value=history]"`. The first
#'   element that matches is used,
#' * coordinates in the window, in CSS pixels from its top left, such as
#'   `c(400, 300)`,
#' * [at_js()], for what only JavaScript can find, such as something that is drawn
#'   on a canvas.
#'
#' Steps wait for their target to be there, visible, and to stop moving. They fail
#' when it is not, or when something covers what they click on.
#'
#' @return A movie, to add steps to.
#' @export
#' @examples
#' app <- system.file("examples-shiny", "03_reactivity", package = "shiny")
#'
#' reactivity <- movie(app, "reactivity.mp4") |>
#'   say("The page follows what you choose") |>
#'   click("dataset") |>
#'   click("[data-value=cars]") |>
#'   pause(1) |>
#'   expect_text("summary", "dist")
#' reactivity
#'
#' \dontrun{
#' film(reactivity)
#' }
movie <- function(
  app,
  path,
  width = 1280,
  height = 720,
  scale = 1.5,
  fps = 20,
  language = NULL,
  timeout = 10
) {
  check_app(app)
  check_string(path)
  if (!grepl("\\.mp4$", path, ignore.case = TRUE)) {
    cli::cli_abort("{.arg path} must end with {.val .mp4}, not {.val {path}}.")
  }
  check_number(width, above = 0)
  check_number(height, above = 0)
  check_number(scale, above = 0)
  check_number(fps, above = 0)
  check_string(language, null = TRUE)
  check_number(timeout, above = 0)

  structure(
    list(
      app = app,
      path = path,
      width = width,
      height = height,
      scale = scale,
      fps = fps,
      language = language,
      timeout = timeout,
      steps = list()
    ),
    class = "shinywood_movie"
  )
}

#' @export
print.shinywood_movie <- function(x, ...) {
  size <- round(c(x$width, x$height) * x$scale)
  cli::cat_line(
    "<movie> ",
    x$path,
    ", ",
    size[[1]],
    " x ",
    size[[2]],
    ", ",
    x$fps,
    " images per second"
  )
  if (length(x$steps) == 0) {
    cli::cat_line("No steps yet.")
    return(invisible(x))
  }
  labels <- vapply(x$steps, \(step) step$label, "")
  cli::cat_line(format(seq_along(labels)), ". ", labels)
  invisible(x)
}

# A step is what to do on the stage, and how to call it in messages. With `settle`,
# the app has to be idle and well before the next one.
add_step <- function(movie, name, args, run, settle = TRUE) {
  step <- list(label = step_label(name, args), run = run, settle = settle)
  movie$steps <- c(movie$steps, list(step))
  movie
}

# The values and not the code, so that steps made in a loop can be told apart.
step_label <- function(name, args) {
  args <- args[!vapply(args, is.null, NA)]
  values <- vapply(args, format_value, "")
  named <- nzchar(rlang::names2(args))
  values[named] <- paste(names(args)[named], "=", values[named])
  paste0(name, "(", paste(values, collapse = ", "), ")")
}

format_value <- function(x) {
  if (inherits(x, "shinywood_js")) {
    args <- c(list(squash(x$js)), x$args)
    return(step_label("at_js", args))
  }
  text <- if (is.numeric(x) && length(x) > 1) {
    paste0("c(", paste(format_number(x), collapse = ", "), ")")
  } else if (is.numeric(x)) {
    format_number(x)
  } else {
    paste(deparse(unname(x)), collapse = " ")
  }
  if (nchar(text) > 60) paste0(substr(text, 1, 57), "...") else text
}

format_number <- function(x) {
  format(round(x, 1), trim = TRUE, drop0trailing = TRUE)
}

squash <- function(x) trimws(gsub("\\s+", " ", x))
