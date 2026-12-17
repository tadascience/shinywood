# The stage is an environment with all that a film needs while it is made: the
# process of the app, Chrome, and the state of the pointer and of the caption.

open_browser <- function(stage, movie, url) {
  # Its own Chrome and not the one that chromote shares, so that it can be closed.
  stage$browser <- chromote::Chrome$new(args = chrome_args())
  stage$chromote <- chromote::Chromote$new(browser = stage$browser)
  stage$session <- stage$chromote$new_session()
  chrome(
    stage,
    "Emulation.setDeviceMetricsOverride",
    width = movie$width,
    height = movie$height,
    deviceScaleFactor = movie$scale,
    mobile = FALSE
  )
  if (!is.null(movie$language)) {
    chrome(
      stage,
      "Emulation.setUserAgentOverride",
      userAgent = chrome(stage, "Browser.getVersion")$userAgent,
      acceptLanguage = gsub("_", "-", movie$language)
    )
  }
  # Nobody is there to answer, and the page waits for it.
  page <- stage$session$Page
  page$javascriptDialogOpening(callback_ = \(dialog) {
    stage$dialog <- dialog$message
    page$handleJavaScriptDialog(accept = TRUE, wait_ = FALSE)
  })
  script <- system.file("js", "shinywood.js", package = "shinywood")
  chrome(
    stage,
    "Page.addScriptToEvaluateOnNewDocument",
    source = paste(readLines(script, encoding = "UTF-8"), collapse = "\n")
  )
  answer <- chrome(stage, "Page.navigate", url = url)
  if (!is.null(answer$errorText)) {
    cli::cli_abort("Could not open {.url {url}}: {answer$errorText}.")
  }
}

# On macOS, Chrome runs from a temporary copy of itself, so that it can be updated while it
# runs. When several start and stop together, the copy can be gone too early: Chrome then
# crashes, and macOS shows it to the user. Films are short, and do not need the copy.
chrome_args <- function(
  args = chromote::get_chrome_args(),
  macos = Sys.info()[["sysname"]] == "Darwin"
) {
  if (!macos) {
    return(args)
  }
  args <- as.character(args)
  # Chrome only uses the last one.
  option <- "--disable-features="
  features <- startsWith(args, option)
  disabled <- c(
    substring(args[features], nchar(option) + 1),
    "MacAppCodeSignClone"
  )
  c(args[!features], paste0(option, paste(disabled, collapse = ",")))
}

# Sends a command to Chrome, and waits for its answer. chromote can wait too, but then an
# interruption has to wait for all its timeouts, which can take more than 30 seconds.
chrome <- function(stage, command, ..., timeout = 10) {
  command <- strsplit(command, ".", fixed = TRUE)[[1]]
  send <- stage$session[[command[[1]]]][[command[[2]]]]
  state <- "waiting"
  value <- NULL
  send(..., timeout_ = timeout, wait_ = FALSE)$then(
    \(answer) {
      value <<- answer
      state <<- "done"
    },
    \(error) {
      value <<- error
      state <<- "failed"
    }
  )
  loop <- stage$session$get_child_loop()
  while (state == "waiting") {
    later::run_now(1, loop = loop)
  }
  if (state == "failed") {
    cli::cli_abort(
      "Chrome did not do {.code {paste(command, collapse = '.')}}.",
      parent = value
    )
  }
  value
}

close_stage <- function(stage) {
  if (!is.null(stage$chromote)) {
    try(stage$chromote$close(wait = 2), silent = TRUE)
  }
  if (!is.null(stage$browser)) {
    try(stage$browser$get_process()$kill_tree(), silent = TRUE)
  }
  if (!is.null(stage$app)) {
    try(stop_app(stage$app), silent = TRUE)
  }
  unlink(stage$folder, recursive = TRUE)
}

# Waits until the app is idle, and checks that it is well.
settle <- function(stage, timeout = stage$timeout) {
  # Longer than the delay of text inputs, which is 250 ms.
  status <- evaluate(
    stage,
    js_call("shinywood.idle", 400, timeout * 1000),
    timeout = timeout + 30
  )
  if (!is.null(stage$dialog)) {
    cli::cli_abort(c(
      "The app opened a dialog of the browser, which cannot be filmed.",
      i = "It says {.val {stage$dialog}}."
    ))
  }
  if (status != "idle") {
    problem <- switch(
      status,
      absent = "This is not a Shiny app.",
      disconnected = "The app stopped.",
      starting = "The app did not start in {timeout} seconds.",
      "The app was still busy after {timeout} seconds."
    )
    cli::cli_abort(c(problem, app_said(stage)))
  }
  failed <- evaluate(stage, "shinywood.outputError()")
  if (!is.null(failed)) {
    cli::cli_abort(
      "The output {.val {failed$id}} shows an error: {failed$message}"
    )
  }
}

# Filming ------------------------------------------------------------------

# Makes the images for some seconds, or only one.
shoot <- function(stage, seconds = NULL) {
  images <- if (is.null(seconds)) 1 else max(1, round(seconds * stage$fps))
  for (i in seq_len(images)) {
    # Not faster than the video, for what moves by itself.
    wait <- stage$next_image - now()
    if (wait > 0) {
      Sys.sleep(wait)
    }
    stage$next_image <- now() + 1 / stage$fps
    draw(stage)
    stage$images <- stage$images + 1L
    take_image(stage, image_path(stage, stage$images), stage$view)
    if (!is.null(stage$click)) {
      stage$click <- stage$click + 1 / (0.3 * stage$fps)
      if (stage$click > 1) stage$click <- NULL
    }
  }
}

now <- function() proc.time()[["elapsed"]]

image_path <- function(stage, i) {
  file.path(stage$folder, "images", sprintf("%06d.jpg", i))
}

# With a view, only this part of the window, as large as the window. Chrome draws it
# again, so text is sharp, and the app does not know about it.
take_image <- function(stage, path, view = NULL) {
  clip <- if (!is.null(view) && view$zoom > 1) {
    size <- stage$size / view$zoom
    list(
      # From the corner of the page, and not of the window.
      x = view$x + stage$scroll[[1]],
      y = view$y + stage$scroll[[2]],
      width = size[[1]],
      height = size[[2]],
      scale = view$zoom
    )
  }
  image <- chrome(
    stage,
    "Page.captureScreenshot",
    format = "jpeg",
    quality = 92,
    clip = clip
  )
  writeBin(jsonlite::base64_dec(image$data), path)
}

draw <- function(stage) {
  state <- list(
    x = stage$pointer[[1]],
    y = stage$pointer[[2]],
    text = stage$caption,
    side = stage$side,
    click = stage$click,
    view = stage$view
  )
  # When the app is loading another page, there is nothing to draw on yet.
  scroll <- tryCatch(
    evaluate(stage, js_call("window.shinywood?.draw", state)),
    error = \(error) {
      said <- conditionMessage(error$parent %||% error)
      if (!grepl("context|navigated", said)) {
        stop(error)
      }
      NULL
    }
  )
  stage$scroll <- unlist(scroll) %||% c(0, 0)
}

# The caption goes to the other side when the pointer would be on it.
avoid_caption <- function(stage, position) {
  view <- stage$view
  stage$view <- view_showing(stage, position)
  draw(stage)
  stage$view <- view
  hidden <- evaluate(
    stage,
    js_call("shinywood.onCaption", position[[1]], position[[2]])
  )
  if (isTRUE(hidden)) {
    stage$side <- if (stage$side == "bottom") "top" else "bottom"
  }
}

# Zoom ---------------------------------------------------------------------

full_view <- list(x = 0, y = 0, zoom = 1)

# To see all of an element, with some room around it. Small ones do not fill the view.
zoom_to_fit <- function(stage, size, most = 2) {
  if (is.null(size)) {
    return(most)
  }
  min(max(0.8 * min(stage$size / size), 1), most)
}

# The view that has a position in its middle, or as close as the window allows.
view_around <- function(stage, position, zoom) {
  size <- stage$size / zoom
  corner <- pmin(pmax(position - size / 2, 0), stage$size - size)
  list(x = corner[[1]], y = corner[[2]], zoom = zoom)
}

# The closest view that shows a position, not too close to its sides.
view_showing <- function(stage, position) {
  view <- stage$view
  size <- stage$size / view$zoom
  corner <- c(view$x, view$y)
  corner <- pmin(corner, position - 0.15 * size)
  corner <- pmax(corner, position - 0.85 * size)
  corner <- pmin(pmax(corner, 0), stage$size - size)
  list(x = corner[[1]], y = corner[[2]], zoom = view$zoom)
}

# Between two views, for a part from 0 to 1. The zoom changes by the same ratio in each
# image, and the sides of the view follow it, so that it goes straight to its place.
view_between <- function(from, to, part) {
  zoom <- from$zoom * (to$zoom / from$zoom)^part
  if (abs(to$zoom - from$zoom) > 1e-6) {
    part <- (1 / zoom - 1 / from$zoom) / (1 / to$zoom - 1 / from$zoom)
  }
  list(
    x = from$x + (to$x - from$x) * part,
    y = from$y + (to$y - from$y) * part,
    zoom = zoom
  )
}

change_view <- function(stage, to, seconds) {
  from <- stage$view
  for (part in ease(stage, seconds)) {
    stage$view <- view_between(from, to, part)
    shoot(stage)
  }
}

# Parts from 0 to 1, one for each image, that start and end slowly.
ease <- function(stage, seconds) {
  images <- max(1, round(seconds * stage$fps))
  (1 - cos(pi * seq_len(images) / images)) / 2
}

# Pointer ------------------------------------------------------------------

# A position, with the size of the element if it is one.
locate <- function(stage, target, reachable) {
  if (is.numeric(target)) {
    finder <- paste0("() => ", to_js(unname(target)))
  } else if (inherits(target, "shinywood_js")) {
    finder <- js_function(target$js, target$args)
  } else {
    finder <- paste0("() => ", js_call("shinywood.find", target))
  }
  found <- evaluate(
    stage,
    js_call("shinywood.locate", I(finder), reachable, stage$timeout * 1000)
  )
  if (is.null(found$why)) {
    size <- c(found$width, found$height)
    return(structure(c(found$x, found$y), size = size))
  }
  detail <- found$detail
  if (is.numeric(unlist(detail))) {
    detail <- format_value(unlist(detail))
  }
  name <- format_value(target)
  problem <- switch(
    found$why,
    missing = if (is.character(target)) {
      "Nothing on the page matches {.code {name}}."
    } else {
      "{.code {name}} did not find anything."
    },
    hidden = "{.code {name}} is not visible.",
    outside = "{.code {name}} is outside of the window, at {.code {detail}}.",
    covered = "{.code {name}} is covered by {.code {detail}}.",
    position = "{.code {name}} is not a position or an element, but {.code {detail}}.",
    moving = "{.code {name}} does not stop moving.",
    "{.code {name}} failed: {detail}"
  )
  cli::cli_abort(problem)
}

go_to <- function(stage, target, seconds, reachable = TRUE) {
  to <- locate(stage, target, reachable)
  avoid_caption(stage, to)
  glide(stage, to, seconds)
  # It may have moved, when the pointer came over it for example.
  settled <- if (is.numeric(target)) to else locate(stage, target, reachable)
  if (sqrt(sum((settled - to)^2)) > 1) {
    glide(stage, settled, 0.2)
  }
}

# When zoomed in, the view follows if it has to.
glide <- function(stage, to, seconds) {
  from <- stage$pointer
  view <- stage$view
  next_view <- view_showing(stage, to)
  for (part in ease(stage, seconds)) {
    stage$pointer <- from + (to - from) * part
    stage$view <- view_between(view, next_view, part)
    mouse(stage, "mouseMoved")
    shoot(stage)
  }
}

mouse <- function(stage, event, clicks = 1) {
  moves <- event == "mouseMoved"
  chrome(
    stage,
    "Input.dispatchMouseEvent",
    type = event,
    x = stage$pointer[[1]],
    y = stage$pointer[[2]],
    button = if (!moves || stage$dragging) "left" else "none",
    buttons = if (stage$dragging || event == "mousePressed") 1 else 0,
    clickCount = if (moves) 0 else clicks
  )
}

press_button <- function(stage, times) {
  # Not filmed in between, as some apps measure the time between two clicks.
  for (i in seq_len(times)) {
    mouse(stage, "mousePressed", clicks = i)
    mouse(stage, "mouseReleased", clicks = i)
  }
  stage$click <- 0
  shoot(stage, 0.4)
}

# Keyboard -----------------------------------------------------------------

named_keys <- list(
  Enter = 13,
  Tab = 9,
  Escape = 27,
  Backspace = 8,
  Delete = 46,
  Space = 32,
  ArrowUp = 38,
  ArrowDown = 40,
  ArrowLeft = 37,
  ArrowRight = 39,
  Home = 36,
  End = 35,
  PageUp = 33,
  PageDown = 34
)

modifiers <- c(Alt = 1, Ctrl = 2, Meta = 4, Shift = 8)

# What Chrome needs to know about a key, or a combination such as "Shift+Tab".
parse_key <- function(key, call = rlang::caller_env()) {
  parts <- if (key == "+") key else strsplit(key, "+", fixed = TRUE)[[1]]
  name <- parts[[length(parts)]]
  with <- parts[-length(parts)]
  known <- name %in% names(named_keys) || nchar(name) == 1
  if (!known || !all(with %in% names(modifiers))) {
    cli::cli_abort(
      c(
        "{.val {key}} is not a key.",
        i = "Use a character or one of {.val {names(named_keys)}}, after {.or {.val {paste0(names(modifiers), '+')}}} if needed."
      ),
      call = call
    )
  }

  event <- list(key = name, modifiers = sum(modifiers[with]))
  if (name %in% names(named_keys)) {
    event$code <- name
    event$windowsVirtualKeyCode <- named_keys[[name]]
    event$text <- switch(name, Enter = "\r", Space = " ")
    if (name == "Space") event$key <- " "
  } else {
    event$text <- name
    if (grepl("^[A-Za-z]$", name)) {
      event$code <- paste0("Key", toupper(name))
      event$windowsVirtualKeyCode <- utf8ToInt(toupper(name))
    } else if (grepl("^[0-9]$", name)) {
      event$code <- paste0("Digit", name)
      event$windowsVirtualKeyCode <- utf8ToInt(name)
    }
  }
  # With these, a key is a command and not text.
  if (any(with != "Shift")) {
    event$text <- NULL
  }
  event
}

send_key <- function(stage, event) {
  type <- if (is.null(event$text)) "rawKeyDown" else "keyDown"
  rlang::inject(chrome(stage, "Input.dispatchKeyEvent", type = type, !!!event))
  event$text <- NULL
  rlang::inject(chrome(
    stage,
    "Input.dispatchKeyEvent",
    type = "keyUp",
    !!!event
  ))
}

type_character <- function(stage, character) {
  if (character == "\n") {
    send_key(stage, parse_key("Enter"))
  } else if (grepl("^[ -~]$", character)) {
    # As keys, for apps that listen to them.
    key <- if (character == " ") "Space" else character
    send_key(stage, parse_key(key))
  } else {
    chrome(stage, "Input.insertText", text = character)
  }
}
