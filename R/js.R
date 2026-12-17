# Values for JavaScript. `I()` keeps code as it is.
to_js <- function(x) {
  if (inherits(x, "AsIs") && is.character(x)) {
    return(paste(x))
  }
  as.character(jsonlite::toJSON(
    x,
    auto_unbox = TRUE,
    null = "null",
    digits = NA
  ))
}

js_call <- function(name, ...) {
  paste0(name, "(", paste(vapply(list(...), to_js, ""), collapse = ", "), ")")
}

js_args <- function(..., call = rlang::caller_env()) {
  args <- list(...)
  if (length(args) > 0 && !rlang::is_named(args)) {
    cli::cli_abort("Values for JavaScript must have names.", call = call)
  }
  args
}

# A function without arguments, from an expression or from statements. The values are
# variables of the code, so they need no quotes. The new lines are for comments.
js_function <- function(js, args = list(), body = FALSE) {
  if (!body) {
    js <- paste0("return (", sub(";\\s*$", "", js), "\n);")
  }
  paste0(
    "() => ((",
    paste(names(args), collapse = ", "),
    ") => {\n",
    js,
    "\n})(",
    paste(vapply(args, to_js, ""), collapse = ", "),
    ")"
  )
}

evaluate <- function(stage, js, timeout = stage$timeout + 30) {
  result <- chrome(
    stage,
    "Runtime.evaluate",
    expression = js,
    returnByValue = TRUE,
    awaitPromise = TRUE,
    userGesture = TRUE,
    # What waits in the page has its own timeout, which gives better errors.
    timeout = timeout
  )
  problem <- result$exceptionDetails
  if (!is.null(problem)) {
    said <- problem$exception$description %||%
      problem$exception$value %||%
      problem$text
    said <- strsplit(as.character(said), "\n")[[1]][[1]]
    cli::cli_abort("JavaScript failed: {said}")
  }
  result$result$value
}
