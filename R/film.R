#' Film a movie
#'
#' Starts the app and a Chrome without a window, plays the steps of the movie, and
#' writes the video. At the end, and also after an error or an interruption, it stops
#' both.
#'
#' When a step fails, so does `film()`, with the step in its error. It then leaves the
#' files of an earlier video as they were, and shows what the app looked like in a
#' `-failed.jpg` file next to them, such as `demo-failed.jpg`.
#'
#' @param movie A [movie()].
#' @param quiet Whether to say nothing about how it goes.
#' @return The path of the video, invisibly.
#'
#' @section Requirements:
#' The app is filmed in Chrome, or in another browser that [chromote::find_chrome()]
#' knows about. The video is made with the av package, or with the `ffmpeg` command
#' when av is not installed.
#' @export
#' @examples
#' \dontrun{
#' app <- system.file("examples-shiny", "03_reactivity", package = "shiny")
#' movie(app, "reactivity.mp4") |>
#'   click("caption") |>
#'   type("Rocks", replace = TRUE) |>
#'   film()
#' }
film <- function(movie, quiet = FALSE) {
  check_movie(movie)
  if (length(movie$steps) == 0) {
    cli::cli_abort("There is nothing to film: the movie has no steps.")
  }
  if (!dir.exists(dirname(movie$path))) {
    cli::cli_abort("The folder {.path {dirname(movie$path)}} does not exist.")
  }
  encoder <- find_encoder()
  poster <- sub("\\.mp4$", ".jpg", movie$path, ignore.case = TRUE)
  failed <- sub("\\.jpg$", "-failed.jpg", poster)

  stage <- rlang::env(
    folder = tempfile("shinywood-"),
    timeout = movie$timeout,
    fps = movie$fps,
    images = 0L,
    next_image = 0,
    size = c(movie$width, movie$height),
    view = full_view,
    pointer = c(movie$width, movie$height) * 0.75,
    dragging = FALSE,
    side = "bottom"
  )
  # First, so that nothing is left behind whatever happens next.
  on.exit(close_stage(stage))
  dir.create(file.path(stage$folder, "images"), recursive = TRUE)

  url <- if (is_url(movie$app)) {
    movie$app
  } else {
    start_app(stage, movie$app, movie$language)
  }
  open_browser(stage, movie, url)
  settle(stage, timeout = max(60, movie$timeout))
  evaluate(stage, "document.fonts.ready.then(() => null)")

  if (!quiet) {
    cli::cli_progress_bar("Filming", total = length(movie$steps))
  }
  for (i in seq_along(movie$steps)) {
    play_step(stage, movie$steps, i, failed)
    if (!quiet) cli::cli_progress_update()
  }
  if (stage$images == 0) {
    cli::cli_abort(c(
      "No step of the movie was filmed.",
      i = "Add one that is, such as {.fn pause}."
    ))
  }

  video <- file.path(stage$folder, "video.mp4")
  encoder(file.path(stage$folder, "images"), video, movie$fps)
  copy_file(video, movie$path)
  copy_file(image_path(stage, 1), poster)
  unlink(failed)
  if (!quiet) {
    cli::cli_progress_done()
    seconds <- round(stage$images / movie$fps, 1)
    size <- round(file.size(movie$path) / 1e6, 1)
    cli::cli_inform(c(
      v = "Filmed {.file {movie$path}}: {seconds} seconds, {size} MB."
    ))
  }
  invisible(movie$path)
}

play_step <- function(stage, steps, i, failed) {
  step <- steps[[i]]
  rlang::try_fetch(
    {
      step$run(stage)
      if (step$settle) settle(stage)
    },
    error = \(error) {
      # The step is what failed, not the function that noticed.
      if (inherits(error, "rlang_error")) {
        error$call <- NULL
      }
      seen <- tryCatch(
        {
          # All of the window, also when zoomed in.
          stage$view <- full_view
          draw(stage)
          take_image(stage, failed)
          c(i = "This is what it looked like: {.file {failed}}.")
        },
        error = \(e) NULL
      )
      cli::cli_abort(
        c("Step {i} of {length(steps)} failed: {.code {step$label}}.", seen),
        parent = error,
        call = NULL,
        class = "shinywood_step_error"
      )
    }
  )
}

copy_file <- function(from, to) {
  if (!file.copy(from, to, overwrite = TRUE)) {
    cli::cli_abort("Could not write {.file {to}}.")
  }
}

# Encoding -----------------------------------------------------------------

# An H.264 video needs an even size. Not all players know other formats than yuv420p.
video_filter <- "crop=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p"

# Looked for before filming, so that the time is not lost.
find_encoder <- function() {
  if (rlang::is_installed("av")) {
    return(encode_av)
  }
  if (nzchar(Sys.which("ffmpeg"))) {
    return(encode_ffmpeg)
  }
  cli::cli_abort(c(
    "Making a video needs the {.pkg av} package, or the {.code ffmpeg} command.",
    i = "Install one of them: {.code pak::pak(\"av\")} is the easiest on macOS and Windows."
  ))
}

encode_av <- function(images, output, fps) {
  av::av_encode_video(
    list.files(images, full.names = TRUE),
    output,
    framerate = fps,
    vfilter = video_filter,
    verbose = FALSE
  )
}

encode_ffmpeg <- function(images, output, fps) {
  # fmt: skip
  processx::run("ffmpeg", c(
    "-loglevel", "error", "-framerate", fps,
    "-i", file.path(images, "%06d.jpg"),
    "-vf", video_filter, "-c:v", "libx264", "-movflags", "+faststart", output
  ))
}
