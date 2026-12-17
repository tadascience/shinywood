# Runs the app in another process, and returns the process and the URL.
start_app <- function(stage, app, language, timeout = 60) {
  if (is.character(app) && !file.exists(app)) {
    cli::cli_abort("There is no app at {.path {app}}.")
  }
  if (is.character(app)) {
    app <- normalizePath(app)
  }
  # Shiny calls this with the URL when it is ready, on a port that it chose.
  ready <- file.path(stage$folder, "url")
  log <- file.path(stage$folder, "app.log")

  run <- function(app, objects, packages, ready) {
    for (package in packages) {
      suppressWarnings(suppressPackageStartupMessages(
        require(package, character.only = TRUE, quietly = TRUE)
      ))
    }
    list2env(objects, globalenv())
    if (is.function(app)) {
      app <- app()
    }
    launched <- function(url) {
      writeLines(url, paste0(ready, "-new"))
      file.rename(paste0(ready, "-new"), ready)
    }
    shiny::runApp(
      app,
      port = NULL,
      host = "127.0.0.1",
      launch.browser = launched
    )
  }
  with_code <- !is.character(app)
  stage$app <- callr::r_bg(
    run,
    list(
      app = app,
      objects = if (with_code) global_objects(app) else list(),
      packages = if (with_code) rev(.packages()) else character(),
      ready = ready
    ),
    env = c(
      callr::rcmd_safe_env(),
      if (!is.null(language)) c(LANGUAGE = gsub("-", "_", language))
    ),
    stdout = log,
    stderr = "2>&1",
    supervise = TRUE
  )
  stage$log <- log

  end <- Sys.time() + timeout
  while (!file.exists(ready)) {
    if (!stage$app$is_alive()) {
      cli::cli_abort(c("The app did not start.", app_said(stage)))
    }
    if (Sys.time() > end) {
      cli::cli_abort(c(
        "The app did not start in {timeout} seconds.",
        app_said(stage)
      ))
    }
    Sys.sleep(0.1)
  }
  readLines(ready)
}

# Lets the app end by itself, as it may have things to clean up, and then makes sure
# that it did, with the processes that it started.
stop_app <- function(app) {
  if (app$is_alive()) {
    app$interrupt()
    app$wait(2000)
  }
  app$kill_tree()
}

# Why the app stopped, or else the last lines that it printed, as bullets.
app_said <- function(stage) {
  if (is.null(stage$app)) {
    return(character())
  }
  stage$app$wait(1000)
  if (!stage$app$is_alive()) {
    error <- tryCatch(
      {
        stage$app$get_result()
        NULL
      },
      error = \(error) conditionMessage(error$parent %||% error)
    )
    if (!is.null(error)) {
      return(c(x = escape(cli::ansi_strip(error))))
    }
  }
  lines <- cli::ansi_strip(readLines(stage$log, warn = FALSE))
  lines <- lines[nzchar(trimws(lines))]
  # After an error come its calls, which say less.
  errors <- grep("^(Warning: )?Error", lines)
  lines <- if (length(errors) > 0) {
    utils::head(lines[seq(max(errors), length(lines))], 5)
  } else {
    utils::tail(lines, 10)
  }
  if (length(lines) > 0) {
    c(i = "It printed:", rlang::set_names(escape(lines), " "))
  }
}

# Text that is not markup for cli.
escape <- function(x) {
  gsub("}", "}}", gsub("{", "{{", x, fixed = TRUE), fixed = TRUE)
}

# The objects of the global environment that the code of an app uses: the environment
# itself does not go to the other process.
global_objects <- function(app) {
  objects <- list()
  seen <- list()
  visit <- function(x) {
    if (is.list(x) && !is.data.frame(x)) {
      lapply(unclass(x), visit)
    }
    if (!is.function(x) || is.primitive(x)) {
      return()
    }
    if (any(vapply(seen, identical, NA, x))) {
      return()
    }
    seen <<- c(seen, list(x))
    # The code of packages is already there.
    if (isNamespace(environment(x))) {
      return()
    }
    names <- codetools::findGlobals(x)
    for (name in names) {
      env <- environment(x)
      while (
        !identical(env, emptyenv()) &&
          !identical(env, globalenv()) &&
          !isNamespace(env) &&
          !exists(name, envir = env, inherits = FALSE)
      ) {
        env <- parent.env(env)
      }
      if (identical(env, emptyenv()) || isNamespace(env)) {
        next
      }
      value <- get0(name, envir = env, inherits = FALSE)
      if (is.null(value)) {
        next
      }
      if (identical(env, globalenv())) {
        objects[[name]] <<- value
      }
      visit(value)
    }
  }
  visit(app)
  objects
}
