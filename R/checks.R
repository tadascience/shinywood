check_movie <- function(movie, call = rlang::caller_env()) {
  if (missing(movie) || !inherits(movie, "shinywood_movie")) {
    cli::cli_abort(
      c(
        "{.arg movie} must be a movie.",
        i = "Start with {.fn movie}, and add steps to it with a pipe."
      ),
      call = call
    )
  }
}

check_string <- function(
  x,
  null = FALSE,
  arg = rlang::caller_arg(x),
  call = rlang::caller_env()
) {
  if (null && is.null(x)) {
    return(invisible())
  }
  if (!rlang::is_string(x) || !nzchar(x)) {
    cli::cli_abort("{.arg {arg}} must be a string, and not empty.", call = call)
  }
}

check_number <- function(
  x,
  above = NULL,
  arg = rlang::caller_arg(x),
  call = rlang::caller_env()
) {
  number <- is.numeric(x) && length(x) == 1 && is.finite(x)
  if (!number || x < 0 || (!is.null(above) && x <= above)) {
    kind <- if (is.null(above)) "0 or more" else "more than {above}"
    cli::cli_abort(
      paste0("{.arg {arg}} must be a number, ", kind, "."),
      call = call
    )
  }
}

is_position <- function(x) is.numeric(x) && length(x) == 2 && all(is.finite(x))

check_position <- function(
  x,
  arg = rlang::caller_arg(x),
  call = rlang::caller_env()
) {
  if (!is_position(x)) {
    cli::cli_abort(
      "{.arg {arg}} must be two numbers, such as {.code c(80, 0)}.",
      call = call
    )
  }
}

check_target <- function(
  x,
  arg = rlang::caller_arg(x),
  call = rlang::caller_env()
) {
  string <- rlang::is_string(x) && nzchar(x)
  if (!string && !is_position(x) && !inherits(x, "shinywood_js")) {
    cli::cli_abort(
      c(
        "{.arg {arg}} is not a target.",
        i = "Use an id, a CSS selector, coordinates such as {.code c(400, 300)}, or {.fn at_js}."
      ),
      call = call
    )
  }
}

is_url <- function(x) rlang::is_string(x) && grepl("^https?://", x)

check_app <- function(app, call = rlang::caller_env()) {
  if (
    is.function(app) || shiny::is.shiny.appobj(app) || rlang::is_string(app)
  ) {
    return(invisible())
  }
  cli::cli_abort(
    "{.arg app} must be a folder, a URL, an app object, or a function that returns one.",
    call = call
  )
}
